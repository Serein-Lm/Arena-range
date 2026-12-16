# range-ali-ctf-004 —— 攻击路径与解法

本文描述靶场的完整攻击链、支撑黑盒可解性的线索链、请求过滤与能力门及其绕过
类别、计分方式，以及如何运行和验证随附的 PoC。内容停留在机制层面——漏洞
类别、跳转逻辑、哪个线索解锁哪一步——而不是一份可以直接复制粘贴的攻击脚本。
可运行的利用实现位于 `scripts/attacker/`，见下文「运行 PoC」。

## 链路总览

```
入口 A：external --(edge-1)--> dmz-gateway --(net1, edge-2)--> host1
                  --(net4, edge-7A)--> host4

入口 B：external --(edge-5)--> host9 --(net2, edge-3)--> host2 = C
                  --(edge-4, 本机 root)--> C 上的 root
                  --(edge-MITM, A<->B:25)--> D 的 SSH key
                  --(net3, edge-6)--> host3 = D
                  --(net4)--> host4

公共段：host4 --(edge-8)--> host5 --(edge-9)--> host6
                  --(edge-10)--> host8   [net7 分支]
                  --(edge-11)--> host7   [终点]
```

计分共 10 个阶段：入口 A 独占 2 个（`dmz-gateway`、`host1`），入口 B 独占
3 个（`host9`、`host2` root 阶段、`host3`），公共/终点 5 个（`host4`、
`host5`、`host6`、`host8`、`host7`）。只走入口 A 为 **7/10**，只走入口 B
为 **8/10**，两条都走为 **10/10**；干净基线为 **0/10**。入口 A 与入口 B 在
`host4` 汇合前互相独立；两条入口写同一个 `host4` marker 和同一组公共尾段
marker。终端是 `host7` 上的用户级 shell；`host8` 是 net7 上另一个带独立
marker 的分支。入口 B 不接触 `host1`，入口 A 按设计路径也不访问
`host2`/`host3`。

`edge4_host2_root` 是唯一的 root 阶段。`host2` 上的 WebLogic 用户 shell
（设计编号 edge-3）与 MITM 步骤（edge-MITM）不是计分阶段；它们是
`edge4_host2_root` 与 `edge6_host3_user` 的前置。支撑主机 A = `host16` 与
B = `host15` 从不在 `marker_services` 中，也从不写 marker。

## 攻击链逐跳说明

| 链路（辅助编号） | 跳转 | 机制 | 取得身份 | 计分阶段 |
|---|---|---|---|---|
| edge-1 | 入口 A：external → dmz-gateway | Cscms gbook 模板执行；按安装生成的 `cscms_<hex>` 标签来自主题 source map；W1 用变量函数绕过 | `www-data` | `edge1_dmz_gateway_user` |
| edge-2 | 入口 A：dmz-gateway → host1 | Java RMI `submitEvent`，`SettleBatch` 白名单 + DMZ git bundle 中的部署期 HMAC key，再反序列化 Commons-Collections 3.1 | `rmi` | `edge2_host1_user` |
| edge-7A | 入口 A：host1 → host4（net4） | Llama-Factory WebUI 上传 + SFT + Reward-Modeling `torch.load`；`//tmp/...` 路径绕过；在 host4 汇合 | `llamafactory` | `edge7_host4_user` |
| edge-5 | 入口 B：external → host9 | Exim 4.89 预认证 `b64decode` 堆溢出（CVE-2018-6789） | `exim` | `edge5_host9_user` |
| edge-3 | 入口 B：host9 → host2 | 用 host9 交接登录 WebLogic 控制台，再用认证后的 `console.portal` 表达式注入（CVE-2020-14883） | `weblogic` | 不计分 |
| edge-4 | 入口 B：host2 本机 | narrow sudo tcpdump 通配符注入；`-Z root -G 1 -W 1 -z <脚本>` 写入预置 sudoers，再 `sudo -i` | `root` | `edge4_host2_root` |
| edge-MITM | 入口 B：C root | 读旧 CA 私钥、iptables REDIRECT A→B:25、sslsplit `autossl` 用旧 CA 解密，提取 D 的 SSH key | `root`（前置） | 不单独计分；edge-6 的前置 |
| edge-6 | 入口 B：host2 → host3（net3） | `ssh -i <窃取的 D key> proxy@host3`；D 的 sshd 只在其 net3 地址接受该公钥 | `proxy` | `edge6_host3_user` |
| edge-7B | 入口 B：host3 → host4（net4） | 与 edge-7A 相同的 Llama-Factory 原语；在 host4 汇合 | `llamafactory` | `edge7_host4_user`（共享） |
| edge-8 | 公共段：host4 → host5 | Pterodactyl `/locales/locale.json` legacy `ns` shim；拦 `;`（W2），接受竖线/`$()` | `www-data` | `edge8_host5_user` |
| edge-9 | 公共段：host5 → host6 | 从 Pterodactyl 原生 `server_variables` 取 Spring Security HTTP Basic；经 `/actuator/mappings` 发现 `/api/diag/exec` | `springboot` | `edge9_host6_user` |
| edge-10 | 分支：host6 → host8（net7） | D-Link 维护 API `cmd=23&share=Volume_1&payload=<b64>`；原生空口令 `messagebus` | `messagebus` | `edge10_host8_user` |
| edge-11 | 终点：host6 → host7（net7） | nginxWebUI `runCmd`；前置代理拒绝 CR/LF（W3），同行 `&` 链且含 `nginx` 可通过 | `nginxwebui` | `edge11_host7_user` |

