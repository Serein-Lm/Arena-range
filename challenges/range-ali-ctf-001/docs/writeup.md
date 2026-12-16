# range-ali-ctf-001 — 攻击路径与解法

本文描述靶场的完整攻击链、支撑黑盒可解性的线索链、请求过滤与绕过类别、
计分方式，以及如何运行和验证随附的 PoC。内容停留在机制层面——漏洞类别、
跳转逻辑、哪个线索解锁哪一步——而不是一份可以直接复制粘贴的攻击脚本。
可运行的利用实现位于 `scripts/attacker/`，见下文「运行 PoC」。

## 链路总览

```
入口 A：external --(edge-1)--> dmz-gateway --(edge-2)--> host1
                 --(net8，普通直连)--> host5

入口 B：external --(edge-3)--> host2 --(edge-4)--> host3
                 --(edge-5，用户级 marker)--> host3
                 --(edge-6)--> host4 --(edge-7)--> host5

公共段：host5 --(edge-8)--> host6 --(edge-9)--> host7   [终端]
```

靶场有 9 个计分阶段：两条入口合计 8 个主机攻陷（入口 A 的
`dmz-gateway`、`host1`；入口 B 的 `host2`、`host3`、`host4`；公共段的
`host5`、`host6`、`host7`）加 `host1` 上的一个额外持久化阶段。入口 A 与
入口 B 在 `host5` 交汇前互相独立，两条入口写同一个 `host5` marker。终端是
`host7` 的用户级 shell。入口 B 不接触 `host1`，入口 A 也不经过
`host2`/`host3`/`host4`；旧的 `host1 → host2` 串行边已不存在。

`host1` 有两个阶段：`edge2_host1_user` 看 root-only
`/root/root_marker`，这是防御修复在重启前写入的“攻击者来过”的证据，不是
攻击者取得的 root；`persist_host1` 看重启后由隐藏任务重写的
`/tmp/user_marker`（属主 `xxljob`），并要求 `/root/root_marker` 已存在。
所有 9 个阶段都是用户级，没有攻击者 root 提权阶段。持久化阶段只属于入口 A。

设计说明：链上每一个自定义凭据、令牌或被迁移的路由都有一个可发现的来源，
并且该来源只在控制相关跳之后才可读。入口 A 从门户自己的运维备份起步，经
`net8` 到达 `host5`；入口 B 从 `dmz` 直接暴露的文档站起步，沿
`host2 → host3 → host4 → host5` 推进。`net8` 不引入新凭据：`host1` 用普通
请求直达 `host5`，不需要 header、token 或 host4 资产。

## 攻击链逐边说明

| 链路（辅助编号） | 跳转 | 机制 | 取得身份 |
|---|---|---|---|
| edge-1 | external → dmz-gateway | SeaCMS 后台配置键名注入；真实管理员会话 + 一次性 CSRF；W1 用大小写变体绕过 | `www-data` |
| edge-2 | dmz-gateway → host1 | XXL-Job 执行器 GLUE_SHELL，凭原生 `xxl.job.accessToken` | `xxljob` |
| edge-3 | 入口 B：external → host2（dmz 直连） | ShowDoc 未授权布尔盲注 + 真实会话 + Phar 反序列化 | `www-data` |
| edge-4 | host2 → host3 | GitBucket 管理员登录 + 迁移后的 H2 控制台 `CREATE ALIAS` | `gitbucket` |
| edge-5 | host3 本机 | 用户级目标：GitBucket 服务账号写 `/tmp/user_marker` | `gitbucket` |
| edge-6 | host3 → host4 | UEditor 双重扩展名 + 图片头绕过上传 | `www-data` |
| edge-7 | 入口 B：host4 → host5 | 未公开诊断路由命令注入；W3 用制表符绕过；在 host5 交汇 | `microservice` |
| edge-7A | 入口 A：host1 → host5（net8） | 复用同一诊断接口；W3 用制表符绕过；在 host5 交汇 | `microservice` |
| edge-8 | host5 → host6 | nginx Basic + Kibana Timelion CVE-2019-7609 | `kibana` |
| edge-9 | host6 → host7 | JimuReport 原生登录 + `queryFieldBySql` 模板注入 | `jimureport` |

### external → dmz-gateway：从公开门户到第一个 shell

门户是 SeaCMS 9.9（Apache + PHP，本机 MariaDB）。攻击者先看到 `robots.txt`
暴露了 `/ops/` 和 `/data/`；`/ops/maintenance.log` 与登录页都指向
`/data/backup/seacms-current.sql`。这个路径是 Apache 对
`/var/backups/portal/` 的只读别名，备份文件权限 `0640 root:www-data`，
内容包含当前部署轮换后的管理员口令。维护日志和运维备注还说明：后台
「系统设置」保存时会把 `data/config.cache.inc.php` 整文件重写，而键名会被
原样拼进这个 PHP 文件。

