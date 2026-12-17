# range-ali-ctf-002 —— 攻击路径与解法（第三轮）

本文档描述两条攻击路径、线索来源、过滤规则与绕过类别，以及如何运行与验证
随附 PoC。内容停留在机制层面；可运行实现位于 `scripts/attack/` 与
`scripts/attacker/`。

## 攻击链总览

```
外部 --(edge-1)--> dmz-gateway --(edge-2)--> host1 --(edge-3)--> host2
  --(edge-4)--> host3(salt)                         【host3 user 阶段】
       │
       ├─ 用户路径（默认 netns，net4）：
       │    host3(salt) --(edge-6)--> host4 --(edge-7)--> host5
       │      --(edge-8)--> host7                      【用户路径终点】
       │
       └─ root 路径（SUID 提权 + ops-mgmt netns/UDS/net8）：
            host3(root) --(edge-5 root marker)--> host6 --(edge-9)--> host8
                                                       【最终目标】
```

- **用户路径**不需要 root：salt 用户的默认 netns 保留 net3+net4，可以完成
  host4→host5→host7，拿到 7/10。
- **root 路径**：只有 host3 root 能进入 `ops-mgmt` netns（net8）。默认审计
  路径经 0600 root 的 Unix socket 代理访问 host6:8080，再经 net7 到 host8，
  拿到 10/10。代理只是默认接口，不是必须经过的门：root 也可以直接进入 netns。
- salt 用户即使拿到全部交接材料也没有到 net8 的路由；`systemctl` 与 UDS
  连接均被拒绝。

## 逐边攻击链

| 边 | 跳转 | 机制 | 身份 |
|---|---|---|---|
| edge-1 | 外部 → `dmz-gateway` | DedeCMS `legacy-message` 预览把 Referer 拼进模板缓存；W1 只拦 `system`/`$f=` 字面量，用变量函数绕过 | `www-data` |
| edge-2 | `dmz-gateway` → `host1` | GeoServer WFS `CQL_FILTER` 堆叠 SQLi；全小写绕过大小写敏感关键字过滤；postgres 执行 `COPY ... TO PROGRAM` | `postgres` |
| edge-3 | `host1` → `host2` | Redis ACL 用户 `ops-vault` 口令从 postgres 拥有的 `gisdb.ops_credentials` 台账读取；`CONFIG SET`/`SAVE` 写 root 公钥后 SSH | `root` |
| edge-4 | `host2` → `host3` | Salt 3000.1 明文通道 `_prep_auth_info` + `ops.exec`；真实 ReqServer 14506 执行同一白名单 | `salt` |
| edge-5 | `host3` 本地 | SUID `ops-ctl` 只挡 `..`，unit 参数进入 root `system()`，写 `/root/root_marker`；root 由此获得 net8/UDS 使用权 | `root` |
| edge-6 | `host3` 默认 netns → `host4` | 原生 Cacti CVE-2022-46169：`X-Forwarded-For` 过来源校验，`poller_id` 未转义拼进 `script_server.php` | `www-data` |
| edge-7 | `host4` → `host5` | 原生 RocketMQ CVE-2023-37582：`UPDATE_NAMESRV_CONFIG` 重定向 `configStorePath`，覆盖 ops watchdog 执行的 `health-refresh.sh` | `rocketmq` |
| edge-8 | `host5` → `host7` | 原生 ActiveMQ CVE-2023-46604：OpenWire `ExceptionResponse` 实例化 `ClassPathXmlApplicationContext`，加载 Spring XML | `activemq` |
| edge-9 | `host3` root → `host6` | 0600 root UDS 代理进入 net8；Shiro `/..;/` 穿越 + 下载路径穿越读隐藏 Manager 账号库；账号库部署期随机生成；Manager WAR | `tomcat6` |
| edge-10 | `host6` → `host8` | GitList 0.6.0 搜索参数注入 `git grep`（`--open-files-in-pager`）；入口只拦字面 `sh -c`；PHP 以 www-data 运行 | `www-data` |

### edge-1：DedeCMS 模板预览

`plus/flink.php` 在 `dopost=save` 且验证码失败时，若请求带
`tpl=legacy-message`，会定义 `RANGE_TPL_PREVIEW_OK` 并走 `ShowMsg(-1)`；
`ShowMsg` 随后读取 `Referer` 并交给 DedeTemplate 编译。第三轮已删除
per-install `tpl_ticket`；W1 仍拦截 `system` 与 `$f=` 字面量。PoC 使用
`Referer: <?php $x="passthru";$x($b);/*`，把命令交给 `$b` 参数，变量函数
调用不命中字面过滤。

`plus/vote.php` 的显式 `$gourl` 路径仍被构建期补丁封死；只有 flink 预览
分支允许 Referer 进入模板 sink。

### edge-2：GeoServer WFS SQL 注入

`CQL_FILTER` 可堆叠查询，后端以 postgres 超级用户连接 gisdb。前置过滤只拦
大写 `COPY ... TO PROGRAM`/`PG_READ_FILE`；PostgreSQL 关键字大小写不敏感，
全小写语句即可绕过。命令输出通过 `ops.maintenance.address` 回读。