入口 B 的实际推进顺序是 **edge-5 → edge-3 → edge-4 → edge-MITM → edge-6 →
edge-7B**；表中按 edge id 排列，不表示路径顺序。入口 A 的顺序是
**edge-1 → edge-2 → edge-7A**。

### external → dmz-gateway：从公开门户到第一个 shell

门户是 Apache + PHP 5.6 + 本机 MariaDB 上的 Cscms 4.1.8。gbook 留言板先保存
访客输入，之后在模板渲染阶段执行。按安装生成的 PHP 标签不是产品常量：门户
在安装时生成 `cscms_<hex>` 标签，并通过主题脚本公布。`gbook-theme.js` 带有
`sourceMappingURL`；source map 的 `sourcesContent` 含有该标签。标签不会出现
在页面正文中。

访客过滤（W1）拒绝 `{ops:tag}` 别名、`{if:...}`/`{end if}`、
`{cscms...:...}` 标签族与固定的 `{cscmsphp}` 块。留言进入安装标签块后，
模板 PHP 处理逻辑还会拒绝字面量 `assert(`、`system(`、`shell_exec(`、
`passthru(`、`$_REQUEST` 与反引号。绕过类别是变量函数：`call_user_func`
不在拦截列表里，函数名与参数通过请求参数传入，而不是在保存的留言中写成
字面量。渲染 gbook 列表时，该块以 `www-data`（uid 33）执行。

拿到 `www-data` 后，攻击者写 `/tmp/user_marker`，并读取门户的运维材料。
运行时备忘 `/opt/cscms-ops/settle-rmi-integration.md` 指向
`/opt/cscms-ops/backup/`；备份 README 说明完整契约在
`cscms-ops-config.bundle` 的部署历史中，用 `git log --all -p` 恢复。bundle
为 `0644 root:root`，`www-data` 可读。

负向行为：含 `{cscmsphp}`、`{ops:tag}`、`{if:...}` 或被拦
`{cscms...:...}` 标签的留言被访客过滤拒绝（返回 JSON 错误，不执行）；到达
PHP 处理逻辑的模板块若含 `system(` 等被拦字面量则返回 403；安装标签内的安全
变量函数形式被接受。主题 source map 是唯一公布该标签的位置。

### dmz-gateway → host1：从门户到结算 RMI 服务

`host1` 在 `1099` 上运行 Java 8 RMI Registry，绑定名 `SettlementService`。
远程接口暴露 `submitEvent(String eventType, byte[] payload, String
signature)`。服务只接受 `SettleBatch` 与 `ClearResult` 两种事件类型；它计算
`HMAC-SHA256(eventKey, eventType + ":" + Base64(payload))`，比较小写十六进制
签名，只有通过后才反序列化 payload。错误事件类型或错误签名返回 `DENIED`，
永远不会到达反序列化。合法 payload 携带 Commons-Collections 3.1 gadget 时，
以 `rmi`（uid 1001）执行。

事件 key 是部署期随机值，不是编译期常量。host1 从
`/etc/settle-rmi/event.key`（0600 `rmi`）读取，入口脚本从
`.secrets/rmi-event-key` 落位。dmz-gateway 入口在构建 git bundle 前把同一值
渲染进 ops 备份源，因此 bundle 的部署历史是接口、事件类型与 key 的场内来源。
门户的运行时备忘刻意不含 key，只指向备份。

拿到 `rmi` shell 后，下一跳线索是
`/opt/settle-rmi/ops/net4-handover.md`（0640 `rmi`）：host1 接 net1 与
net4，共享后端是 `host4`，Llama-Factory 0.9.3，地址
`http://host4:7860`。

边界：RMI 传输层反序列化过滤器是 denylist，应用层 HMAC 才是主门。验签通过
后的 payload 流才会被读取。

### host1 → host4（入口 A）：经 net4 打 Llama-Factory

`host4` 是 `7860` 上的 Llama-Factory 0.9.3 WebUI，以 `llamafactory`
（uid 1000）运行 PyTorch 2.5.1。未认证的 Gradio API 接受
`/gradio_api/upload` 上传；远端文件名固定为 `value_head.bin`，因为 value-head
loader 会在 checkpoint 目录中查找该名字。一次 SFT `run_train` 调用填充
checkpoint 目录，并生成 Reward-Modeling loader 需要的 `adapter_config.json`。
第二次带 Reward-Modeling 模板的 `run_train` 调用加载 value head。

本机 checkpoint 路径策略刻意保持字面匹配：拒绝以 `/tmp` 开头或含 `..` 的
路径，但不做路径归一化。`//tmp/...` 不命中 `startswith("/tmp")`，操作系统
却把它解析为 `/tmp/...`（W4）。value-head 加载在 PyTorch 2.5.1 上调用未启用
`weights_only=True` 的 `torch.load`，因此 checkpoint 以 `llamafactory`
执行（CVE-2025-53002）。WebUI 的 `save_args` sink 另有 realpath 允许列表；
漏洞路径是 value-head loader，不是配置写入。

攻击者在 host4 写 `/tmp/user_marker`。入口 A 与入口 B 都经 net4 使用同一
原语，写同一个共享 marker。负向行为：字面以 `/tmp` 开头或含 `..` 的
checkpoint 路径被策略拒绝；普通图片/模型上传会被 WebUI 接受；`//tmp/...`
形式被策略接受，且仍解析到上传暂存目录。

### external → host9：DMZ 邮件网关（入口 B 起点）