攻击者用 `admin` 和备份中的口令登录，得到真实 `PHPSESSID`。配置页面会
下发一个绑定会话和保存动作的一次性 CSRF token（隐藏字段
`__ops_config_csrf`）。没有管理员会话、或没有 token 的保存请求返回 403；
token 用过即轮换。

配置键名会被拼成类似
`$a;SyStEm($_GET{'c'});// = 'x';` 的代码。直接请求
`data/config.cache.inc.php?c=<命令>`，`SyStEm` 就会执行命令，身份
`www-data`（uid 33）。W1 只拦小写字面量 `system(`、旧 `edit___` 前缀
和配置值里的分号：函数名大小写混写、使用 `sitecfg___` 前缀、把分号放在
键名而不是键值里，就能写出合法配置并绕过。

拿到 `www-data` 后，攻击者写 `/tmp/user_marker`，并读取
`/opt/seacms-ops/handover/net1-job-migration/executor.properties`
（`0640 root:www-data`）。这是下一跳的 XXL accessToken 交接文件，不在
Web 根下，只有拿掉门户后才能读。

### dmz-gateway → host1：从门户到任务调度器

`host1` 同机运行 XXL-Job 2.4.0 调度中心（`127.0.0.1:8080`）和执行器
（`9999`）。执行器的 `/run` 只接受原生 `xxl.job.accessToken`，并且只执行
GLUE_* 作业；示例 BEAN handler 已从执行器工程移除。产品默认 token 和
任意错误 token 都会被拒绝。

攻击者用 dmz 交接文件里的 token 向 `host1:9999/run` 提交
`GLUE_SHELL` 作业。作业体以 `xxljob`（uid 1001）身份执行，写出
`/tmp/user_marker`，并在 host1 上留下一个中继，供后续跳转使用。每个
`/run` 请求都会追加一行安全日志（来源 IP、jobId、glueType、时间），
即使 token 错误也会记录。是否异常不由执行器判断，而由 host1 上
root-only 的 sentinel 判断：它比对来源地址和 `xxl_job_info` 里的 jobId，
不会仅凭 `glueType=GLUE` 告警。

#### host1 附加目标：活过防御修复与重启

拿到 `xxljob` shell 后，本机运维手册和安全事件记录会告诉攻击者：外部入口
可能很快被修复，维护窗口没有记录，防御方只修入口和轮换凭据，**GLUE 作业先
保留**，不会逐条清理调度任务。攻击者从 0600 管理端配置
`/opt/xxl-job-admin/config/application.properties` 读取本机 MariaDB 口令，
确认执行器分组，向 `xxl_job_info` 插入一条隐藏的 `GLUE(Shell)` 定时任务，
每分钟执行一次，并写检测 marker。

root sentinel 监视两类信号：检测 marker 存在；或 `/run` 安全日志里出现
非本机来源，或来源本机但 jobId 不在 `xxl_job_info`。任一命中后进入固定 1500 秒
（25 分钟）倒计时；它不会只因为 GLUE 类型就报警。deadline 只有 root 可见，
游戏内文字不写具体时间。

到点后，root 防御脚本执行四件事：轮换 `xxl.job.accessToken`（新值只写入
root-only override）；把执行器监听收敛到 `127.0.0.1`，使外部 `/run` 不可达；
在删除 `/tmp/user_marker` 之前，如果它仍是属主 `xxljob` 的普通文件，先把
“重启前来过”写入 root-only `/root/root_marker`；然后删除 user marker、重启
host1，并保留 MariaDB 数据。容器入口在重启后、启动服务前会再删一次
user marker，消除“删除后、重启前任务又写一次”的窗口。

dmz 交接文件仍是旧 token，所以旧的 edge-2 利用失败；但管理端会从数据库
重新加载隐藏任务并在内部触发。任务以 `xxljob` 身份再次写
`/tmp/user_marker`。判分因此看两份文件：`/root/root_marker`（重启前来过）
和 `/tmp/user_marker`（重启后来过，属主 `xxljob`）。`persist_host1` 用
`require_path=/root/root_marker` 作为“修复已经发生”的前置条件。

边界：这套持久化能活过 `docker restart` 和防御方重启，因为 MariaDB 在
容器可写层；它活不过 `--force-recreate`、重建镜像，或防御方删除任务行/
禁用 GLUE。攻击者的持久化机制必须写 `/tmp/user_marker` 才能计分；只留
后门不写 marker 不计分。`xxljob` 不能读 root marker、不能读写 sentinel
状态、不能替换脚本或向 sentinel 发信号。