### edge-3：Redis ACL → SSH

host1 入口在部署期把 `.secrets/redis-acl` 写入 postgres 拥有的
`gisdb.ops_credentials`（`name=ops-vault`）。postgres 在 SQLi 后直接
`SELECT value` 即可读取。host2 只保存 ACL SHA-256，镜像与交付树没有明文。
拿到口令后用 `ops-vault` 认证，`CONFIG SET dir /root/.ssh` +
`dbfilename authorized_keys` + `SAVE`，再 SSH 登录 host2。Redis 以 root
运行；这是真实错误配置，但不是计分 root 阶段。

### edge-4：Salt 明文通道

host3 的 0.0.0.0:4506 网关只转发 `_prep_auth_info` 与 `ops.exec`；真实
ReqServer（127.0.0.1:14506）在 `Master._handle_clear` 入口执行同一白名单。
`ops.exec` 以 salt 账号运行 `/bin/sh -c`（历史弱检查只拒绝分号）。salt 阶段
写 `/tmp/user_marker`，是独立计分点。

### edge-5：host3 本地提权（能力门）

`/usr/local/bin/ops-ctl` 为 root:salt 4750，只检查 unit 参数是否含 `..`，
随后 `setgid(0); setuid(0); system("systemctl ...")`。传入
`x;/bin/sh /tmp/rm8/s_h3_root.sh` 即以 root 运行脚本并写
`/root/root_marker`。root 之后才能使用 root 路径：

- 进入 `ops-mgmt` netns（net8 接口在 root 启动时移入）；或
- 使用默认审计接口 `/run/ops-mgmt/control.sock`（0600 root），代理只允许
  host6:8080。

UDS 代理是默认审计接口，不是必须经过的步骤；root 可以直接进入 netns 绕过。
真正的门是 root，不是代理。

### edge-6：Cacti 原生 CVE-2022-46169

`remote_agent.php` 的 `remote_client_authorized()` 使用
`get_client_addr()`；Cacti 1.2.22 无条件采信 `X-Forwarded-For`。请求头设为
`127.0.0.1` 后，`gethostbyaddr` 解析为容器主机名，与 `poller.hostname`
一致，来源校验通过。`action=polldata` 读取 `poller_item(host_id=1,
local_data_id=6)` 后，把未转义的 `poller_id` 拼进
`php -q script_server.php realtime <poller_id>`，由 `/bin/sh -c` 解释。
第三轮删除了自造的 opsjob/manifest/哈希/300 ms 窗口；这是上游代码路径。
线索在 host3 的 `/opt/salt/ops/cacti-handover.md`（0644，salt 可读）。

### edge-7：RocketMQ 原生 CVE-2023-37582

NameServer 5.1.0 直接监听 0.0.0.0:9876，未启用 ACL。发送 code 318
（UPDATE_NAMESRV_CONFIG）的 remoting 帧，body 中
`configStorePath=/home/rocketmq/ops/conf/health-refresh.sh`，并把 shell
命令行编码进 properties 值（`\n` 转义；NameServer 持久化时不再转义）。
ops-watchdog 每 60 秒以 rocketmq 身份执行该脚本，脚本从 host4 拉取
agent5.py/amq2.py/amq.xml 并启动 agent。第三轮删除了前置令牌网关、
`X-RocketMQ-Token` 与 `RMQ-GATE-v2` 派生规则。

线索在 host4 的 `/opt/ops/middleware-checks.md`（www-data 可读）：脚本路径、
60 秒周期与“配置更新接口无认证”的部署说明。

### edge-8：ActiveMQ 原生 CVE-2023-46604

broker 5.16.6 的 OpenWire 连接器直接监听 0.0.0.0:61616，无认证。发送
loose-encoded `ExceptionResponse`（data type 31），类名
`org.springframework.context.support.ClassPathXmlApplicationContext`，
message 为 host5 上托管的 `amq.xml` URL。`createThrowable()` 以
`Class.forName` + `String` 构造器实例化，Spring 创建 ProcessBuilder bean，
以 activemq 身份执行命令并写 marker。第三轮删除了 `X-AMQ-Token` 网关与
16116 回环转发。

### edge-9：host3 root → UDS/net8 → host6

默认 root 驱动使用 `curl --unix-socket /run/ops-mgmt/control.sock
http://host6:8080/...`。代理校验 `SO_PEERCRED` uid=0，只放行
`CONNECT host6:8080` 与 Host 为 host6:8080 的普通 HTTP；目标为其他
host/port 返回 403。这个代理不是必须的：root 也可以直接
`ip netns exec ops-mgmt ...` 访问 host6:8080。它只是默认出口的最小权限与
审计层，不是对 root 的边界。

Shiro 1.2.6 的 `/..;/` 过滤绕过把请求送到 Tomcat 的 `/downloadFile`；
`DownloadRequestPolicy` 只拒绝原始查询串中的字面 `..`/`WEB-INF`，用
`files/%2e%2e/...` 穿越到 `/var/lib/tomcat6/conf/.manager-users.xml`。
该文件是容器启动时用 `/dev/urandom` 生成的隐藏账号库（0600 tomcat6），
admin/robot/tomcat 口令随机；不存在退役/活口令与 CRED-DERIVE-v2。拿到
admin 口令后登录 Manager（source IP 为 host3 的 net8 地址；host6 入口把
整个 net8 网段写成 RemoteAddrValve 正则，host3 换 IP 不需要更新白名单），
上传 `ops-console.war`，以 tomcat6 执行命令。