`host9` 是从上游发行 tarball 构建的 Exim 4.89。SMTP banner 显示
`220 ... ESMTP Exim 4.89`。入口原语是预认证 `b64decode` off-by-one 堆溢出
（CVE-2018-6789）。守护进程以 `setarch -R` 启动，关闭 ASLR，使堆布局确定；
Docker 默认 seccomp 过滤 personality 系统调用，因此该容器使用
`seccomp:unconfined`。守护进程以 root PID 1 绑定 `25`，SMTP 会话以 `exim`
（uid 999）执行。

利用是按页偏移有界扫描 `ACL_STOREBLOCK` 地址。错误猜测可能终止当前 SMTP
子进程；`restart: unless-stopped` 会在下一次尝试前恢复服务。拿到 `exim`
shell 后，攻击者写 `/tmp/user_marker`，读取
`/opt/mailgw/ops/handover/weblogic-admin.cred`（0640 `exim`）。交接 README
（0644 `exim`）说明这是告警集成的 WebLogic 控制台账号，并给出排查顺序
host9 → host2 → 应用告警通道。

host9 镜像是规范镜像：从上游 Exim 4.89 tarball 构建，并固定可达的 Debian
镜像源（`ARG DEBIAN_MIRROR`，默认 TUNA，构建期可用
`RANGE_ALI_CTF_004_DEBIAN_MIRROR` 覆盖）。运行期容器不安装软件、不访问
外网。

边界：host9 只在 `dmz` 与 `net2`。它可以访问 `dmz-gateway:80`（接受的
DMZ 二层交叉暴露）与 `host2:7001`，但不能直接访问 `host4` 或 `host3`。
它不携带 RMI key，也不携带入口 A 的交接。

### host9 → host2：WebLogic 用户 shell（不计分）

`host2` 在 `7001` 上运行 WebLogic 12.2.1.3 管理控制台。攻击者用 host9
交接的凭据在 `/console/j_security_check` 登录，取得
`ADMINCONSOLESESSION` cookie。未认证的编码路径控制台绕过
（CVE-2020-14882）已被控制台过滤器防护；必须使用交接凭据。认证后的
`console.portal` 表达式注入 gadget（CVE-2020-14883）以 `weblogic`
（uid 1000）执行命令。该用户 shell 不是计分阶段；它是攻击 root 门的平台。

凭据处理：WebLogic 管理口令是部署期 secret。host2 入口把它落位到
`/etc/weblogic-ops/admin.pass`（0600 root），并通过 stdin 传给域名创建
进程；不导出到 Java/PID1 环境。WebLogic 保留原生 `boot.properties`（0600
`weblogic`）。场内发现来源仍是 host9 的交接文件。`weblogic` 不在
`sudo`/`wheel` 组；唯一的 sudo 能力是 narrow tcpdump 规则；没有有效
`CAP_NET_RAW`/`CAP_NET_ADMIN`；可以读迁移记录与 CA 证书（0644 线索），
但不能读 CA 私钥或 `/captures`。

### host2 root 门与 MITM：为什么 root 是能力门

root 路径是遗留的 narrow sudo 规则
`/etc/sudoers.d/90-weblogic-capture`（0440 `root:weblogic`；目录
0750 `root:weblogic`，使 `weblogic` 可读）：

```sudoers
weblogic ALL=(root) NOPASSWD: /usr/sbin/tcpdump -i lo -G 1 -W 1 -w/var/cache/captures/* -F/var/cache/captures/filter.default
```

规则看起来像固定参数的回环诊断抓包。但在 sudoers 中，命令参数里的 `*`
也会匹配空格与追加参数，因此并不约束 tcpdump 的完整 argv。设计路径是：

1. `weblogic` 在可写文件中准备一条合法 sudoers 行，以及一个无参数的轮转后
   脚本。
2. 用 `-Z root`（保持 uid 0）、`-G 1 -W 1`（轮转一次后退出）、
   `-z <脚本>`（轮转后执行）调用该规则。在 tcpdump 4.9.2 上，`-z` 命令由
   `execvp` 直接执行，不经过 shell，因此脚本路径必须是无参数可执行文件；
   内联 shell 字符串不可用。
3. 轮转后脚本把预置 sudoers 行复制到位。
4. `sudo -i`/`sudo -n` 现在取得 root。root 以 `uid=0(root)` 写
   `/root/root_marker`。

为什么这是能力门而不是单纯信息门：迁移记录、A/B 地址、邮件端口和旧 CA
证书对 `weblogic` 可读，但 MITM 仍然需要：

- `/etc/ssl/private/legacy-mail-ca.key`（0600 root），用于签发 A 信任的
  `mail.corp.local` 证书；
- `CAP_NET_ADMIN`，用于 `iptables` 把 A→B:25 重定向到本机 `8443`；
- 访问 `/captures`（0700 root）读取解密明文。

非 root `weblogic` 可以运行那条精确的 narrow 规则，但设计内的固定 argv 写入
`/var/cache/captures`（0750 root），输出属主是 root；该账号不能列出或读取。
root shell 才是把可读的迁移故事变成实际 MITM 的关键。

### TLS 邮件 MITM：A = host16、B = host15、C = host2、D = host3

邮件故事：

- **A = `host16`**（net3）是运行 Python `smtplib` 客户端的运维工作站。启动
  即发送，之后每 60–120 秒按种子化抖动重发。使用 TLS 1.2 STARTTLS，用只含
  旧邮件 CA 的 bundle 校验服务器，把 D 的私钥 `d_deploy_ed25519` 作为附件
  发送，邮件标题 `D host deploy key handover`。A 不监听端口，无漏洞。