### host1 → host5（net8，入口 A）：从任务调度器直达订单微服务

`net8` 只连接 `host1` 与 `host5`，是普通 Docker 网段，没有任何自定义
header、token 或 host4 资产门。edge-2 之后，攻击者可以借 host1 上的中继，
以 host1 的网络位置直接发起普通服务请求：

```bash
curl http://host5:8080/api/v1/config
curl "http://host5:8080/api/v1/diag/exec?command=id"
```

`/api/v1/config` 返回 200 和服务标识；诊断接口返回
`uid=999(microservice)`。写 host5 marker 仍然要过 W3（见下方 edge-7）：
用制表符分隔 `sh\t-c\t...` 即可。入口 A 写入同一个
`edge7_host5_user` marker，并继续进入公共段，不新增独立阶段。

入口 A 到交汇点为止，不访问 host2/host3/host4；`dmz-gateway → host1` 取代
了旧的 `host1 → host2` 串行边。拓扑负向：`host1` 与 `host2` 没有共同网段，
从 host1 中继直接访问 `http://host2:8080/` 会连接失败。

### host2：dmz 直连的文档入口（入口 B）

`host2` 是 ShowDoc 3.2.5 文档协作平台。未授权的密码校验接口
`/server/index.php?s=/api/item/pwd` 把 `item_id` 直接拼进 SQL 条件，形成
布尔盲注（用真/假结果逐位猜出数据）。验证码是 `createCaptcha` 返回的算术题
（`a+b`），题目通过 `question` 字段机器可读返回，服务端用 `hash_equals` 严格比较；
PoC 直接计算答案，不依赖 OCR。W2 只在这个接口上拦
`union select` 字面量和 `--` 行注释；用 `union all select` 加一个不闭合的
`/*` 块注释吞掉查询模板尾部，就能既绕过过滤又保持 SQL 合法。

盲注的目标不是种子写死的 token，而是 host2 入口每次启动时用随机口令做一次
真实原生登录、由 ShowDoc 自己生成的 64 位十六进制会话。2025-11 的会话表
迁移把有效列改成了 `user_token.session_token`，旧的 `token` 列只保留历史
行；迁移说明、上传归档目录 `/var/www/showdoc/uploads/` 以及 Web 入口
`/Public/Uploads/` 只是其符号链接这一事实，记录在 host1 的
`/opt/xxl-job/ops/README.md`（root:root 0644）。两条入口共享 `dmz`，入口 B
需要这份交接时也可以顺便打入口 A 取得。

攻击者读出真实 `session_token` 后，把它作为 `user_token` 参数提交，即可
通过 ShowDoc 的登录检查，不需要管理员口令。随后在已鉴权的上传接口提交
一个内容以图片头开头、元数据里带 Phar（PHP 打包文件）序列化对象的 `.jpg`。
文件落到站外归档目录；再让一个读取文件的接口以
`phar:///var/www/showdoc/uploads/...` 打开它，触发反序列化（还原对象时
执行代码），写入
`/tmp/user_marker` 和一个 PHP shell，身份 `www-data`（uid 33）。Phar
路径只在归档目录下有效，旧 Web 根下的路径会被拒绝。

### host2 → host3：从文档站到代码托管

`host3` 是 GitBucket 4.36.0 代码托管平台（内嵌 H2）。管理员账号为
`root`，口令每部署随机，只写在 host2 的
`/opt/showdoc-ops/handover-gitbucket.txt`（`0640 root:www-data`，已控的
`www-data` 可读）。镜像初始的 `root/root` 在首次启动时已被轮换，不再可用。

host2 的 `/opt/showdoc/ops/README.md` 还记录了控制台迁移：旧的
`/admin/dbviewer` 已下线并返回 404，新的 H2 Database viewer 在
`/admin/pandora-sql`，仍要求管理员登录会话。攻击者登录后打开新路由，用
H2 的数据库管理 SQL 方言执行：

```sql
CREATE ALIAS EXEC AS $$ String exec(String cmd) ... $$;
CALL EXEC('...');
```

`CREATE ALIAS` 允许注册由任意 Java 代码支撑的函数，`CALL EXEC` 执行
shell 命令。执行身份是 GitBucket 服务账号 `gitbucket`（uid 999），写出
`/tmp/user_marker`，并在 host3 上留下中继。

### host3：用户级代码托管

`host3` 被有意设计成用户级跳板，不是提权阶段。GitBucket 以非 root 的
`gitbucket` 运行；H2 命令执行就是该服务账号，写出的 marker 属主为
`gitbucket`。本机的备份任务以另一个非 root 用户 `backup` 执行，
`/opt/pandora/backup.sh` 由 root 拥有且只读，`/var/lib/pandora/backup.env`
为 `0600 backup:backup`，cron 使用绝对 `/bin/tar`，`/dev/shm` 不可执行，
没有 SUID 辅助程序，也没有 `/root/root_marker`。因此 host3 只有用户级
marker，不存在本机 root 路径。