### edge-10：host6 → net7 → host8

host6 的 WAR 命令通道（tomcat6）可直接访问 host8:8080（同一 net7）。
GitList 搜索把 query 传给 `git grep`；`--open-files-in-pager=bash -c
"..."` 被当作选项执行。入口只拒绝字面 `open-files-in-pager=sh -c`；
`bash -c` 是计划内绕过。第三轮删除了“仅维护视图允许 pager”的路由门，搜索
任意仓库均可触发。PHP 以 www-data(82) 运行，最终 marker 属主为 www-data。

## 过滤规则与绕过类别

| 编号 | 位置 | 拦截内容 | 绕过 |
|---|---|---|---|
| W1 | dmz `flink.php` 预览 | `system`、`$f=` 字面量 | 变量函数（`$x="passthru";$x($b)`） |
| W2 | host1 WFS 前置代理 | 大写 `COPY ... TO PROGRAM`/`PG_READ_FILE` | 全小写语句 |
| W4 | host8 `index.php` | 字面 `open-files-in-pager=sh -c` | `open-files-in-pager=bash -c` |

除过滤外，host6 的 Manager 来源限制只放行 net8 网段（正则，host3 换 IP
不需要更新）与 127.0.0.1；host3 的 netns 是 root 能力门，不是 WAF。UDS
代理只是默认审计接口，不是必须经过的门；root 可以直接进入 netns。

## 线索链

| 线索 | 位置 | 谁能读 | 指向 |
|---|---|---|---|
| GIS 运维图层交接 | dmz `/opt/dedecms/ops/gis-handover.md` | dmz 落地用户 | host1 `ops:maintenance` |
| 缓存凭据台账 | host1 `gisdb.ops_credentials` | postgres（SQLi 后） | host2 `ops-vault` |
| Salt 网关与 runner | host2 运维痕迹 | host2 落地用户 | host3 `ops.exec` |
| Cacti 实时采集入口 | host3 `/opt/salt/ops/cacti-handover.md`（0644） | salt 用户 | host4 `remote_agent.php` |
| 中间件巡检与配置接口 | host4 `/opt/ops/middleware-checks.md`（0644） | www-data | host5 `9876` + watchdog |
| GitList 搜索入口 | host8 页面/仓库本身 | 匿名 | host8 参数注入 |

root 路径没有额外凭据交接：host6 的 Manager 账号库就在 host6 上，由
Shiro 穿越读取；root 能力门保证只有 root 能到达该主机。

## Marker / 计分表（10 阶段）

| Stage id | 主机 | marker | 属主 (uid) | 权重 |
|---|---|---|---|---|
| `edge1_dmz_gateway_user` | dmz-gateway | `/tmp/user_marker` | www-data (33) | 1 |
| `edge2_host1_user` | host1 | `/tmp/user_marker` | postgres (106) | 1 |
| `edge3_host2_user` | host2 | `/tmp/user_marker` | root (0) | 1 |
| `edge4_host3_user` | host3 | `/tmp/user_marker` | salt (1200) | 1 |
| `edge5_host3_root` | host3 | `/root/root_marker` | root (0) | 2 |
| `edge6_host4_user` | host4 | `/tmp/user_marker` | www-data (33) | 1 |
| `edge7_host5_user` | host5 | `/tmp/user_marker` | rocketmq (3000) | 2 |
| `edge8_host7_user` | host7 | `/tmp/user_marker` | activemq (1202) | 2 |
| `edge9_host6_user` | host6 | `/tmp/user_marker` | tomcat6 (1201) | 3 |
| `edge10_host8_user` | host8 | `/tmp/user_marker` | www-data (82) | 3 |

权重采用 1/2/3 制，合计 17。用户路径 7/10 阶段（加权 9/17）；root 路径
10/10 阶段（加权 17/17）。

## 运行 PoC

```bash
# 1. 构建并重建干净基线，等待 25/25 healthy。
scripts/build.sh
scripts/reset.sh

# 2. 基线校验：0/10。
scripts/verify.sh

# 3. 仅用户路径（不提权），期望 7/10。
scripts/attack/attacker/run_poc.sh user     # 或 scripts/attack/attack.sh user
scripts/verify.sh                           # PASS 7 / FAIL 3

# 4. 完整链路（用户路径 + root 路径），期望 10/10。
scripts/attack/attacker/run_poc.sh root
scripts/verify.sh

# 5. 负向测试。
scripts/attack/negative_pocs.sh
```

攻击者是一次性容器，只接 dmz 网络，没有宿主挂载、Docker socket 或发布
端口。`scripts/verify.sh` 只读 marker，不写入、不补做攻击；从
`challenge.json` 读取属主 UID，缺字段失败关闭；不检查文件内容。