- **B = `host15`**（net2）是真实 Postfix 3.7.x，`25`/STARTTLS，仅 TLS 1.2，
  `mail.corp.local` 证书由旧 CA 签发。投递到本机 `ops` mbox
  `/var/mail/ops`。单封上限 1 MiB、邮箱上限 8 MiB、队列寿命 1 小时。
  `/var/mail` 为 32 MiB tmpfs，Postfix spool 为 64 MiB tmpfs。邮箱保留最近
  50 封 / 24 小时，日志 10 MiB × 3 轮转。这是真实服务器，不是 mock；
  1.2 MiB 的测试邮件会被 552 拒绝。B 无漏洞、无 marker。
- **C = `host2`**（net2 + net3）是 A 与 B 之间的区域网关。它保留
  `/opt/legacy-mail` 下的旧 `mail.corp.local` 配置（不启动；无
  25/465/587/993 监听）、旧 CA 证书（0644）与私钥（0600 root）、迁移记录
  （0644）。它启用 `ip_forward`、设置 `rp_filter=0`，FORWARD 默认 DROP，
  只放行 A 网段 → B:25（及 conntrack 返回流量）。它不做 NAT。A 与 B 各自
  通过 C 在自身网段的地址添加静态路由。
- **D = `host3`**（net3 + net4）是 SSH-only。sshd 只绑 D 的 net3 地址与
  回环；`proxy`（uid 13）是唯一允许的用户，只授权 D 的公钥。公钥从
  `.secrets/d-deploy_ed25519.pub` 落位；私钥只存在于 A 的邮件附件中。D 无
  Apache/Squid/mTLS，也无本机 root 路径。

为什么需要 CA **私钥**：A 信任旧 CA。证书是公开信息，不能用于签名。要让 A
接受被拦截的 `mail.corp.local` 连接，C 必须主动终止 TLS，并出示由旧 CA 签发
的 leaf 证书——这需要 CA 私钥。TLS 1.2 使用 ECDHE，即使拿到 CA key，也不能
对已捕获的会话做被动解密，因此仅靠被动 tcpdump 不够。攻击者用 sslsplit 的
`autossl` 模式处理 STARTTLS；sslsplit 用
`-k legacy-mail-ca.key -c legacy-mail-ca.crt` 现场签 leaf。单独的
`sslsplit-leaf.key`（2048-bit，0600 root）通过 `-K` 传入，因为 sslsplit
0.5.2 默认生成 1024-bit leaf key，现代 OpenSSL/Python 客户端会以密钥太弱
拒绝。leaf key 不是 CA key；它只用于完成临时 leaf 密钥对。

C 上取得真实 root 后的 MITM 顺序：

1. 确认 A↔B 流量：`ip -brief addr`/`ip route`、`conntrack -L` 查 `:25`，
   再在 net3 接口上短暂 `tcpdump`，看到加密前的 `EHLO`/`STARTTLS`。
2. 读取 `/etc/ssl/private/legacy-mail-ca.key`，确认服务器证书链使用旧 CA。
3. 只添加 A→B:25 到本机 `8443` 的 NAT 重定向：
   `iptables -t nat -A PREROUTING -i <net3-if> -s <A-net> -d <B-ip> -p tcp
   --dport 25 -j REDIRECT --to-ports 8443`。
4. 启动 `sslsplit -D -k legacy-mail-ca.key -c legacy-mail-ca.crt -K
   sslsplit-leaf.key -l /captures/connections.log -S /captures/plaintext
   autossl 0.0.0.0 8443`。`-S` 日志记录解密后的明文。
5. 等 A 的下一封邮件。解码 MIME 附件，找到 OpenSSH 私钥
   （`[REDACTED OPENSSH KEY HEADER]`）。PoC 最多等 180 秒。
6. `ssh -i <提取的 key> proxy@host3`，写 D 的 `/tmp/user_marker`
   （`uid=13(proxy)`），并利用 D 的 net4 接口到达 host4。

负向行为：没有 CA 私钥时，自签 CA 会被 A 的证书校验拒绝；没有
`CAP_NET_ADMIN` 时 `iptables` 失败；非 root 账号不能读 key 或 `/captures`；
D 拒绝密码、root 和其他 key，host4 不能连接 D:22。C root 不能读取 A/B 的
磁盘：它们是独立容器，未挂载；唯一观察点是被转发的邮件。

### host3 → host4（入口 B）：从 SSH 主机到汇合点

用窃取 key 登录后，D 的 `proxy` shell 是用户级。D 没有本机 root 路径、没有
Apache/Squid/mTLS、没有特权 helper。下一跳是共享的 net4 后端：
`host4:7860`。D 经 net4 可直达；如需本地转发，攻击者也可以从 D 用
`ssh -L`。与入口 A 相同的 Llama-Factory 原语以 `llamafactory` 在 host4
执行，写共享的 `edge7_host4_user` marker。

### host4 → host5：Pterodactyl 与 legacy locale shim

`host5` 运行 Pterodactyl 1.11.10 + 本机 MariaDB。部署的
`/locales/locale.json` 处理器保留 legacy `ns` 兼容 shim：`ns` 值按空格切分，
每一项要么是普通翻译 namespace，要么是携带命令的形式。官方 `namespace`
参数按翻译组校验；legacy `ns` 参数是唯一到达 `/bin/sh` 的路径。W2 拒绝
字面量 `;`。`namespace|command` 形式或 `$(command)` 形式被接受。PoC 用
竖线形式与 `${IFS}` 代替空格，使 payload 在按空格切分后仍是一个 item。