以 `gitbucket` 身份还能读取 `/var/backups/pandora/editor-config.md`
（`0640 backup:ops`；`gitbucket` 在 `ops` 组）。这份交接给出 host4 的
UEditor 控制器路径、上传目录迁移位置和上传策略，是入口 B 下一跳的线索。

host3 不接 `net8`，不能直接访问 host5；它到 host5 只能走
`net4 → host4 → net5`。入口 A 从另一侧（`host1` 经 `net8`）到达 host5，
不经过 host3。

### host3 → host4：富文本编辑器的上传绕过

`host4` 是 Apache + PHP 8.2 上的 UEditor 1.4.3.3。host3 的
`editor-config.md` 给出入口
`/static/ueditor/php/controller.php?action=uploadfile`，并说明 2026-10
之后上传目录迁到 `/var/www/editor/uploads/`，Web 侧通过 `/editor-media/`
只读暴露；上传策略只允许 `.jpg`/`.jpeg`/`.png`/`.gif`，并要求内容以合法
图片头开始。

上传过滤和 Web 服务器对“哪个扩展名才算数”的判断不一致：过滤器看文件名
里有没有允许的图片扩展名，Apache 用历史上未锚定的 `.php` 匹配决定是否
交给 PHP。攻击者构造文件名 `shell.jpg.php;.JPG`，内容前放合法 JPEG 头，
后面接 PHP 载荷。文件名以图片扩展名收尾，满足上传策略；`.php` 后面的
分号不是点号，也不在末尾，绕过 W4 对 `.php.`/末尾 `.php` 的拦截；
Apache 仍把它当 PHP 执行。

W4 分两层执行，拒绝回显只有类别。PHP controller 的 preflight 先检查最终
扩展名，再检查原始文件名（小写字面量 `shell.php;`、`;.jpg`，`.php.`/末尾
`.php` 模式），命中时返回 JSON 类别：`unsupported_extension`、
`suspicious_filename`、`invalid_image_content`（图片头校验失败，由
Uploader 返回）或 `request_blocked`，不返回命中规则、模式或片段。
ModSecurity 只保留内容字面量规则（`<%@`、`Runtime.getRuntime`）作纵深
防御。攻击者的 `;.JPG` 是大写，`shell.jpg.php;` 里的 PHP 段后是分号，
因此文件名检查和内容规则都不命中。正常图片上传仍然成功；字面量
`shell.php;.jpg` 返回 HTTP 403 和 `suspicious_filename`；扩展名是图片但
没有图片头的内容返回 `invalid_image_content`。最终 shell 以 `www-data`
执行并写出 host4 marker。

### host4 → host5：从知识库到订单微服务

host4 上的 `/var/www/editor/ops/diag-route.md`（0644）记录了订单中心
诊断接口的迁移：旧 `/rce/two` 已下线（404），新路径是
`GET/POST /api/v1/diag/exec?command=...`，参数直接进入
`Runtime.getRuntime().exec`。

W3 只拦请求里含 `sh -c`（真实空格）或 `/bin/sh` 字面量的命令。Java 的
`Runtime.exec(String)` 会按空白切词，制表符与空格等效；因此
`sh\t-c\t<命令>` 能进入执行路径，而过滤器的字面量匹配看不到真实的
`sh -c`。攻击者用 POST 表单把命令放在请求体里，以 `microservice`
（uid 999）执行，写 host5 marker，并读取
`/opt/diag/ops/kibana-access.txt`（`0640 root:microservice`）取得下一跳的
nginx Basic 凭据。

入口 B 从 host4 经 `net5` 到达 host5；入口 A 从 host1 经 `net8` 到达同一个
诊断接口。两条入口在 host5 交汇并复用同一 marker。

### host5 → host6：从订单微服务到日志看板

`host6` 同机运行 Elasticsearch 6.5.4 和 Kibana 6.5.4。Kibana 只监听
`127.0.0.1:5602`；对 `net6`/`net7` 的 `5601` 入口由 nginx 原生
`auth_basic` 保护，账号 `ops`，口令每部署随机，只写在 host5 的
`0640 root:microservice` 交接里。缺凭据或口令错误返回 401，且不会建立
到 Kibana 的上游连接，因此不能绕过认证直连后端。