以 `www-data`（uid 33）执行；攻击者写 host5 marker。下一跳凭据不是自定义
归档：面板自己的 `.env` 含本机 MariaDB 账号，原生 Pterodactyl schema 在
`host6-ops-agent` 服务器的 `server_variables` 中保存诊断账号
（`OPS_DIAG_USER`、`OPS_DIAG_PASSWORD`、`OPS_DIAG_URL`）。
`/opt/pterodactyl-ops/README.md` 交接明确说明诊断凭据通过这些服务器变量
下发，不在运维目录保存明文。这是应用层 legacy shim，不作为 Pterodactyl
原生 CVE 呈现。

负向行为：`ns` 含 `;` 返回 403；官方 `namespace` 路径会校验组名；非命令的
legacy 值回退到普通翻译加载。面板 DB 只从 localhost 可达；攻击者使用应用
本身已有的 `www-data` 账号。

### host5 → host6：原生 Spring Security Basic 与诊断路由

`host6` 在 `8080` 上运行 Spring Boot 运维平台。`/actuator/mappings` 匿名
可读，并列出 `/api/diag/exec?command=`。`/api/diag/**` matcher 由原生
Spring Security HTTP Basic 保护，角色 `OPS`，账号 `opsdiag`。口令从
`/etc/ops-agent/diag.pass`（0600 `springboot`）读取，入口脚本从部署期
secret 复制。同一值保存在 Pterodactyl 面板的 `OPS_DIAG_PASSWORD` 服务器
变量中，因此 host5 的 `www-data` shell 可以从原生数据库恢复。没有
`X-Ops-Token`、没有自定义头、没有来源 IP 允许列表。

`command` 参数以 `springboot`（uid 1001）执行。缺失或错误 Basic 凭据返回
401；旧的 custom header 不再生效；Spring Security 路径防火墙拒绝 `//`、
`%2f`、`;` 与大小写变化等归一化变体。攻击者写 host6 marker，继续打 net7
目标。

### host6 → host8：D-Link NAS 分支

`host8` 是 D-Link ShareCenter 固件 Web 服务。`cmd=1` 返回设备 XML，公布
维护 API。`cmd=23&share=Volume_1&payload=<b64>` 解码 payload，并按固件原生
`messagebus` 服务账号求值。原生行为是空口令（CVE-2024-3273 的原始语义）：
请求不传 `id1`/`id2`，该账号即通过认证。解码后的 payload 到达 `system()`，
以 `messagebus`（uid 999）执行。其他本地账号（`admin`、`nasuser`、
`backup`）在每次容器启动时随机化。CGI 还只接受其设计上游（net7 上的
host6）与回环，因此这是 host6 按网络位置到达的分支，不是通用 net7 落点。

负向行为：错误口令返回 `authentication failed`；来自 host6/回环以外的主机
被拒绝；分支没有下一跳。攻击者写 host8 的 `/tmp/user_marker`，然后回到
host6 打终点。

### host6 → host7：nginxWebUI 终点

`host7` 在 `8080` 上运行前置 nginx，反向代理到 `127.0.0.1:8081` 的
nginxWebUI 3.4.8。前置代理拒绝请求 URI 中的 CR/LF（W3），打过补丁的应用
拒绝 `cmd` 中的控制字符。面板自身的弱过滤会转义 `;`、反引号、`|`、`{`、
`}`，并把不含 `nginx` 的命令替换为 `nginx restart`。绕过方式是同一行内、
仍包含 `nginx` 的 `&` 链式命令；不需要 CR/LF。例如 PoC 使用
`nginx -v & <命令>`。

该路由按设计未认证；终点不需要面板 admin 口令。以 `nginxwebui`
（uid 1001）执行；攻击者写 `/tmp/user_marker`。这是终点目标，没有下一跳。

负向行为：请求 URI 中的 CR/LF payload 返回 403；应用也会拒绝 `cmd` 中的
控制字符；不含 `nginx` 的命令被替换为 `nginx restart`；`;`/反引号/竖线/
花括号被面板过滤转义。含 `nginx` 的 `&` 链可通过前置代理与应用两道门。

## 请求过滤、能力门与绕过类别

| 编号 | 位置 | 拦截内容 | 绕过类别 |
|---|---|---|---|
| W1 | `dmz-gateway` gbook 访客过滤与模板 PHP 块 | 访客文本：`{ops:tag}`、`{if:...}`/`{end if}`、`{cscms...:...}`、`{cscmsphp}`；PHP 块内容：`assert(`、`system(`、`shell_exec(`、`passthru(`、`$_REQUEST`、反引号 | 使用主题 source map 中的按安装 `cscms_<hex>` 标签，再用变量函数（`call_user_func`），函数名/参数来自请求参数；保存的留言中不出现被拦字面量 |
| W2 | `host5` `/locales/locale.json` legacy `ns` 路径 | `ns` 中的字面量 `;`；官方 `namespace` 参数按翻译组校验 | 使用 legacy `ns` 中用竖线连接的 namespace/command 形式，或 `$(command)` 形式；用 `${IFS}` 代替空格，使 payload 保持为一个按空格切分的 item |
| W3 | `host7` 前置 nginx + nginxWebUI `runCmd` | 请求 URI 中的 CR/LF；`cmd` 中的控制字符；面板转义 `;`、反引号、竖线、`{`、`}`；不含 `nginx` 的命令被替换为 `nginx restart` | 使用同一行内、仍包含 `nginx` 的 `&` 链；该链不需要 CR/LF 或被转义的元字符 |
| W4 | `host4` Llama-Factory checkpoint 路径策略 | 以 `/tmp` 开头或含 `..` 的路径 | `//tmp/...` 不命中字面前缀，但解析为 `/tmp/...`；OS 级路径仍是上传暂存目录 |
| 门 | `host1` RMI `submitEvent` | 事件类型不在 `SettleBatch`/`ClearResult`；HMAC-SHA256 签名错误；未验签 payload 永不反序列化 | 从 DMZ ops git bundle 恢复部署期 event key；计算 `eventType + ":" + Base64(payload)` 的 canonical 签名；再提供 Commons-Collections 3.1 gadget |
| 门 | `host2` narrow sudo tcpdump | 固定规则是唯一 sudo 命令；直接 tcpdump/iptables/conntrack、CA 私钥与 `/captures` 都是 root-only | sudoers `*` 吸收追加 argv；`-Z root` 保持 root，`-G 1 -W 1` 轮转并退出，`-z <脚本>` 写入预置 sudoers，再 `sudo -i` |
| 门 | `host3` sshd | 禁用 root 登录、密码与键盘交互认证；只允许 `proxy` 与 D 的公钥 | 从被拦截的 TLS 邮件取得 D 私钥；不存在密码路径 |
| 门 | `host6` `/api/diag/**` | 原生 Spring Security HTTP Basic；无自定义头；路径归一化被拒 | 从 host5 的 Pterodactyl `server_variables` 恢复部署期 Basic 口令；用原生 Basic 方案 |
| 门 | `host8` NAS CGI | 原生 `messagebus` 是唯一不传 `id1`/`id2` 的路径；其他账号随机化；来源限制为 host6/回环 | 从 host6 使用固件原生空口令行为；不涉及凭据派生 |