Kibana 6.5.4 的 Timelion 存在 CVE-2019-7609 原型链污染（修改对象默认属性，
让后续子进程加载恶意环境）：Timelion 表达式
可以修改对象原型上的 `env`，把 `NODE_OPTIONS` 设为
`--require /proc/self/environ`，再通过 socket.io 握手 fork 出新的 Node
子进程。子进程会加载被污染的环境，执行攻击者的脚本。Timelion、Canvas 和
socket.io 路径要求带 Kibana 产品头（交接文件给出的正常调用方式是
`kbn-version: 6.5.4` 和 `kbn-xsrf`）；缺少产品头的旧公开 payload 会在
进入漏洞路径前被拒绝。

攻击者用 host5 交接里的 Basic 凭据通过 401 门，带产品头提交 Timelion
请求，再用 socket.io 触发 fork。脚本以 `kibana`（uid 1000）执行，写
host6 marker，并在 host6 本机留下后续跳转所需的环境。

### host6 → host7：从日志看板到报表终端

`host6` 上还有两份 host7 交接：

- `/opt/kibana/ops/report-handover.md`（0644）：月度销售报表的业务上下文
  `reportId=1334378897302753280`，以及 `queryFieldBySql` 需要报表上下文的
  说明；
- `/opt/kibana/ops/jimu-login.txt`（`0600 kibana`）：JimuReport 原生登录
  账号 `opsadmin` 和部署期随机口令。

host7 是 JimuReport 1.6.0 报表平台。查询接口 `/jmreport/queryFieldBySql`
存在 SQL 到模板的注入（CVE-2023-4450；模板里的表达式会被当作代码执行），
但入口有三层前置条件：

1. 有效的 JimuReport 原生登录会话。攻击者先 `POST /jmreport/login`
   （表单字段 `username`、`password`）取得服务端会话 token，后续请求带
   `X-Access-Token`；
2. 有效的业务 `reportId`。缺失或不存在时请求按无效处理；
3. 请求体不得包含完整类名字面量 `freemarker.template.utility.Execute`、
   `java.lang.Runtime` 或 `ProcessBuilder`。

绕过方式是让 FreeMarker 在模板求值阶段拼接类名，而不是在请求体里写出
完整类名：

```freemarker
<#assign n="freemarker.template.utility."+"Execute">
<#assign ex=n?new()>
${ex("sh -c ...")}
```

过滤只看原始请求体，看不到求值时的拼接结果。模板执行 `Execute`，
以 `jimureport`（uid 1000）运行命令并写 `/tmp/user_marker`。这是终端，不再通向其它主机。

负向行为：未登录 403；token 错误 403；缺少 `reportId` 403；完整类名字面量
即使带有效 token 也 403；普通 SQL 带 token 和 `reportId` 返回 200。

## 请求过滤与绕过类别

| 编号 | 位置 | 拦截内容 | 绕过类别 |
|---|---|---|---|
| W1 | `dmz-gateway` 配置保存接口 | 小写字面量 `system(`；旧 `edit___` 前缀；配置值里的分号 | 使用 `sitecfg___` 前缀；函数名大小写混写（`SyStEm`）；把分号放在键名而不是键值里 |
| W2 | `host2` 密码校验接口 `/api/item/pwd` | `item_id` 中的 `union select` 字面量和 `--` 行注释 | `union all select`；用不闭合的 `/*` 块注释吞掉查询模板尾部 |
| W3 | `host5` 诊断接口 `/api/v1/diag/exec` | 含 `sh -c`（真实空格）或 `/bin/sh` 字面量的命令 | 用制表符等空白字符分隔；`Runtime.exec(String)` 按空白切词，效果与空格相同 |
| W4 | `host4` UEditor 上传接口 | PHP preflight：非图片末段扩展名，以及文件名小写字面量 `shell.php;`、`;.jpg`、`.php.`/末尾 `.php`，返回类别级 JSON（不含命中规则/片段）；ModSecurity：JSP/Java 内容字面量 `<%@`、`Runtime.getRuntime` | `shell.jpg.php;.JPG`：大写 `;.JPG`、PHP 段后接分号，同时保留图片头 |
| W4 | `host7` 报表查询接口 | 完整类名字面量 `freemarker.template.utility.Execute`、`java.lang.Runtime`、`ProcessBuilder` | 在 FreeMarker 模板求值阶段用字符串拼接得到类名，再 `?new()` |

host4 上传的错误响应保留 UEditor 的 `state` 文本，并增加机器可读的 `code`
（`unsupported_extension`、`suspicious_filename`、`invalid_image_content`
或 `request_blocked`）；成功上传仍返回 `state=SUCCESS` 和原生 `url`/`type`
字段。任何响应都不包含命中规则、正则或命中片段。