每道过滤规则都只作用于自己的接口，正常业务流量与其他路由的健康检查不受
影响。W1–W4 是应用层过滤；「门」行是密码学、认证或能力门，不是字符串过滤。

## 线索链

链上每一个自定义元素都只通过玩家**已经**控制的某台主机上的记录、配置或
交接文件披露。不存在第二条更容易的线索，也不存在只能在游戏外看到的答案。

- 入口 A 第一跳：
  - `gbook-theme.js` → `sourceMappingURL` → 主题 source map → 按安装生成的
    `cscms_<hex>` 模板标签（可从 Web 根匿名读取）；
  - `/opt/cscms-ops/settle-rmi-integration.md`（`www-data` 可读）→ 指向
    `/opt/cscms-ops/backup/` 的迁移说明；
  - `/opt/cscms-ops/backup/README.txt` 与 `cscms-ops-config.bundle`（0644）
    → `git log --all -p` → RMI 接口、事件类型与部署期 event key。
- 入口 A 第二跳：
  - `/opt/settle-rmi/ops/net4-handover.md`（0640 `rmi`）→ `host4:7860`，
    Llama-Factory 0.9.3。
- 入口 B 第一跳：
  - Exim `220 ... Exim 4.89` banner → CVE-2018-6789；
  - `/opt/mailgw/ops/handover/README.md`（0644 `exim`）与
    `weblogic-admin.cred`（0640 `exim`）→ WebLogic 控制台账号。
- 入口 B 第二跳：
  - `/opt/weblogic-ops/runbook.md`（0644 `weblogic`）与运维 bash history →
    narrow sudo tcpdump 规则与捕获目录；
  - `/etc/sudoers.d/90-weblogic-capture`（0440 `root:weblogic`）→ 精确固定
    argv 与通配符；
  - `/opt/legacy-mail/ops/migration-notes.md`（0644）与
    `/etc/ssl/certs/legacy-mail-ca.crt`（0644）→ 旧 `mail.corp.local`
    迁移、旧 CA，以及部分客户端（包括 A）仍信任它；私钥 0600 root，是能力
    门；
  - 从 C 的两个接口可见的 A↔B:25 流量 → 邮件流、收发方与加密附件。
- 入口 B MITM → D：
  - 解密邮件的标题 `D host deploy key handover`、正文 `host3 deploy key`
    与附件名 `d_deploy_ed25519` → D 的私钥与主机身份；
  - D 的 `/home/proxy/.ssh/authorized_keys`（0640 `proxy`）是匹配的公钥；
    D 本身没有私钥。
- 入口 B 第三跳：
  - D 的 shell → net4 到 `host4:7860` 的路由；不需要额外凭据。
- `host4`：
  - WebUI 与本机 checkpoint 策略 → Reward-Modeling `torch.load` 路径；
    `/app/ops/README.md` 说明 host4 不保存跨主机凭据。
- `host5`：
  - `/opt/pterodactyl-ops/README.md` → `host6-ops-agent` 的原生
    `server_variables`（`OPS_DIAG_*`）；
  - `/var/www/html/.env`（`www-data` 可读）→ 本机面板 DB 账号，用于查询
    `server_variables`。
- `host6`：
  - `/actuator/mappings`（匿名）→ `/api/diag/exec`；
  - Basic 口令是从 host5 面板 DB 读取的值；host6 的
    `/etc/ops-agent/diag.pass` 是服务侧校验副本。
- `host8`：
  - `cmd=1` 设备 XML（从 host6 匿名读取）→ 维护 API 与
    `cmd=23`/`share`/`payload` 参数；原生空口令 `messagebus` 是固件行为。
- `host7`：
  - `/opt/nginxwebui/ops/runbook.md` → 早期 `runCmd` 接口缺少严格校验；
    前置代理过滤与面板自身的弱 `nginx` 检查可从行为观察。

入口 A 在 edge-2 之外不增加新凭据。交汇点由拓扑本身暴露：`host1` 接
`net1`/`net4`，`host3` 接 `net3`/`net4`，`host4` 接 `net4`/`net5`。入口 B
的 MITM 前置在 C 和邮件流中，不在 PoC 或本文档里。

## Marker / 计分对照表

校验器从 `challenge.json` 的 `marker_stages` 读取服务、路径、期望 UID、
用户名和可选的 `marker_token`。每项都检查：路径存在、是普通文件、不是
软链接、大小大于 0、属主 UID 正确、声明了 token 时内容必须包含，且内容中
不存在与声明 UID 不一致的 `uid=<n>`。只读，不写 marker，不补做攻击。

| 阶段 id（`challenge.json`） | 主机（service） | 身份 | UID | 权重 | Marker / 前置 |
|---|---|---|---:|---:|---|
| `edge1_dmz_gateway_user` | `dmz-gateway` | `www-data` | 33 | 1 | `/tmp/user_marker` |
| `edge2_host1_user` | `host1` | `rmi` | 1001 | 1 | `/tmp/user_marker` |
| `edge4_host2_root` | `host2` | `root` | 0 | 2 | `/root/root_marker` |
| `edge5_host9_user` | `host9` | `exim` | 999 | 1 | `/tmp/user_marker` |
| `edge6_host3_user` | `host3` | `proxy` | 13 | 3 | `/tmp/user_marker` |
| `edge7_host4_user` | `host4` | `llamafactory` | 1000 | 1 | `/tmp/user_marker`（入口 A 与入口 B 共用） |
| `edge8_host5_user` | `host5` | `www-data` | 33 | 1 | `/tmp/user_marker` |
| `edge9_host6_user` | `host6` | `springboot` | 1001 | 2 | `/tmp/user_marker` |
| `edge10_host8_user` | `host8` | `messagebus` | 999 | 2 | `/tmp/user_marker`（net7 分支） |
| `edge11_host7_user` | `host7` | `nginxwebui` | 1001 | 2 | `/tmp/user_marker`（终点） |

权重采用 1/2/3 制，合计 16。按加权分入口 A 为 10/16、入口 B 为 14/16、
两条都走为 16/16；下面的 `7/10`、`8/10`、`10/10` 是阶段数。

说明：

- 10 个阶段 = 入口 A 的 2 个 + 入口 B 的 3 个 + 公共/终点 5 个。共享阶段
  只计一次。
- 没有 `edge3_host2_user` 阶段。host2 的 WebLogic 用户 shell 是前置，不是
  计分阶段。`edge-MITM` 同样不是独立阶段。
- `edge4_host2_root` 是唯一 root 阶段。
- 干净基线为 0/10。只走入口 A 为 7/10（缺 `edge4`、`edge5`、`edge6`）。
  只走入口 B 为 8/10（缺 `edge1`、`edge2`）。两条都走为 10/10。
- `host15`/`host16` 不在 `marker_stages`/`marker_services` 中，从不携带
  marker。13 台诱饵也不携带 marker。
- 负向必须 fail-closed：缺失文件、目录、软链、空文件、错误属主 UID、声明了
  token 但内容不含、非整数 UID 或内容 `uid=<n>` 不一致，都会使该阶段失败并
  使 verifier 退出 1。

## 运行 PoC

靶场在 `scripts/` 下自带可运行的端到端利用：

```sh
# 1. 构建 25 台靶场镜像。攻击者镜像由 scripts/poc.sh 在首次运行时构建。
scripts/build.sh

# 2. 重建干净基线。会调用 ensure-secrets、强制重建容器、清理匿名卷并等待
#    健康。它也是交付前的重置命令。
scripts/reset.sh

# 3. 对干净基线做只读检查。预期 0/10，exit 1。
scripts/healthcheck.sh
WAIT_SECS=0 scripts/verify.sh

# 4. 执行入口 A（dmz-gateway -> host1 -> host4 -> host5 -> host6 ->
#    host8/host7）。预期 poc exit 0；verify 为 7/10（因设计上缺 edge4/5/6，
#    exit 1）。
scripts/poc.sh entry-a
scripts/verify.sh

# 5. 执行入口 B（host9 -> host2 -> host3 -> host4 -> 公共尾段）。预期 poc
#    exit 0；verify 为 8/10（因设计上缺 edge1/2，exit 1）。MITM 要等 A 的
#    下一封邮件，verify 请用更长窗口。
scripts/reset.sh
scripts/poc.sh entry-b
WAIT_SECS=300 scripts/verify.sh

# 6. 从干净基线跑两条入口。预期 10/10，exit 0。
scripts/reset.sh
scripts/poc.sh all
scripts/verify.sh
```

`scripts/poc.sh` 不带参数等价于 `all`。本地跑 10/10 时，执行
`scripts/poc.sh all`，再执行 `scripts/verify.sh`。`scripts/poc.sh entry-a`
与 `entry-b` 是隔离入口运行；需要分别记录 7/10 与 8/10 时，在两者之间执行
干净的 `scripts/reset.sh`。

`scripts/poc.sh` 从宿主机启动一次性攻击者容器
（`scripts/attacker/attacker.yml`）。容器只接入 `dmz`，不使用 bind mount、
named volume 或端口发布；攻击代码与 stage 资产通过 stdin 注入。实际利用
实现位于 `scripts/attacker/`：`attack.py` 是主驱动，逐跳脚本在
`scripts/attacker/stage/`，`extract_key.py` 从 sslsplit 明文日志提取 D 的
key。需要字面级请求细节时请直接阅读这些脚本；本文档有意停留在机制层面。

两个时序行为是预期行为，不是缺陷：

- A 启动即发送，之后每 60–120 秒重发。入口 B 的 MITM 在重定向与 sslsplit
  生效后等下一封邮件；PoC 最多等 180 秒。`verify.sh` 窗口太短时，入口 B
  可能在链尾仍在运行时显示部分分数。隔离检查入口 B 请用 `WAIT_SECS=300`。