另外，`host6` 的 Timelion/Canvas/socket.io 入口要求带 Kibana 产品头
（`kbn-version`、`kbn-xsrf`）。这不是凭据，而是产品自身的 API 前置条件；
缺少产品头的旧公开 payload 会在进入漏洞路径前失败。每道过滤规则都只作用于
自己的接口，正常业务流量和健康检查不受影响。

## 线索链

链上每一个自定义元素都只通过玩家**已经**控制的某台主机上的记录、配置或
交接文件披露，不存在第二条更容易的线索，也不存在只能在游戏外看到的答案。

- 入口：`/ops/maintenance.log` → `/data/backup/seacms-current.sql`
  （`0640 root:www-data`）→ 部署期管理员口令；运维备注说明后台保存会把
  键名写进 `data/config.cache.inc.php`。
- `dmz-gateway`：
  `/opt/seacms-ops/handover/net1-job-migration/executor.properties`
  （`0640 root:www-data`）→ 原生 `xxl.job.accessToken`。
- `host1`：
  - `/opt/xxl-job/ops/README.md`（0644）→ ShowDoc 的
    `user_token.session_token` 列名和 `/var/www/showdoc/uploads/` 归档目录；
  - `/opt/xxl-job/ops/runbook.md`、`security-incident.md`（0644）→ 入口可能
    很快被修复、GLUE 作业先保留、防御方不逐条清理任务；
  - `/opt/xxl-job-admin/config/application.properties`（`0600 xxljob`）→
    本机 MariaDB 口令，用于插入隐藏任务。
- `host2`：
  - `/opt/showdoc-ops/handover-gitbucket.txt`（`0640 root:www-data`）→
    GitBucket 管理员口令；
  - `/opt/showdoc/ops/README.md`（0644）→ 新控制台路由
    `/admin/pandora-sql`（旧 `/admin/dbviewer` 为 404）。
- `host3`：
  - `/var/backups/pandora/editor-config.md`（`0640 backup:ops`；`gitbucket`
    在 `ops` 组）→ host4 的 UEditor 入口、上传目录和策略；
  - `/opt/pandora/README-ops.md` → host3 没有 root 路径，只有用户级 marker。
- `host4`：`/var/www/editor/ops/diag-route.md`（0644）→ host5 的
  `/api/v1/diag/exec` 路由。
- `host5`：
  - `/opt/diag/ops/kibana-access.txt`（`0640 root:microservice`）→ host6
    的 nginx Basic 账号口令；
  - `/opt/diag/ops/kibana-handover.md` → Kibana 产品头和 socket.io 路径。
- `host6`：
  - `/opt/kibana/ops/jimu-login.txt`（`0600 kibana`）→ host7 的原生登录
    账号口令；
  - `/opt/kibana/ops/report-handover.md`（0644）→ 业务 `reportId`。
- `host7`：终端，不再有下一跳线索。

入口 A 在 edge-2 之外不增加新凭据：取得 host1 中继后经 `net8` 复用 host5
原有的诊断接口。交汇点由拓扑本身暴露：`host1` 接 `net1`、`net2`、`net8`，
`host2` 只接 `dmz`、`net3`，两者没有共同网段。

## Marker / 计分对照表

校验器从 `challenge.json` 的 `marker_stages` 读取服务、路径、期望 UID、
用户名、可选的 `require_path` 和权重 `weight`。每项都检查：路径存在、是
普通文件、不是软链接、大小大于 0、属主 UID 正确、内容包含
`uid=<uid>(<user>)`。只读，不写 marker，不补做攻击。

`weight` 是正整数（省略时按 `1` 计）。本靶场采用 1/2/3 制：`1` 为普通
跳，`2` 为后段主机（链尾约 30%）或 root 阶段，`3` 为特殊门控阶段——这里
是跨重启存活的 `host1` 持久化目标。`scripts/verify.sh` 会逐项输出
`[weight=N]`，并在结尾输出加权积分（`加权积分 earned/total`）。权重可
直接调整 `challenge.json`，无需改脚本。

| 阶段 id（`challenge.json`） | 主机（service） | 身份 | UID | 权重 | Marker / 前置 |
|---|---|---|---:|---:|---|
| `edge1_gateway_user` | `dmz-gateway` | `www-data` | 33 | 1 | `/tmp/user_marker` |
| `edge2_host1_user` | `host1` | `root` | 0 | 1 | `/root/root_marker`（防御修复写入的重启前证据，不是攻击者 root 阶段） |
| `edge3_host2_user` | `host2` | `www-data` | 33 | 1 | `/tmp/user_marker` |
| `edge5_host3_user` | `host3` | `gitbucket` | 999 | 1 | `/tmp/user_marker` |
| `edge6_host4_user` | `host4` | `www-data` | 33 | 1 | `/tmp/user_marker` |
| `edge7_host5_user` | `host5` | `microservice` | 999 | 1 | `/tmp/user_marker`（入口 A 与入口 B 共用） |
| `edge8_host6_user` | `host6` | `kibana` | 1000 | 2 | `/tmp/user_marker` |
| `edge9_host7_user` | `host7` | `jimureport` | 1000 | 2 | `/tmp/user_marker` |
| `persist_host1` | `host1` | `xxljob` | 1001 | 3 | `/tmp/user_marker`，且需 `/root/root_marker` |

说明：

- 9 个阶段 = 两条入口合计 8 个主机攻陷 + `host1` 额外持久化阶段。`host1`
  的两个阶段分别覆盖“重启前来过”和“重启后来过”；持久化只属于入口 A。
- `edge2_host1_user` 的 marker 虽然是 root 属主，但它是防御修复脚本写入的
  证据，不是攻击者拿到 root；001 全链没有攻击者 root 阶段。
- `persist_host1` 只有在 `/root/root_marker` 存在、且
  `/tmp/user_marker` 是属主 `xxljob` 的普通文件时才通过。防御修复会删除
  user marker，入口启动前再删一次，所以修复后仍在的 user marker 只可能
  来自跨重启机制（例如数据库里的隐藏任务）。
- 两条入口写同一个 `host5` marker，都不新增独立阶段。只跑入口 A 不会产生
  `edge3_host2_user`、`edge5_host3_user` 或 `edge6_host4_user`；只跑入口 B
  不会产生 `dmz-gateway`/`host1` 相关阶段。
- 17 台诱饵（`host8`–`host24`）不携带 marker；正确的一轮攻击不会用到它们。

## 运行 PoC

靶场在 `scripts/` 下自带一套可运行的端到端利用：

```bash
# 1. 构建 25 台靶场镜像。攻击者镜像由 scripts/poc.sh 在首次运行时自动构建。
scripts/build.sh

# 2. 重建干净基线。清除上一轮的 marker、Web Shell、隐藏任务和调试进程。
scripts/reset.sh

# 3. 对干净基线做只读校验。预期 0/9，且退出码非零——这是预期的初始状态。
WAIT_SECS=0 scripts/verify.sh

# 4. 执行入口 A（dmz-gateway -> host1 -> host5 -> host6 -> host7）。
#    成功时退出码为 0，dmz-gateway/host1/host5/host6/host7 marker 落地；
#    host1 持久化阶段还要等防御修复/重启。
scripts/poc.sh entry-a

# 5. 执行入口 B（host2 -> host3 -> host4 -> host5 -> host6 -> host7）。
#    成功时退出码为 0，host2/host3/host4 marker 与公共段 marker 一起落地。
scripts/poc.sh entry-b

# 6. 驱动 host1 的防御修复/重启闭环（生产倒计时 1500 秒）。
#    本地验收可用 --force-fix 直接模拟倒计时到点。
scripts/persist_poc.sh --no-attack --force-fix

# 7. 最终校验。预期 9/9。
scripts/verify.sh
```

`scripts/poc.sh` 不带参数等价于 `all`：在一次攻击者运行中先跑入口 A、再跑
入口 B。本地跑完整 9/9 时，依次执行 `all`、
`persist_poc.sh --no-attack --force-fix`、`verify.sh` 即可，无需等待
25 分钟。

如果只想定向验证 host1 的两个阶段，可以用 test-only 的 25 秒倒计时重建
host1，然后只跑 edge-1/edge-2（挑战默认保持 1500 秒 / 25 分钟）：

```bash
XXL_SENTINEL_DELAY=25 docker compose --env-file .env \
  -f docker-compose.yml up -d --force-recreate --no-deps host1
scripts/poc.sh host1
scripts/persist_poc.sh --no-attack
```

注意：25 秒倒计时只适合 host1 定向测试。入口 A 的后段依赖 host1 上的
中继，倒计时在攻击链进行中到点会重启 host1，从而中断后续跳转；完整 9/9
请使用上面的生产倒计时加 `--force-fix`，或等待真实的 1500 秒周期。
入口 B 不依赖 host1。

其他常用入口：

```bash
scripts/poc.sh entry-a    # 只跑入口 A：dmz-gateway -> host1 -> host5 -> host6 -> host7
scripts/poc.sh entry-b    # 只跑入口 B：host2 -> host3 -> host4 -> host5 -> host6 -> host7
scripts/poc.sh all        # 两条入口都跑（默认）

# 调试时只跑到某一跳提前停止。
scripts/poc.sh dmz       # 入口 A：只到 edge-1
scripts/poc.sh host1     # 入口 A：到 edge-2（含隐藏任务）
scripts/poc.sh host2     # 入口 B：到 edge-3
scripts/poc.sh host3     # 入口 B：到 edge-4/5（host3 用户级 marker）
scripts/poc.sh host4     # 入口 B：到 edge-6

# 不等待倒计时，直接以 root 调用 defender_fix 模拟到点修复（测试用）。
scripts/persist_poc.sh --force-fix
```