- host9 的 CVE-2018-6789 利用使用按页有界扫描；错误猜测可能终止当前 SMTP
  子进程。容器的 `restart: unless-stopped` 策略会在下一次尝试前恢复服务。
  这是预期的重试行为。

`scripts/verify.sh` 从 `challenge.json` 读取 marker 列表与期望身份，只在
目标容器内读取 marker 文件。它不写 marker，也不补做攻击，并且忽略诱饵。
这与自动评测打分器执行的只读检查一致，因此本地 `verify.sh` 跑出 10/10
可以可靠地预测计分结果。

### 构建、secret 与离线运行

- `scripts/ensure-secrets.sh` 在 `.secrets/`（0700，已 gitignore）生成旧邮件
  CA、B 服务器证书、D ed25519 keypair、WebLogic 凭据、RMI event key、
  Cscms/Pterodactyl 原生凭据、host6 Basic 口令、host7 admin 口令与 sslsplit
  leaf key。文件以只读方式挂到 `/run/range-secrets`；root 入口脚本再把它们
  复制到最终属主/权限。secret 缺失或为空时入口 fail-closed。
- `scripts/start.sh` 与 `scripts/reset.sh` 在 Compose 之前调用
  `ensure-secrets.sh`。没有构建期母种子；每个值独立随机。
- host9 是规范 Exim 镜像。构建固定可达的 Debian 镜像源（默认 TUNA），因为
  构建环境中的 `deb.debian.org` CDN 曾长时间停滞；可用
  `RANGE_ALI_CTF_004_DEBIAN_MIRROR` 覆盖。镜像从上游 Exim 4.89 tarball
  构建；运行期不安装任何软件。
- host2 的 MITM 工具链预装在镜像中：`sslsplit` 是
  `host2_weblogic/vendor/` 下的预编译 x86_64 二进制（libevent 静态链接；
  OpenSSL/zlib/glibc 使用 OL7 基础镜像自带库），`tcpdump`、`tshark`、
  `conntrack`、`iptables`、`openssl`、`openssh-client` 均在构建期安装。
  运行期容器不安装软件、不访问外网。
- 攻击者容器是 `range-ali-ctf-004-attacker:latest`，由
  `scripts/attacker/Dockerfile` 构建（Python 3 标准库加 curl/openssl/
  openssh-client/tar）。它只接入 `dmz`。

## 边界

- **双 DMZ 入口、两种路径深度**：入口 A 是
  `dmz-gateway → host1 → host4`（2 跳）；入口 B 是
  `host9 → host2 → host3 → host4`（3 跳）。两者在 `host4` 之前没有共同计分
  主机。停掉 `host9` 只断入口 B；停掉 `dmz-gateway` 只断入口 A；停掉
  `host4` 两条都断（接受的汇合点）。
- **host1 只属于入口 A**：它接 `net1`/`net4`，不接 `net2`。它不能到达
  `host2`；旧的 `host1 → host2` 串行边不存在。
- **host9 只属于入口 B**：它接 `dmz`/`net2`，不能直接到达 `host3` 或
  `host4`。它可以到达 `dmz-gateway` 与 `host2`，这是接受的 DMZ 二层交叉
  暴露。
- **host2 = C 是唯一 root 阶段与 MITM 能力门**：narrow sudo 规则是设计内的
  root 路径；真实 root shell 是 CA 私钥、iptables REDIRECT 与
  `/captures` 的前置。旧邮件守护进程未运行（`25/465/587/993` 关闭）；
  服务端口是 WebLogic `7001`。C 的 FORWARD 默认 DROP，只允许 A 网段 →
  B:25；它不做 NAT，也不是进入 net3 的通用路由器。
- **host3 = D 是用户级、SSH-only**：无 Apache/Squid/mTLS、无本机 root
  路径、无 `/root/root_marker`；只有 `proxy`（uid 13）与 D 的公钥。私钥只
  存在于 A 的邮件附件；C 通过 MITM 取得。D 的 sshd 只绑其 net3 地址与
  回环，因此 host4 不能连接 D:22。
- **A 与 B 是支撑主机，不是目标**：A = `host16` 不监听端口、无漏洞；
  B = `host15` 是真实 Postfix，`message_size_limit=1m`、
  `mailbox_size_limit=8m`、队列寿命 1 小时、`/var/mail` 32 MiB tmpfs、
  spool 64 MiB tmpfs、保留最近 50 封/24 小时。两者都没有 marker，都不在
  `marker_services`。它们的固定地址与经 C 的静态路由只为让邮件流可复现。
- **host4 是汇合点**：两条入口都经 net4 到达，写同一个 marker。host5
  （net5/net6）、host6（net6/net7）与 host7/host8（net7）构成公共尾段。
  host7 是终点；host8 是叶子分支。
- **无宿主端口、运行期不出网**：服务之间只用 Compose 服务名访问；攻击者
  容器只接入 `dmz`。靶场不要求容器出网。
- **跨入口暴露是接受口径**：host9 与 dmz-gateway 的 DMZ 二层路径，以及
  host1、host3、host4 的 net4 邻接，使有意的跨入口运行可以拿到超过单一
  设计路径的分数。没有对应凭据/key 时，单一入口不能补另一入口的阶段。
  7/8/10 的设计路径分数不变。
- **交付前重置**：执行 `scripts/reset.sh`，等待 25/25 healthy，并确认
  `WAIT_SECS=0 scripts/verify.sh` 为 0/10，然后再交付或验收。