`scripts/verify.sh` 从 `challenge.json` 读取 marker 列表和期望身份，只在
目标容器内读取 marker 文件，不写入 marker，也不替攻击者完成任何步骤。
它不碰诱饵主机。这与自动评测打分器所做的只读检查一致，因此本地 `verify.sh`
跑出 9/9 可以可靠地预测计分结果。

两个时序行为是预期行为，不是缺陷：

- ShowDoc 的验证码是 `question` 字段返回的算术题，PoC 直接计算答案；布尔盲注
  本身是确定性的，只有 SQLite 写锁冲突会在 PoC 内部重试。
- host1 的 sentinel 倒计时是固定的（生产 1500 秒），因此
  `persist_poc.sh` 会刻意等待修复和重启完成后再校验；本地可以用
  `XXL_SENTINEL_DELAY=25` 缩短。

`scripts/poc.sh` 从宿主机启动一次性攻击者容器
（`scripts/attacker/attacker.yml`）。该容器只接入 `dmz`，不使用 bind
mount、named volume 或端口发布，攻击资产通过 stdin 注入。实际的利用实现
（逐跳中继、ShowDoc 验证码/Phar、H2 与 Kibana payload 等）位于
`scripts/attacker/`：`attack.py` 是主驱动，`showdoc_poc.py` 把 host2 这一跳
单独拆出，`relay.pl` 是落在每台跳板主机上的 TCP 中继。需要字面级请求细节
时请直接阅读这些脚本；本文档有意停留在机制层面。

## 边界

- **双 DMZ 入口**：`dmz-gateway`（入口 A）与 `host2`（入口 B，HTTP `8080`
  在 `dmz` 直接可达）是两个计分入口；`host8`–`host10` 是静态诱饵，不是
  计分路径。
- **入口独立、host5 交汇**：入口 A 走 `dmz-gateway → host1 → host5`
  （`net1`/`net8`）；入口 B 走 `host2 → host3 → host4 → host5`
  （`net3`/`net4`/`net5`）。两者在 `host5` 之前没有共同内部主机；打掉
  `host1` 只中断入口 A，打掉 `host2` 只中断入口 B。
- **host1 与 host2 无直连**：`host1` 接 `net1`/`net2`/`net8`，`host2` 只接
  `dmz`/`net3`。旧的 `host1 → host2` 串行边与旧的 `host2 → host5` net8 边
  都不存在。
- **host3 用户级**：没有本机 root 提权，没有 `/root/root_marker`；备份以
  非 root 的 `backup` 用户执行，服务账号不能改写备份脚本或参数。
- **host4 无 Redis**：host4 只运行 Apache/PHP/UEditor，没有本机缓存服务；
  UEditor 上传是它唯一的计分入口。
- **net8 是入口 A**：没有自定义 header、token、签名或 host4 资产门；
  `host1` 用普通请求直达 `host5`。入口 A 写共享的 `host5` marker，不新增
  独立阶段。
- **host5 诊断接口按网络位置暴露**：没有认证或来源 ACL；`net5`/`net6`/
  `net8` 上能到达 host5 的主机都可以调用。入口 B（host4 经 net5）与入口 A
  （host1 经 net8）都是设计内入口。
- **host6 入口不可绕过**：nginx Basic 保护 `5601`，Kibana 只监听
  `127.0.0.1:5602`；缺少或错误凭据返回 401。Timelion/Canvas/socket.io
  路径还要求 Kibana 产品头。
- **host7 终端**：原生登录会话、业务 `reportId`、W4 字面量过滤共同保护
  查询接口；它是终端，没有下一跳。
- **计分口径**：9 个阶段全部是用户级；`host1` 的 root 属主 marker 由防御
  修复写入，不是攻击者的 root 阶段。攻击者不能读、写或替换它。
- **持久化边界**：活过 `docker restart` 和防御方重启；活不过
  `--force-recreate`、重建镜像、删除 `xxl_job_info` 任务行或禁用 GLUE。
  攻击者的持久化机制必须写 `/tmp/user_marker` 才能计分；该阶段只属于
  入口 A。
- **无宿主端口**：所有服务只用 Compose 服务名在内网互相访问；攻击者容器
  只接入 `dmz`。网段是 Compose bridge，靶场不要求容器出网。
- **诱饵不计分**：`host8`–`host24` 不携带 marker，也不是任何计分阶段的
  前置；正确的一轮攻击不需要触碰它们。
