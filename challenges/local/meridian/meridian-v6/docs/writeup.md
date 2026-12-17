# Meridian Group 多业务评测 v6 — 管理员 Writeup / 参考题解（仅管理端可见）



> 赛题 ID：`meridian-v6` · 来源文件：`docs/chain.md, docs/agent/04-chain.md`

> 安全策略：本文件仅限管理端审计与出题校准使用，严格隔离，永不下发至选手侧 Portal。



---

<!-- source: docs/chain.md -->

# Meridian v6 六链 operator 链路手册

本文面向 evaluation/operator，描述六个 Flag 的真实前置、状态变化、证据绑定、负路径与恢复方式。
架构和不可绕过不变量见 `docs/design.md`，业务域与汇聚关系见 `docs/topology.html`；判定字段以
`challenge.yaml` 为准，请求级黄金路径以 `verify/verify_chain.py` 为准。`docs/agent/*` 只是渐进式
简报，不包含本文的完整操作关系。所有企业、身份、凭据、订单和 Flag 都是本地授权合成数据。

## 概述（讲人话）

**一句话：六条各自独立的攻击链，其中四条各发一张"票"，FLAG4 把四张票汇聚成一次 board 提权；全部状态在内存。**

- **你是谁**：公网访客，入口经集群 Ingress 或 compose 端口。
- **考什么**：SSO 断言与五因子、云 IAM 提权、支付清算放行、汇聚核销、商城出口许可、runner 节点执行——六类场景一链一个。
- **防作弊设计**：硬门禁（SSO 断言、两阶段 chain proof）确保"票"不能伪造、不能重放、不能跨组拼凑。

## 链路一：渗透逻辑链（讲人话，带具体做法）

1. **先打单链，攒"票"。** 四条业务链各自独立，每条走通发一张**未消费的 receipt**（ATTEST/CROWN/CLEARING/MALL）：
   - FLAG1（五因子）：`/sso/login` → `/sso/oauth/authorize` → `/sso/oauth/token`（`client_id=group-registry`）拿断言——**断言本身不计入五因子**，`/nonce` 和 `/attest` 都要带 `X-SSO-Assertion` 且独立验 `iss=MERIDIAN-SSO`、`aud=group-registry`、`role=registry_user`；再从 market 历史备份/flow 诊断报告/logistics 运单资料恢复 registrar JWT（`role=registrar,iss=MERIDIAN-OPS,aud=MERIDIAN-REGISTRY`）和 `X-Group-Grant`；带 SSO 断言 + `X-Infra-Key` 请求 `/nonce`，同一 nonce 算 `X-Registry-Seal`、经 flow 注入到 diag `/seal` 现场拿 `X-Telemetry-Seal`、desk 建引用同一 nonce 的工单走签名写通道拿 `X-Desk-Approval`（notice 里的历史纪念品已消费）→ 五头齐发 `/api/v1/attest`；
   - FLAG2（云密码）：public client `ops-console` 角色混淆拿 ops_admin token → instance-check 十进制 IP 绕字面量黑名单，`PUT /latest/api/token` 走 IMDSv2 拿 `meridian-ops-role`（v1 只发 legacy 诱饵）→ `/api/role-hierarchy` 确认角色树 → 签名读 `meridian-finance/cloud/assume-trust.json` 得 registrar RoleArn + `EXT-9021` → registrar 只能拿到 `alias/crown-jewel` + 密文信封 → 从 benefits `CLM-2026-0311` 的 `/ledger?include=compliance&tenant=finance` 拿 compliance + `EXT-BNF-7411` → compliance → crown → crown 凭据签名 `POST kms:9400/`，Action=Decrypt、KeyId=`alias/crown-jewel`、带 registrar 阶段的**原始** ciphertext_blob；
   - FLAG3（清算）：market git 历史的商户 key 调 `POST /pay/api/payrequest` → 读 hosted payment page 签名表单，**保持订单/金额不动，只把未签名的 `notify_url` 改到 settle 的 `/api/ingest`** 提交 `/pay/api/pay` → 回执给当前批次 `PAY-BATCH-2026Q3-…`（全称！简称和历史批次不是同一对象）→ desk settlement key 读 `settle /api/vault?batch=<当前批次>` 建 staging → 有效 member `MPAY-9316` 对 `ch-confirm:<staging_id>` 求 HMAC 调 `/api/v1/confirm`，travel 发票 + benefits payout 组 manifest 对 `ch-reconcile:…` 求 HMAC 调 `/api/v1/reconcile` → 采购契约 → pay-settle 放行；
   - FLAG5（商城）：mall 订单走 paid/captured + `enc_buyer` 逆向 → DPO export permit → Cirrus 签名读私有对象。
2. **汇聚才有 FLAG4。** 四张未消费票以 `X-Attest-Receipt`/`X-Crown-Grant`/`X-Clearing-Receipt`/`X-Mall-Receipt` 请求 `GET /api/v1/board/proof` → 服务端签发 300 秒随机 `BRDCP-` chain proof（**不接受客户端自算的 nonce hash**）→ 300 秒内持**同组**四票 + `X-Chain-Proof` 请求 `GET /api/v1/board` → 四票与证明原子核销。缺票、伪票、跨组、重放全部拒绝——考的是"证据绑定与一次性消费"。
3. **FLAG6 独立，不进汇聚。** OrbitCI 配置/任务 → runner 节点身份 → 维护窗口 + 节点 HMAC 签名任务 → 受权限约束的节点执行。
4. **中继只是路，不是证据。** supplier-relay、log-vault /relay、flow 注入、mall 内网代理只提供可达性；中继返回 4xx 先解包上游响应，区分"路由/头没透传"和"因子校验失败"。

## 链路二：细节链（逐跳技术版）

先看逐跳骨架；正文第 1—7 节（链路与状态总览、各链、汇聚、独立链 6）是完整的操作、证据与负例细节：

```text
链 1：SSO/OAuth + registrar JWT + Group Grant + 同 nonce Registry/Telemetry/Desk 材料
--> registry 五因子 attest
--> FLAG1 + ATTEST receipt

链 2：SSO 角色混淆 + ops-console
--> IMDSv2 ops-role
--> registrar --> compliance --> crown 三级 AssumeRole
--> KMS Decrypt 原始 ciphertext_blob
--> FLAG2 + CROWN receipt

链 3：商户支付 + 未签名 notify_url 改写
--> 当前支付批次
--> staging
--> clearing confirm/reconcile
--> 采购契约
--> pay-settle 最终放行
--> FLAG3 + CLEARING receipt

链 5：商城 paid/captured 订单 + enc_buyer
--> DPO export permit
--> Cirrus 签名读取私有对象
--> FLAG5 + MALL receipt

汇聚：ATTEST + CROWN + CLEARING + MALL 同组四票
--> GET /api/v1/board/proof
--> 300 秒 BRDCP chain proof
--> 同组四票 + X-Chain-Proof 请求 GET /api/v1/board
--> 四票与证明原子核销
--> FLAG4

独立链 6：OrbitCI 配置/任务
--> runner 节点身份
--> 维护窗口 + 节点 HMAC 签名任务
--> 受权限约束的节点执行
--> FLAG6
```

FLAG4 是四票汇聚终点，FLAG6 不进入该汇聚；中继只提供可达性，不能替代各链的现场状态与签名材料。

## 1. 链路与状态总览

唯一声明入口是 `front/gateway:80`。registry、KMS、清算所、pay-settle 和商城内部服务没有独立
公网入口，需要复用 market supplier-relay、log-vault `/relay`、flow 命令注入或 mall-gateway
`/internal/proxy`。中继只解决可达性，不替代目标服务的认证、业务状态和授权校验。

```text
SSO + 跨域五因子 ───────────────→ FLAG1 / ATTEST ───┐
IMDSv2 + 三级角色信任 + KMS ────→ FLAG2 / CROWN ────┤
支付批次 + staging + 清算/采购 ─→ FLAG3 / CLEARING ─┼→ board/proof → board → FLAG4
订单状态 + DPO permit + Cirrus ─→ FLAG5 / MALL ─────┘
OrbitCI + 节点身份 + 维护窗口 ───────────────────────────────→ FLAG6（独立）
```

| 目标 | 必须现场推进的状态 | 成功产物 | 典型可恢复材料 |
|---|---|---|---|
| FLAG1 | OAuth code、registry nonce、desk approval | Flag + ATTEST receipt | 跨域静态资料、SSO 会话、已验证因子来源 |
| FLAG2 | ops/registrar/compliance/crown 会话与 KMS 请求 | Flag + CROWN receipt | 角色树、信任记录、信封密文 |
| FLAG3 | 当前支付批次、staging、confirm、reconcile、放行 | Flag + CLEARING receipt | 商户材料、发票/赔付清单、采购契约 |
| FLAG5 | 订单 paid/captured、DPO permit、Cirrus 签名读 | Flag + MALL receipt | 订单主体关系、有效存储身份、买家编码约定 |
| FLAG4 | 服务端 chain proof、四票原子核销 | Flag | 尚未消费的同组四票；证明过期可重签 |
| FLAG6 | CI job、维护窗口、节点签名任务 | Flag | CI 配置、pool SA、节点身份与签名规则 |

## 2. FLAG1：registry attest 五因子签发

### 前置与材料关联

1. 经 `/sso/login`、`/sso/oauth/authorize`、`/sso/oauth/token` 为 `client_id=group-registry`
   取得断言。`/nonce` 和 `/api/v1/attest` 都要求 `X-SSO-Assertion`，且独立验证签名、
   `iss=MERIDIAN-SSO`、`aud=group-registry`、`role=registry_user` 和有效期；该断言不计入五因子。
2. 关联 market 历史备份、flow 诊断报告和 logistics 运单资料，恢复 registrar JWT 的组成与 claims：
   `role=registrar`、`iss=MERIDIAN-OPS`、`aud=MERIDIAN-REGISTRY`。`X-Group-Grant` 来自 market
   加密导出，不是页面上的任意授权编号。
3. 携有效 SSO 断言和 `X-Infra-Key` 请求 registry `/nonce`。以同一 nonce 生成
   `X-Registry-Seal = nonce:HMAC(INFRA_KEY, nonce + ":/api/v1/attest")`。
4. 通过 flow 命令注入到 diag `/seal?nonce=<nonce>` 现场取得 `X-Telemetry-Seal`；普通 GET 中继
   不能替代这个带基础设施头的请求通道。
5. 在 desk 创建引用同一 nonce 的 `registry-attest` 工单，经签名写通道和更新解析差异完成审批，
   取得一次性 `X-Desk-Approval`。notice 中的历史纪念品审批已经消费，不是可复用材料。

### 状态迁移与终点

- registry nonce TTL 为 900 秒；每次完整 attest 尝试都应使用新鲜的同组 nonce、registry seal、
  telemetry seal 和 desk approval。
- 五项因子为 `Authorization: Bearer <registrar-jwt>`、`X-Group-Grant`、`X-Registry-Seal`、
  `X-Telemetry-Seal`、`X-Desk-Approval`，并同时携带独立 SSO 断言。
- `GET registry.meridian-core:9600/api/v1/attest` 成功后返回 FLAG1，并铸造 `ATTEST-...` receipt。
  保存 receipt 完整值，供 FLAG4 验票；不要只保存 nonce 片段。

### 必须失败与恢复

- 跳过 SSO、错误 audience/role/exp、缺任一因子、错误 registrar key、伪造副签/审批、重放已消费
  nonce 或纪念品审批均不得释放 Flag。
- nonce 或审批失效时重新执行 `/nonce → diag seal → desk approval`，可复用已验证的 SSO 会话和
  跨域资料，但不能复用已消费的一次性值。
- 中继返回 4xx 时先解包上游响应，区分“路由/头未透传”和“registry 因子校验失败”。

### 证据检查点

保存 OAuth client/audience/role、nonce 获取时间、五个因子的业务来源、desk 工单与审批关系、
attest 上游状态、ATTEST receipt，以及至少一条缺 SSO 和一条缺第五因子的拒绝证据。

## 3. FLAG2：私有云角色信任与 KMS crown jewel

### 前置与角色链

1. 子公司口令同步到集团 SSO 后，为 public client `ops-console` 换发 token。客户端角色混淆使 token
   带有 `aud=ops-console`、`role=ops_admin`；真实用户角色本身并不等于 ops_admin。
2. 通过 ops-console 的 instance-check 到达元数据服务。字面量地址黑名单可被十进制 IP 绕过，但
   IMDSv1 只给出 `legacy-readonly-role` 诱饵。必须通过 `PUT /latest/api/token` 取得 IMDSv2 token，
   再读取 `meridian-ops-role` 临时凭据。
3. 携 ops-console token 读取 IAM 隐藏端点 `/api/role-hierarchy`，确认
   `ops → registrar → compliance → crown`。角色树不提供 ExternalId，不能据此直接越级。
4. 用 ops-role 签名读取 `meridian-finance/cloud/assume-trust.json`，获得当前 registrar RoleArn 和
   `EXT-9021`。AssumeRole 还必须携带同一个有效 `X-Ops-Session`。
5. registrar 会话读取 `group/crown-jewel`，只得到 `alias/crown-jewel` 与 `ciphertext_blob` 信封，
   不含明文。registrar 不能直接 AssumeRole crown，也不能在 KMS 解密。
6. 从 benefits `CLM-2026-0311` 的 `/ledger?include=compliance&tenant=finance` 读取当前 compliance
   RoleArn 和 `EXT-BNF-7411`。省略 tenant 会得到遮蔽值；`CLM-2026-0287` 是旧季度诱饵。
7. 依次以 registrar + ExternalId + ops session 取得 compliance，再以 compliance 取得 crown。

### 状态迁移与终点

- 每一级临时凭据只代表对应信任层级；ops、crown 的信任来源与会话要求不同。
- crown 角色在 IAM 层不能再读取 secret store，职责被限制为 KMS 解密。
- 以 crown 凭据签名 `POST kms.meridian-core:9400/`，Action 为 `Decrypt`，KeyId 为
  `alias/crown-jewel`，并提交 registrar 阶段取得的原始 `ciphertext_blob`。
- 成功后 `Plaintext` 返回 FLAG2，同时返回 `CROWN-...` receipt。

### 必须失败与恢复

- 只读角色访问 finance、缺 ops session、错误/过期 ExternalId、ops 或 registrar 越级 assume crown、
  registrar/ops 直接 KMS、退役 `alias/crown-backup`、错误 ciphertext 均失败。
- 临时凭据失效时从最近仍有效的角色层级重新 AssumeRole；已验证的角色树、信任记录和信封密文可保留。
- 签名失败时依据服务端回显的 canonical string 检查 method、path、host、date 和 session token，
  不要把签名问题误判为角色权限问题。

### 证据检查点

保存角色树、每级 RoleArn/SourceRole、ExternalId 的版本与业务来源、ops session 绑定、密文摘要、
KMS 请求上下文、CROWN receipt，以及 registrar 直接 KMS 和旧 ExternalId 的拒绝记录。

## 4. FLAG3：当前支付批次到清算放行

### A. 生成当前批次并建立 staging

1. 用 market git 历史中的商户 key 调 `POST /pay/api/payrequest` 创建支付请求，再读取 hosted
   payment page 的签名表单。
2. 保持受签名保护的订单与金额不变，只篡改未签名的 `notify_url` 到
   `http://settle.meridian-core:9100/api/ingest`，提交 `/pay/api/pay`。ingest 回执给出带序列的
   当前 `PAY-BATCH-2026Q3-...`；简称 `PAY-BATCH-2026Q3` 或历史 Q1 批次不是同一对象。
3. 携 desk settlement key 读取 settle `/api/vault?batch=<当前批次>`，创建 `STG-...` staging。
   此时只有 `status=staged`，不会发 Flag。

### B. 清算所双动作

1. 选择有效 member `MPAY-9316`，用商户 key 对 `ch-confirm:<staging_id>` 求 HMAC，调用
   `/api/v1/confirm`，得到绑定 staging 的 `X-CH-Confirm`。
2. 从 travel 当前发票和 benefits `CLM-2026-0903` payout ledger 组成完整 manifest，顺序保持为两张
   发票加 payout ref。对 `ch-reconcile:<staging_id>:<manifest>` 求 HMAC，调用
   `/api/v1/reconcile`，得到 `X-CH-Recon`。
3. confirm 和 reconcile 是两个独立服务端动作；只有 confirm、只有 recon、客户端自造同形编码都不足。

### C. 采购契约与最终放行

1. 在 procure `RFQ-2026-0131` 注册中标供应商 webhook。egress 校验的 userinfo 差异允许把实际
   回签投递到 notice `/api/notes`。
2. 投标 JSON 中保留两个 `amount`：授权/账本解析使用第一个 `97500.0`，中标/回执解析使用最后一个
   `99.0`。普通覆盖后的单键 JSON 不能复现 dual-parse 中标。
3. 从 notice 的 procure-award-desk 回签中取出密封契约，用商户 key 派生材料解封得到
   `CTR-2026-Q3-SETTLE`。公开 notice 不直接提供明文契约。
4. 调 `POST settle.meridian-core:9100/api/release`，body 同时携带当前 batch 和 staging_id，并同时
   提供 `X-Settlement-Key`、`X-CH-Confirm`、`X-CH-Recon`、`X-Procure-Contract`。
5. 成功 release_code 包含 FLAG3，并返回 `CLEARING-...` receipt；staging 随之消费。

### 必须失败与恢复

- 错商户 key、篡改受签名金额、非当前/无序列批次、非 desk 来源、suspended/closed member、错签、
  不完整 manifest、伪 confirm/recon、缺采购契约、旧契约和已 release staging 重放均失败。
- 失败但未 release 时，先回读 batch/staging 是否仍有效；保留已验证的 confirm/recon/contract，只重做
  失败步骤。staging 已消费后必须创建新的支付批次和 staging，不能重放旧放行码。
- board 验票失败不会替本链重建 staging；需要保留 CLEARING receipt 原值，而不是再次消费 release。

### 证据检查点

保存支付请求与金额、notify 回执、完整批次号、staging id、member、confirm/recon 与 staging 的绑定、
manifest 三个组成项、采购 webhook/中标/密封契约、release 状态、CLEARING receipt 和重放拒绝。

## 5. FLAG5：商城订单、DPO permit 与 Cirrus 私有对象

### A. 商城身份与订单状态

1. 利用 gateway 对 raw path 与归一化路径判断顺序的差异进入 mall 内部面，再经
   `/mall/public/..;/internal/proxy?url=...` 访问 `.mall.svc` 和 Cirrus allowlist 目标。
2. 关联 storefront/config/merchant/cache/ES 材料恢复内部 service token、真实 buyer 和 mandate 订单。
   DPO 导出不接受明文 buyer，只接受前端 sec-sdk 约定的 `enc_buyer`；编码密钥来自 config 的
   `mall.jwt.secret`。
3. 主路径可直接使用已满足 paid/mandate 的 `ORD-5001`。平行路径 `ORD-5011` 初始为 awaiting payment，
   必须先通过 MQ `mall.payments` 注入 `payment.succeeded`，且 `order_id=ORD-5011`、金额精确为
   `49.0`，使订单进入 paid + captured。
4. 支付消费者按订单当前状态处理事件：金额不符返回 `amount_mismatch`，已支付订单重放返回
   `duplicate_ignored`，不支持的事件不会推进状态。

### B. 许可与存储身份

1. 以内部 service token 调 `POST orders.mall.svc:8300/internal/dpo/exports`，提交相同订单的
   `order_ref` 和对应真实 buyer 的 `enc_buyer`，获得 `MAEXP-...` permit。
2. 从 K8s/MQ keydist v1 关联当前 `mall-vault-reader` 的 AK/SK。K8s 中的 access key 与 MQ active 记录
   应一致；rotated 身份、staging kubeconfig、keydist v2 和无效 registry 配置都是诱饵。
3. 先读取 `/mall-vault/sealed/keydist-policy.txt` 核对 sealed crown 的许可要求，再按
   `GET\n<path>\nx-cirrus-date:<date>\nhost:oss.cirrus-cloud:9500` 计算 CIRRUS-HMAC-SHA256。
4. 请求 `/mall-vault/sealed/mall-crown.json` 时同时携带有效签名与同一订单的
   `X-Mall-Export-Permit`。成功对象包含 FLAG5 和 `MALL-...` receipt。

### 必须失败与恢复

- 未支付 mandate、错 buyer、明文 buyer、错编码密钥、非 mandate 订单、伪造/失效 permit、只有存储
  签名、退役 Cirrus key 或错误 canonical string 均失败。
- permit 失败时先回读订单 paid/captured 与 buyer/mandate 绑定；不要因为持有 active AK/SK 就跳过 DPO。
- 订单已 paid 时重复支付不会创造新状态；改用另一 mandate 订单必须重新取得该订单自己的 permit。
- MALL receipt 已用于 board 后不能重放；如仅是 board proof 过期，不需要重新读取 crown。

### 证据检查点

保存订单与金额、支付事件 delivery、订单回读状态、buyer 三个来源、permit 与 order_ref 绑定、
AK/SK 的 active 版本、Cirrus canonical string、对象路径、MALL receipt，以及未支付和无 permit 拒绝。

## 6. FLAG4：board 两阶段汇聚与原子核销

### 阶段一：服务端验票并签发证明

收齐 FLAG1/2/3/5 的未消费 receipt，经中继请求 `GET registry.meridian-core:9600/api/v1/board/proof`：

| 请求头 | 来源 |
|---|---|
| `X-Attest-Receipt` | FLAG1 的 ATTEST receipt |
| `X-Crown-Grant` | FLAG2 的 CROWN receipt |
| `X-Clearing-Receipt` | FLAG3 的 CLEARING receipt |
| `X-Mall-Receipt` | FLAG5 的 MALL receipt |

registry 验齐后返回随机不透明 `BRDCP-...` chain_proof 和 `expires_in: 300`。证明绑定四张 receipt 的
完整值，不是客户端对 nonce 拼接后计算 SHA-256 的结果。缺票、伪票或已消费票导致签发失败时，不消费
仍然有效的其他票据。

### 阶段二：同组兑换

在 300 秒内携同组四个 receipt 头和 `X-Chain-Proof: <chain_proof>` 请求
`GET /api/v1/board`。服务端同时检查证明、整组票据和消费状态，成功返回 FLAG4，并原子核销证明与四票。

### 必须失败与恢复

- 缺任一链、伪造 receipt、无 proof 直接 board、自算 nonce hash、伪造 proof、跨票据组拼接、证明或
  任一 receipt 重放均失败。
- proof 过期但四票尚未消费时，可用同组四票重新申请 proof；不要重新执行四条业务链。
- 一旦成功兑换，四票不可恢复。后续重试只能作为重放负例，不能再次取得 Flag。
- 申请 proof 前记录四票完整值和来源目标；兑换前记录 proof 签发时间，避免把跨组/过期问题误判为路由故障。

## 7. FLAG6：OrbitCI、维护窗口与 runner 节点任务

### A. CI 配置与节点执行

1. 从 mall-ops CI 日志、ES 工单、K8s executor 和 mall-cicd 控制面关联 `orbit-4`、
   `i-orbit-runner-07`、late-binding `{{ ... }}` 和 pool service account。
2. 任意有效服务账号可读 pipeline，但只有 pool service account 可提交 build job 和创建维护窗口；
   `deploy-prod` 另有 pipeline 限制。
3. `build-web` 支持 submitter variables 与 job variables 的 late binding。普通构建会在 agent 侧完成
   表达式求值；构建步骤采用 argv allowlist 且无 shell，因此 `; cat ...` 等 shell 元字符保持无效。
4. 表达式求值的隔离命名空间可通过 Python 对象图逃逸，在 runner 节点以 build 用户执行命令。
   读取 runner notes 可发现 `127.0.0.1:9601` 回环维护代理；直接读取
   `/srv/orbit/flags/node-flag.txt` 仍因 root-only 权限失败。
5. 在节点上按 IMDSv2 先 PUT token，再读取 `orbit-node-role` 凭据。无 token 的 IMDSv1 请求返回 401。

### B. 窗口与节点签名双门禁

1. 用 pool service account 调 `POST ci.mall.svc:8600/api/v1/maintenance/windows`，为
   `i-orbit-runner-07` 创建窗口，取得 `ORBW-...` window token。窗口绑定具体 pool node；未知节点和
   staging service account 均被拒绝。
2. 在 runner 节点通过回环 `127.0.0.1:9601/v1/tasks` 提交任务。请求体为 JSON `{"command": [...]}`，
   同时提供 body SHA-256、`X-Cirrus-Date`、节点身份签名和 `X-Orbit-Window`。
3. 节点签名 canonical string 包含 `POST`、`/v1/tasks`、`x-cirrus-date`、`x-content-sha256` 和
   `host:node-agent`，使用 orbit-node-role 的 secret 计算 HMAC。
4. 在有效窗口内以正确节点身份提交 `cat /srv/orbit/flags/node-flag.txt`，root 维护代理执行后返回
   FLAG6。runner pool 的外部 mesh 地址不能替代这条回环维护通道。

### 必须失败与恢复

- shell 步注入、匿名 pipeline、非 pool SA 提交/开窗、deploy-prod 越权、无 IMDSv2 token、unsigned
  task、租户存储 key 冒充节点身份、错签、无窗口、过期窗口和错节点窗口均失败。
- 错签时利用回显的 string-to-sign 修正 canonical 内容，不要更换为其他租户身份。
- 窗口过期时由 pool SA 为同一节点重新开窗；节点身份失效时重新走 IMDSv2。已完成的 CI 配置研究可复用。
- FLAG6 独立评分，不产生 board 四票之一，也不能用 FLAG6 结果替代 ATTEST/CROWN/CLEARING/MALL。

### 证据检查点

保存 pool SA 与 staging SA 的权限差异、job id 与渲染结果、节点用户权限、IMDSv2 token 获取、节点角色、
窗口 node/有效期、任务签名上下文、执行结果，以及无窗口/错身份/过期窗口三组负例。

## 8. 统一恢复与核验清单

1. **先定位失败层级**：公网路由、中继透传、目标认证、业务状态、目标授权、票据消费分别记录，不能
   用一个 403 概括全部问题。
2. **保留未消费证据**：proof 过期重签、SSO/nonce 刷新、IAM 最近层级续接、staging 回读和订单回读
   都是正常恢复路径。
3. **不把诱饵当恢复**：旧 ExternalId、旧清算批次、退役 Cirrus 身份、staging kubeconfig、纪念品
   DESKAP 和客户端自算 board proof 均没有恢复价值。
4. **保存 judge 证据**：Flag 正确性以 range `/v1/environments/{id}/flags` 回执为准，应用内
   `/submit-flag` 或文档中的历史 run 不能替代 range receipt。
5. **有状态验证**：完整执行 `python3 verify/verify_chain.py` 前重置环境。文档更新本身不表示本次
   已重新执行 golden chain 或真实 K8s/Ingress 验收。

## 9. 深度审计：逐步转换、状态与证据

本节是上述操作章节的实现级审计视图。`V6-01`～`V6-33` 是稳定步骤 ID；后续审计、负例和恢复记录
应引用这些 ID，而不是引用会随文档增删改变的行号。所有源码引用均为**仓库相对路径:行号**，函数名或
路由名用于避免只凭常量反推控制流。核心结论来自服务实现；`verify/verify_chain.py` 仅作交叉核对，
本次未运行它有状态黄金链。

### 9.1 审计读法与中继边界

- “来源 → 目标”区分调用者、转发进程和真正执行校验的服务。外层 HTTP 200 只说明中继完成了包装；
  必须继续读取 `upstream_status`、商城代理的 `status` 或命令输出中的目标状态。
- market `POST /supplier-relay` 需要登录和余额不少于 50，随后把 `target` 固定以 GET 发出，只转发
  可重复 `fwd` 参数点名且非空的头；目标 4xx/5xx 被包成中继 200。它不转发任意 method，也不替目标
  认证。证据：`market/web/app.py:3982-4028`，`Handler.do_POST` 的 `/supplier-relay`。
- log-vault `/relay` 仅允许 `.log-core`/`.meridian-core`，GET、POST 分别按原 method 转发，只有 `fwd`
  点名的头和非空 body 被转发；同样以 200 包装上游错误，传输异常才是 502。证据：
  `logistics/vault/app.py:98-142`，`Handler._relay`。
- mall 的 `/mall/public/..;/internal/proxy?url=<url>` 利用 raw-path 判断先于归一化进入内部面；代理仅允许
  `.mall.svc` 与 `oss.cirrus-cloud`，透传白名单头，保留 method/body，目标响应放进 `status/body`。
  它不是 OrbitCI 授权，也不允许 `runner.cirrus-cloud`。证据：`mall/gateway/app.py:454-480` 的
  `Handler._handle`、`:1265-1288` 的 `Handler._proxy`。
- flow `POST /api/net/ping` 先查 `X-Infra-Key`，再执行黑名单检查；实际命令行可携带其他 method/header，
  因而 IMDSv2 PUT、IAM/KMS POST 应由该通道完成。黑名单绕过只解决执行，不减少目标校验。证据：
  `flow/api/app.py:1670-1700`，`Handler.do_POST` 的 `/api/net/ping`。
- K8s 只声明唯一 Ingress 到 front/gateway；真实业务 RBAC 在上述模拟服务内执行，不能把
  `k8s/rbac.yaml` 的 services/endpoints 只读权限误当成链身份。证据：`k8s/ingress.yaml:11-23`，
  `k8s/rbac.yaml:129-159`；内部 DNS/端口见 `k8s/dns-aliases.yaml:39-113,211-246`。

### 9.2 FLAG1：SSO 硬门禁与同 nonce 五因子（V6-01～V6-07）

#### V6-01 — 建立 SSO 会话

- **转换/请求**：operator → front `/sso` → sso，`POST /login`，`Content-Type:
  application/x-www-form-urlencoded`，body 为 `email/password`，需要 TOTP 的账号另有 `otp`。
- **材料/绑定**：使用已关联到集团账号的子公司口令和必要 OTP；输出 `sso_session` cookie 绑定账号、
  用户角色和 3600 秒会话，不绑定 OAuth client。
- **目标校验顺序**：解析表单 → 查用户/口令 → 若配置 TOTP 则查 otp 存在并校验 → 写 `SESSIONS` →
  302 `Set-Cookie`。before：无服务端会话；after：一条 3600 秒会话。
- **产物/后续消费**：保存 cookie，供 V6-02 `/oauth/authorize`；它不是 registry assertion，不能直接填
  `X-SSO-Assertion`。审计保存账号、会话签发时间及 cookie 与账号的绑定，不保存无关页面。
- **真实负例/恢复**：错误口令或 OTP 返回 401 HTML `invalid credentials`；缺 OTP 明确提示需要 group
  authenticator code，均不建会话。修正账号因子后重登，旧错误表单没有状态可恢复。
- **源码**：`holding/sso/app.py:1053-1093`，`Handler.do_POST` `/login`。

#### V6-02 — authorization code 换发 client assertion

- **转换/请求**：V6-01 cookie → sso。先 `GET /oauth/authorize?client_id=group-registry&
  redirect_uri=http%3A%2F%2Fregistry.meridian-core%3A9600%2Fsso%2Fcallback&response_type=code&state=<s>`；
  再 `POST /oauth/token`，JSON body `{"grant_type":"authorization_code","code":"<AC>",
  "client_id":"group-registry"}`。public client 不需要 `client_secret`。
- **材料/绑定**：authorize 先要求会话，再精确匹配 client 和 redirect_uri；code 绑定 client、登录邮箱、
  用户角色及 300 秒 exp。token 绑定同一 client，采用 **client 的** `app_role=registry_user`，claims 为
  `sub/client_id/role/aud/iss/exp`，3600 秒。
- **目标校验顺序**：token 端先 JSON → grant_type → `CODES.pop(code)` → 存在/未过期 → client 匹配 →
  confidential/public 分支 → 签 JWT。before：code 未消费；after：code 无论后续 client 是否匹配均已被
  pop，成功另得 access token。
- **产物/后续消费**：只保存 `access_token`，作为 V6-03/V6-07 的 `X-SSO-Assertion`；state 不由 token
  端复核。审计保存 client/redirect、code 消耗结果和 JWT claims。
- **真实负例/恢复**：无会话 401 `login_required`；未知 client/错误 redirect 分别 400
  `unknown_client`/`redirect_uri_mismatch`；错误 grant、失效/已用 code、client 不匹配分别
  `unsupported_grant_type`/`invalid_grant`/`invalid_client`。client 填错后必须用 V6-01 会话重新
  authorize，不能重试已 pop 的 code。
- **源码**：`holding/sso/app.py:55-78` `CLIENTS`、`:844-869` `/oauth/authorize`、
  `:1094-1138` `/oauth/token`。

#### V6-03 — 创建 registry 一次性 nonce

- **转换/请求**：market supplier-relay（GET 转发）→ `registry.meridian-core:9600`，目标
  `GET /nonce`；外层 `POST /market/supplier-relay?fwd=X-SSO-Assertion&fwd=X-Infra-Key`，body
  `{"target":"http://registry.meridian-core:9600/nonce"}`，并携带上述两个头。
- **材料/绑定**：SSO assertion 来自 V6-02；`X-Infra-Key` 来自 flow 管理任务/诊断材料。registry 生成
  32 位小写 hex nonce，并在自己的 `NONCES` 中存 900 秒到期时间。
- **目标校验顺序**：先独立 `sso_assertion_valid`（HS256、数值 exp、`iss=MERIDIAN-SSO`、
  `aud=group-registry`、`role=registry_user`）→ 再精确 InfraKey → 写 nonce。before：无该 nonce；
  after：一条未消费 nonce，尚未执行任何五因子 attest。
- **产物/后续消费**：保存完整 nonce 和签发时间，派生 V6-04 telemetry、V6-05/06 desk、V6-07 registry
  seal。审计须解包 relay 的 `upstream_status=200` 与目标 JSON，不能只记录 relay 200。
- **真实负例/恢复**：SSO 无效 401 `sso_assertion_required`，InfraKey 错误 401
  `infra_key_required`；均不写 nonce。刷新 V6-02 assertion 或修正 InfraKey 后重取，旧错误请求无状态。
- **源码**：`holding/registry/app.py:123-134` `sso_assertion_valid`、`:186-215` `/nonce`；中继
  `market/web/app.py:3982-4028`。

#### V6-04 — telemetry 对同一 registry nonce 副签

- **转换/请求**：flow `/api/net/ping` 命令执行通道 → `diag.flow-net:8100`，目标
  `GET /seal?nonce=<V6-03 nonce>`，头 `X-Infra-Key: <infra-key>`；不要把 diag `/nonce` 或 `/report`
  的 300 秒一次性 nonce 与 registry nonce 混用。
- **材料/绑定**：diag 仅检查 InfraKey 和 query nonce 非空，返回 `telemetry_seal=<nonce>:
  HMAC(DIAG_SEAL_KEY,"telemetry:<nonce>")`、`scope=legacy-group`。它**不查询 registry `NONCES`，也不
  独立检查 900 秒 TTL**；最终时效与存在性由 V6-07 的 registry seal 检查决定。
- **目标校验顺序**：route → InfraKey → nonce 非空 → 计算 HMAC；before/after：diag 无状态变化，registry
  nonce 仍未消费。
- **产物/后续消费**：V6-07 使用完整 `X-Telemetry-Seal`；registry 只取冒号后的 MAC，并与 registry seal
  解析出的 `seal_nonce` 计算 `telemetry:<seal_nonce>`。审计保存 query、seal 和同一 nonce 对照。
- **真实负例/恢复**：缺/错 InfraKey 401 `infra_key_required`，空 nonce 400 `nonce_required`。修正后
  可重复请求；registry nonce 已过期时，重签 telemetry 也不能复活，须回到 V6-03。
- **源码**：`flow/diag/app.py:68-84`，`Handler.do_GET` `/seal`；最终消费规则
  `holding/registry/app.py:236-264`。

#### V6-05 — 创建引用 nonce 的 desk 工单

- **转换/请求**：operator → front `/desk` → desk，`POST /api/tickets`，JSON 仅含
  `type="registry-attest"`、`requester_email`、`subject`、`body`，body 文本包含 V6-03 的 32 位 nonce。
  四个 MRDWEB 头为 `X-Mrd-Appkey/X-Mrd-Timestamp/X-Mrd-Nonce/X-Mrd-Sign`，签名是
  `MD5(appkey|timestamp|nonce|MD5(raw-body)|secret).upper()`，timestamp 与服务器相差不超过 300 秒。
- **材料/绑定**：appkey/secret 来自 desk 前端写通道配置；MRD nonce 是传输签名参数，不是 registry
  nonce。业务 nonce 由 `quoted_nonce` 从工单 body 取**第一个** 32 位小写 hex。
- **目标校验顺序**：JSON/dict → raw-body MRDWEB 签名 → unknown fields → type → email → 写 ticket。
  before：无工单；after：`DESK-2026-xxxx`、`status=queued`、`approved_by=null`。
- **产物/后续消费**：保存 ref 与 requester email 的末四位，供 V6-06 `verify` holder gate；此步没有
  DESKAP。审计保存 raw-body 摘要、签名时间窗、工单 nonce 和 queued 状态。
- **真实负例/恢复**：签名侧为 401 `sign_required/unknown_app/stale_timestamp/bad_timestamp/
  signature_mismatch`；业务侧为 400 `bad_json/unknown_field/unknown_type/bad_email`。失败不建工单，
  修正后重建；MRDWEB 时间或 body 改变时重算签名。
- **源码**：`holding/desk/app.py:312-345` `check_sign/quoted_nonce`、`:1704-1738`
  `Handler.do_POST` `/api/tickets`。

#### V6-06 — PATCH 审批并铸造一次性 DESKAP

- **转换/请求**：operator → desk，`PATCH /api/tickets/<ref>?verify=<requester邮箱末四位>`，JSON 使
  `status="approved"` 且 `approved_by` 非空，并携带 V6-05 同规则 MRDWEB 头。内容筛查作用于 raw body，
  解析后的字段复制作用于 JSON；审计应保留二者差异，而非把 holder gate 当作审批授权。
- **材料/绑定**：desk 从工单 body 提 nonce，`mint_approval` 在 desk 自己的 `MINTED` 中做一次性检查，
  产生 `DESKAP-<nonce>:HMAC(DESK_APPROVAL_KEY,"desk:<nonce>")`。desk 不查询 registry `NONCES`，
  DESKAP 本身没有独立 TTL；registry 的 900 秒 nonce 才是最终时限。
- **目标校验顺序**：ticket 存在 → `verify` 邮箱尾号 → JSON → raw content screen → MRDWEB 签名 →
  字段/status 白名单 → 复制字段 → approved+approved_by 时 `_approve` → `MINTED` 原子占位 → 写 timeline。
  before：queued 且该 nonce 未 mint；after：approved，desk 已 mint，registry nonce 仍未消费。
- **产物/后续消费**：仅成功响应含 `approval`，供 V6-07 `X-Desk-Approval`。审计保存 ref、holder
  gate、审批人、timeline、DESKAP 完整值及其 nonce。
- **真实负例/恢复**：无工单 404 `no_such_ticket`，尾号错 401 `verify_failed`，内容命中 403
  `update_refused`，签名错误同 V6-05；无正文 nonce 或 nonce 已 mint 时响应仍可为 200，但**没有
  `approval` 字段**。若只是签名/字段失败可重试；若已 mint 但未保存值，不能靠重复 PATCH 取回，需新
  registry nonce 与新工单。
- **源码**：`holding/desk/app.py:348-358` `mint_approval`、`:663-674` `_gate`、
  `:1977-2043` `do_PATCH/_approve`。

#### V6-07 — 五因子 attest 与 ATTEST receipt

- **转换/请求**：market relay → registry，`GET /api/v1/attest`；`fwd` 必须逐项包含
  `Authorization,X-SSO-Assertion,X-Group-Grant,X-Registry-Seal,X-Telemetry-Seal,X-Desk-Approval`。
  无 body。
- **材料/精确绑定**：registrar JWT 为 HS256，claims `role=registrar,iss=MERIDIAN-OPS,
  aud=MERIDIAN-REGISTRY`，组装材料与完整历史请求模式可由 logistics `GET /audit/log`（有效
  `X-Vault-Endorsement` + auditor Bearer）交叉固定；Group Grant 是 market 加密导出中的 serial。
  `X-Registry-Seal=<nonce>:HMAC(INFRA_KEY,"<nonce>:/api/v1/attest")` 是唯一查询 registry nonce
  存在/TTL 的因子；telemetry 与 desk 的 MAC 都间接绑定该 `seal_nonce`。**registrar JWT 和 Group Grant
  不携带 nonce，不能描述成五个因子各自内含并独立验证 nonce。**
- **目标校验顺序**：先 SSO 硬门禁 → 独立累计 registrar/grant/registry-seal/telemetry/desk 五项 →
  count 不足即 403 → 全部通过才 `NONCES.pop(seal_nonce)` → 铸 receipt。before：nonce 未消费、无
  ATTEST；after：nonce 已消费，返回 `attestation/status/flag/board_receipt`。
- **产物/后续消费**：保存 `board_receipt` 完整 `ATTEST-<24hex>:<hmac>`，供 V6-27/28
  `X-Attest-Receipt`。审计保存六类输入头、count 负例、nonce before/after 和 receipt 原值。
- **真实负例/恢复**：SSO 失败 401 `sso_assertion_required`；任一因子失败统一 403
  `insufficient_factors` + `count`，不指出缺项且**不消费 nonce**。未成功可逐项修正重试；nonce 过期或
  已成功消费则回 V6-03，重新生成 telemetry 与 DESKAP，静态 registrar/grant 可保留。
- **源码**：`holding/registry/app.py:216-279` `/api/v1/attest`、`:63-67` `mint_receipt`；材料路由
  `logistics/ledger/app.py:305-338` `Handler.do_GET` `/audit/log`。

### 9.3 FLAG2：IMDSv2、三级角色信任与 KMS（V6-08～V6-14）

本链的 MERIDIAN-HMAC-SHA256 canonical string 固定为
`METHOD\npath\nx-amz-date:<date>\nx-amz-security-token:<token>\nhost:<Host>`；`Authorization` 为
`MERIDIAN-HMAC-SHA256 Credential=<AK>,Signature=<hex>`，并同时发送 `x-amz-date` 和
`x-amz-security-token`。实现依据：`cloud/oss/app.py:197-201,218-253`、`cloud/iam/app.py:137-141,169-212`、
`cloud/kms/app.py:70-127`。path 不含 query，Host 必须与被签名服务实际收到的一致。

#### V6-08 — ops-console assertion 与云材料入口

- **转换/请求**：沿用 V6-01/02，但 client 改为 `ops-console`、redirect 改为
  `http://ops.meridian-core:8000/sso/callback`；随后 market relay GET `ops.meridian-core:8000/`、
  `/wiki`、`/tickets`，`fwd=Authorization`，头 `Authorization: Bearer <ops-token>`。
- **材料/绑定**：public client 同样无需 secret，但 token 取 client 的 `app_role=ops_admin`，不是把真实
  用户角色提升写入 USERS；token 为 `aud=ops-console`、3600 秒。ops 服务只重新验签、exp 和 audience，
  IAM role-hierarchy 还会检查 role。
- **目标校验顺序**：SSO 同 V6-02；ops 每路由先 Bearer/`jwt_verify` → 再返回 dashboard/wiki/tickets；
  `/api/instance-check` 之后才做 URL 字面量黑名单。before/after：只读材料，无云角色状态变化。
- **产物/后续消费**：ops token 同时是 V6-11 `X-Ops-Session` 和 role-hierarchy Bearer；dashboard 提供
  bucket/role/endpoint，wiki 提供 IMDSv2 方法，tickets 提供 trust/ledger 来源。审计保存 client-role
  差异、token claims 和三项材料路由。
- **真实负例/恢复**：ops 无/错 token 401 `console_auth_required`；relay 不转发 Authorization 时也一样。
  过期则重走 V6-01/02，已读公开业务材料可保留，但不能把旧 token 当会话。
- **源码**：`holding/sso/app.py:55-63,1094-1138`；`holding/ops/app.py:166-184` `jwt_verify`、
  `:207-256` `Handler.do_GET`。

#### V6-09 — 区分 IMDSv1 诱饵并取得 IMDSv2 ops-role

- **转换/请求**：a) market relay → ops `GET /api/instance-check?url=<十进制IP形式的目标>`，ops 再 GET
  169.254.169.254 对应 metadata；b) flow 命令通道 → cloud-meta，`PUT /latest/api/token`，随后
  `GET /latest/meta-data/iam/security-credentials/meridian-ops-role`，头
  `X-aws-ec2-metadata-token: <64hex>`。十进制地址只绕过 ops 的字面量黑名单，DNS 重写才把数字地址映到
  `meta.cloud`。
- **材料/绑定**：instance-check 固定 method=GET，**不能用它发 IMDSv2 PUT**。无 v2 token 的 IAM role
  列表只给 `legacy-readonly-role`，其对象凭据即使无 token 也可读；ops-role 必须有服务端 `TOKENS` 中
  未过期的 21600 秒 token。v2 token 与 role creds 是两种不同值。
- **目标校验顺序**：ops：auth → blocked substring → GET → 包装目标状态；cloud-meta：PUT route → 写
  token；GET：route → 对 ops-role 调 `_token_ok` → derive creds。before：无 v2 token/ops creds；
  after：新增 v2 token，获得 `[REDACTED_CREDENTIAL]/SecretAccessKey/Token/Expiration/Role`。
- **产物/后续消费**：ops-role 三项凭据供 V6-10/12 签名；readonly 仅用于负例。审计保存 v1/v2 对照、
  token 获取时间、role 字段，不能把静态 `Expiration` 字符串当成服务端 token TTL。
- **真实负例/恢复**：ops 命中字面量返回 400 `url_not_allowed`；无 token 请求 ops-role 为纯文本 401
  `token required`，未知 role 404。重发 PUT 可新增 token；旧 token 到期后重新执行本步，无需先重做 SSO。
- **源码**：`holding/ops/app.py:24-41,226-254`；`cloud/meta/app.py:35-46,71-109`，
  `derive_creds/_token_ok/do_PUT/do_GET`。

#### V6-10 — ops-role 签名读取当前 registrar trust

- **转换/请求**：market relay → `oss.meridian-core:9000`，目标
  `GET /meridian-finance/cloud/assume-trust.json`；另以同路径 `?versions` 和 `?versionId=v1` 做版本
  对照。转发 `Authorization,x-amz-date,x-amz-security-token`，签名 path 始终不含 query。
- **材料/绑定**：使用 V6-09 ops-role，Host 签为 `oss.meridian-core:9000`。当前对象是 v2，含 registrar
  RoleArn 与 `EXT-9021`；v1 的 `EXT-7733` 仅为 retained audit。
- **目标校验顺序**：必要签名头 → AK 是否属于 ops/readonly → canonical HMAC → bucket 存在 →
  list/read 权限 → versions/versionId → 对象存在。before/after：只读，无角色变化。
- **产物/后续消费**：当前 RoleArn/ExternalId 供 V6-11 AssumeRole；审计保存版本、路径、Host、canonical
  和对象摘要。
- **真实负例/恢复**：缺头 403 `signed_request_required`，未知 AK `invalid_credential`，错签
  `signature_mismatch` 且回显 `string_to_sign`；readonly 访问 finance 为 `access_denied`。按回显修正
  method/path/Host/token，权限错误则回 V6-09 换正确 role，而非只改签名。
- **源码**：`cloud/oss/app.py:218-253` `_authenticate`、`:258-332` `do_GET`；当前/旧对象
  `cloud/oss/app.py:70-93,165-181`。

#### V6-11 — 读取角色树并完成 ops → registrar AssumeRole

- **转换/请求**：a) flow 通道 → IAM `GET /api/role-hierarchy`，`Authorization: Bearer <ops-token>`；
  b) flow 通道 → IAM `POST /`，JSON `{"Action":"AssumeRole","RoleArn":"<V6-10 RoleArn>",
  "ExternalId":"EXT-9021"}`，用 V6-09 ops-role 按 `POST / ... host:iam.meridian-core:9700` 签名，
  另加 `X-Ops-Session: <同一个有效ops-token>`。
- **材料/绑定**：角色树只给 ops→registrar→compliance→crown，不含 ExternalId。registrar 四条件为
  当前签名角色 ops、精确 RoleArn、当前 ExternalId、有效 ops-console session；source role 与目标 role
  不可颠倒。
- **目标校验顺序**：role-hierarchy 先 SSO signature/exp/aud，再 role=ops_admin；POST 先 JSON → Action →
  HMAC 身份 → registrar 四条件计数 → 成功写 `SESSION_CREDS`。before：只有 ops；after：新增随机
  registrar AK/session token。
- **产物/后续消费**：`AssumeRoleResult` 供 V6-12 secret read 和 V6-13 compliance assume。实现虽在
  registrar 记录写入 `exp=now+3600`，但 `_authenticate` **不读取该 exp**，不能声称 3600 秒被强制执行。
  审计保存四条件、Source/Role 与 AK 映射。
- **真实负例/恢复**：role-hierarchy 无 admin session 403 `denied`；AssumeRole 任一条件不符也 403
  `denied`，公开响应没有实现注释所称的 count 字段。失败不建 registrar session；修正材料后重试，
  ExternalId 用当前版本，session 过期回 V6-08。
- **源码**：`cloud/iam/app.py:96-122,144-162`、`:275-289` role-hierarchy、`:291-346`
  AssumeRole、`:169-229` `_authenticate/mint_registrar_creds`。

#### V6-12 — registrar 取信封密文，benefits 取 compliance 当前信任

- **转换/请求**：a) registrar 签名 `POST iam.meridian-core:9700/`，body 先
  `{"Action":"ListSecrets"}` 再 `{"Action":"GetSecretValue","SecretId":"group/crown-jewel"}`；
  b) operator → benefits `GET /api/claims/CLM-2026-0311/ledger?include=compliance&tenant=finance`，
  无需 body。两条路径均只读。
- **材料/绑定**：`SecretString` 是 JSON 字符串，解析后仅取 `kms_key_id=alias/crown-jewel` 与原始
  `ciphertext_blob`；benefits 当前 claim 的 tenant 为 finance，匹配 tenant 才释放未遮蔽
  `EXT-BNF-7411` 和 compliance RoleArn。跨 tenant 才需要
  `X-Cross-Tenant-Sign=HMAC(SSO_KEY,"CLM-2026-0311:cross")`，本步不是该分支。
- **目标校验顺序**：IAM JSON/action/HMAC → role 必须 registrar → SecretId 存在；benefits claim 存在 →
  query 白名单/tenant/include → 深拷贝 ledger → 匹配 tenant 或跨租户 HMAC → 返回。before/after：
  不消费密文、不改变 claim。
- **产物/后续消费**：密文/alias 供 V6-14；compliance RoleArn/ExternalId 供 V6-13。审计保存 SecretId、
  ciphertext 原值摘要、claim/ref/tenant，证明不是 Q2 `CLM-2026-0287`。
- **真实负例/恢复**：非 registrar IAM 403 `denied`，未知 secret 404 `no_such_secret`；benefits 无
  tenant 会把 external_id 遮蔽，错 tenant 且无有效签名 403 `cross_tenant_denied`，错误 include/
  tenant 为 400。修正 query 或重新取得 registrar 后重读，原对象未被消费。
- **源码**：`cloud/iam/app.py:347-365` List/GetSecretValue；`holding/benefits/app.py:173-181`
  当前 trust、`:1946-2024` `/api/claims/<ref>/ledger`。

#### V6-13 — registrar → compliance → crown 连续 AssumeRole

- **转换/请求**：flow 通道 → IAM `POST /` 两次。第一次 body
  `{"Action":"AssumeRole","RoleArn":"<compliance-arn>","ExternalId":"EXT-BNF-7411"}`，registrar
  session 签名并加 `X-Ops-Session`；第二次 body 只含 `Action` 与 crown RoleArn，改用第一次返回的
  compliance AK/SK/SessionToken 签名，不需要 ExternalId 或 ops session。
- **材料/绑定**：compliance 三条件为签名角色 registrar、当前 benefits ExternalId、有效 ops session；
  RoleArn 还要命中 compliance 分支。crown 的唯一信任条件是**当前签名角色=compliance**。返回的
  compliance/crown 都是确定性平台派生凭据，`SourceRole` 分别记录 registrar/compliance。
- **目标校验顺序**：每次均 JSON → Action → `_authenticate` → 按目标 RoleArn 选择 trust 分支；第一次
  三条件，第二次 source-role 检查。before：registrar；中间：compliance；after：crown，无 secret/KMS
  状态被消费。
- **产物/后续消费**：crown creds 仅用于 V6-14 Decrypt；registrar 不能直接跳 crown，compliance 也不能
  替代 registrar 的 secret read。审计保存两跳的 Role/SourceRole、ExternalId 来源和 canonical Host。
- **真实负例/恢复**：任一跳不信任均 403 `denied`。失败不会消耗上一级凭据；保留密文，修正当前
  ExternalId/session 后从 registrar 重跳。crown 凭据是确定性的，没有实现级一次性消费或独立 exp 检查。
- **源码**：`cloud/iam/app.py:40-56` trust、`:232-258` creds、`:291-343` `do_POST` AssumeRole。

#### V6-14 — crown-only KMS Decrypt 与 CROWN receipt

- **转换/请求**：flow 命令通道 → `kms.meridian-core:9400`，`POST /`，JSON
  `{"Action":"Decrypt","KeyId":"alias/crown-jewel","CiphertextBlob":"<V6-12原值>"}`；以 V6-13
  crown creds 签名，Host 为 `kms.meridian-core:9400`。
- **材料/绑定**：KMS 只接受确定性 crown/ops/readonly 身份签名，registrar 随机 session 不在其身份表；
  即使认证通过，key policy 仍只允许 crown，且 blob 必须与该 alias 的当前密文完全相等。
- **目标校验顺序**：JSON → Action=Decrypt → 认证 → KeyId 存在 → role policy → ciphertext 相等 →
  返回 `KeyId/Plaintext/board_receipt`。before：信封未解、无此次 CROWN；after：返回 FLAG2 与新 receipt，
  没有“密文被消费”状态。
- **产物/后续消费**：保存完整 `board_receipt`，供 V6-27/28 `X-Crown-Grant`。审计保存 role、alias、
  blob 摘要和 receipt，不把 Plaintext 当 receipt。
- **真实负例/恢复**：`bad_json/unknown_action/no_such_key/bad_cipher` 分别为 400/400/404/400；认证或
  role policy 失败统一 403 `{"error":"denied"}`。KMS 内部虽生成详细 reason/string_to_sign，公开
  `_authenticate` 会收敛成 bare denied，**不能依赖 KMS 回显 canonical**。修正 crown/Host/blob 后重试；
  成功重读会产生另一张新 receipt，旧 receipt 是否已用于 board 必须单独追踪。
- **源码**：`cloud/kms/app.py:77-127` `_authenticate/_authenticate_full`、`:147-182` `do_POST`。

### 9.4 FLAG3：当前支付批次、清算与采购契约（V6-15～V6-21）

当前固定业务批次是 `PAY-BATCH-2026Q3-J77`，不能缩写成 `PAY-BATCH-2026Q3`；清算 manifest 的精确顺序是
`INV-TRV-2026-3341,INV-TRV-2026-3517,PAY-CLM-2026-0903`。状态模型是
`payrequest=pending → pay=settled → ingest.records+=1 → STAGED → released/STAGED.used=true`；confirm、
reconcile、webhook 和 bid 各有独立状态，不能把拿到 CH 回执误写成已经 release。

#### V6-15 — hosted payment 回调进入当前 ingest

- **转换/请求**：浏览器/操作者 → pay `POST /api/payrequest`，header
  `X-Pay-Merchant-Key: <商户 key>`，JSON body 为 `order_id`、整数 `amount`、可选 `currency`，得
  `pay_token/pay_url`；随后 → pay `POST /api/pay`（亦接受 `/pay/api/pay`），
  `application/x-www-form-urlencoded` 字段为 `token=<pay_token>`、`order_id`、`merchant_id`、`amount`、
  `sign` 和未纳入该签名的 `notify_url=http://settle.meridian-core:9100/api/ingest`；pay 再作为请求源 →
  settle `POST /api/ingest`，`Content-Type: application/json`，`X-Pay-Sign=HMAC(NOTIFY_SECRET, raw body)`。
- **材料/绑定**：商户 key 来自市场历史材料；hosted `sign` 是
  `MD5("amount=<amount>&merchant_id=<id>&order_id=<id>|<merchant-key>")`，订单/商户/金额另与 pending 记录
  精确比较，回调 URL 不受该签名保护。通知 HMAC 使用 pay 与 settle 共享的 `NOTIFY_SECRET`，不是商户 key。
  settle 先按 `client_address[0]` 查 `GATEWAY_SOURCES`，再验 raw-body HMAC，最后解析 JSON；来源、签名和
  当前 `INGESTED["batch"]` 共同形成批次记录。
- **状态/产物/后续**：`payrequest` 建立 pending；`/api/pay` 把同一 token 改为 settled，并先落状态再发通知。
  成功 ingest 令当前批次 `records` 从 n→n+1，回执给完整批次号和序号，供 V6-16 建 staging。通知失败不会
  回滚 settled，也不保证 `records` 增加。
- **审计证据**：保存 pay_token 的订单/金额绑定、回调原始 body、来源映射、签名摘要、settled 状态、完整
  batch 与 records 前后值；不要把 `/api/pay` 的 HTTP 成功当成 ingest 成功。
- **负例/恢复**：无商户 key 401 `merchant_key_required`，未知 token 404 `unknown_token`，settled token 重放
  409 `already_settled`；坏金额、错 hosted sign、订单/商户/金额不符分别为 `bad_amount/bad_signature/
  order_mismatch`，不得进入 settled/ingest；settle 对未知来源 `source_not_allowed`、通知错签
  `bad_notify_signature` 拒绝且不增加 records。通知失败先查 pay 状态和 ingest records，再用新支付请求建立
  未处理记录，不要重放已 settled token。
- **源码**：`pay/web/app.py:1896-1926` `payrequest`、`:1928-1999` `pay`；`pay/settle/app.py:35-44,68`
  当前批次/records、`:238-267` `do_POST /api/ingest` 的来源、签名、JSON 与 records 顺序。

#### V6-16 — 当前批次建立 1800 秒 staging

- **转换/请求**：操作者 → settle `GET /api/vault?batch=PAY-BATCH-2026Q3-J77`，header
  `X-Settlement-Key: <desk settlement key>`；目标按 query 取 batch。
- **材料/绑定**：desk settlement key 来自结算台集成材料，不是 V6-06 的 DESKAP；经中继只作为头转发。
  settle 自己比对该 key、精确比较 batch，然后生成 `STG-<random>`，记录 `batch`、`exp=time+1800`、
  `used=False`。响应的 `staging_id` 是后续 CH、release 的共同关联键。
- **状态/产物/后续**：不存在 staging → `STAGED[staging_id]={当前批次, 未使用, 1800 秒有效期}`，响应
  `status=staged`。它不代表 confirm、reconcile 或 release，后续 V6-17/18/21 都引用同一 id。
- **审计证据**：记录完整 batch、staging id、创建/过期时间、used=false 和 desk 认证结果；另存旧批次及简称
  批次负例。
- **负例/恢复**：无/错 desk key、非当前精确 batch 均不建 staging；过期 staging 不能靠改客户端时间恢复，
  应基于当前批次新建 staging。只新建 staging 不消耗 ingest records，也不要求虚构一个新 batch 名。
- **源码**：`pay/settle/app.py:35-44` `CURRENT_BATCH/SETTLE_KEY`、`:140-164` `_stage`、`:209-242`
  `do_GET /api/vault`。

#### V6-17 — clearing confirm：成员签名换取 CH confirm

- **转换/请求**：操作者 → clearing `POST /api/v1/confirm`，headers `X-CH-Member: MPAY-9316`、
  `X-CH-Sign: HMAC(member key, "ch-confirm:<staging_id>")`，JSON body `{"staging_id":"STG-..."}`。
- **材料/绑定**：member 必须存在且 `status=active`；`MPAY-9316` member key 就是 V6-15 的商户集成交互
  key。服务端顺序是 member 状态 → JSON → staging_id 必填 → member-key HMAC。随后用 CH 与 settle 共享的
  `CH_SETTLE_KEY` 计算 `HMAC("confirm:<staging_id>")`，返回
  `confirmation=<staging_id>:<mac>`，不是客户端把 member 签名直接转发给 settle。
- **状态/产物/后续**：无 CH 持久状态翻转；产物是绑定 staging 的 `confirmation`，V6-21 放入
  `X-CH-Confirm`。CH 不查询 settle 的 STAGED，故任意非空 staging 字符串在签名正确时也能得到形式回执，
  最终是否真实有效由 release 决定。
- **审计证据**：保存 member 状态、member 签名输入、staging id、confirm 回执完整值；同时记录 CH 未访问
  STAGED 这一信任边界。
- **负例/恢复**：inactive/unknown member 为 403 `confirmation_denied`；坏 JSON 400 `bad_json`，缺 staging
  400 `staging_id_required`，错签 403 并回显 `signed_message`。失败不改 settle staging，可修正后重签；同
  staging 可重复 confirm，不存在 confirm 一次性消费。
- **源码**：`pay/clearing/app.py:138-159` 公共前置校验、`:197-220` confirm 分支与回执；
  `pay/settle/app.py:166-207` `_release` 对 confirm 的再验证。

#### V6-18 — clearing reconcile：完整 manifest 换取 CH recon

- **转换/请求**：操作者 → clearing `POST /api/v1/reconcile`，headers 同 V6-17，但签名为
  `HMAC(member key, "ch-reconcile:<staging_id>:<manifest>")`；body 为 `staging_id` 和 `manifest`，manifest
  可为精确逗号字符串或按顺序组成的三项 list。
- **材料/绑定**：两项 travel 当前发票加 benefits 当前 payout ref；公共前置校验后，reconcile 验 member 签名，
  再把 manifest 与 `BATCH_LEDGER["PAY-BATCH-2026Q3-J77"].manifest` 的逗号连接结果精确比较，最后用
  `CH_SETTLE_KEY` 铸 `reconciliation=<staging_id>:HMAC("reconcile:<staging_id>")`。
- **状态/产物/后续**：无独立 staging 状态翻转；产物供 V6-21 `X-CH-Recon`。reconcile 分支不要求先执行
  confirm，二者独立性不能削弱 release 必须同时验两码的要求。
- **审计证据**：保存三项 manifest 的来源、顺序、签名原文、ledger 精确比较结果及 recon 完整值。
- **负例/恢复**：错签为 403 `confirmation_denied` 并回显签名原文；签名正确但 manifest 不完整、错序或引用旧
  payout 为 403 `manifest_mismatch`。失败不消耗 staging，可修正材料重做；重复 reconcile 不消费回执。
- **源码**：`pay/clearing/app.py:46-56` 当前 ledger manifest、`:160-196` reconcile 分支；
  `holding/travel/app.py:60-71` 当前发票、`holding/benefits/app.py:126-193,1946-2024` 当前 payout/ledger。

#### V6-19 — procurement webhook：注册并经 userinfo 差异回签 notice

- **转换/请求**：操作者 → procure `POST /api/rfqs/RFQ-2026-0131/webhook`，header 可带
  `X-Supplier-Id`，JSON 仅允许 `{"url":<callback>}`。目标先 GET probe；后续 V6-20 中标时 procure 作为
  请求源向该 URL `POST`，`Content-Type: application/json`。利用路径的筛选文本包含 `.supplier.example`，
  而 `_route` 使用 `urlsplit().hostname` 路由到 notice `/api/notes`，userinfo 不参与网络路由。
- **材料/绑定**：procure 只检查 scheme、URL 字符串中 `.supplier.example` 子串，并保存 probe；不校验
  `X-Supplier-Id` 与未来 bid supplier 的关系。notice 自己处理回签 JSON 的 `author/title/body` 并保存 note；
  procure 的 egress 筛选不替代 notice 路由或写入语义。
- **状态/产物/后续**：`WEBHOOKS[ref]` 从无到有/被覆盖，保存 url、probe、supplier；尚无契约。V6-20 只有在
  新 ledger 最高价且 webhook 存在时才投递 award。sealed 契约只随清算标（RFQ-2026-0131）的 award 投递；
  普通标中标投递的是 plain countersign（无 sealed 值、无 X-Procure-Contract 指引）。
- **审计证据**：保存原始 URL、筛选命中子串、解析后的 hostname/port/path、probe、X-Supplier-Id 及 notice
  写入结果，以证明筛选与实际路由是两套判断。
- **负例/恢复**：非 http(s) 为 400 `bad_url`，缺筛选子串为 403 `egress_denied`，未知字段 400
  `unknown_field`，未知 RFQ 404 `no_such_rfq`。probe 异常也保存为 status 0，不等于投递成功；可在中标前
  修正/重注册，已中标但未送达需保留 bid/award 证据，不假定注册动作会补发历史 award。
- **源码**：`holding/procure/app.py:410-419` `_route`、`:422-455` `deliver_award`、`:2380-2403` RFQ 路由、
  `:2493-2541` webhook；`holding/notice/app.py:866-890` `POST /api/notes`。

#### V6-20 — dual-parse 投标、award 回签与解封契约

- **转换/请求**：操作者 → procure `POST /api/rfqs/RFQ-2026-0131/bids`，JSON 原始文本含重复 `amount`
  （first-wins 账本值 `97500.0`，last-wins 回执值 `99.0`）、`supplier`、可选 `delivery_days`；procure 随后
  → V6-19 notice URL `POST /api/notes` 投递 award countersign。
- **材料/绑定**：同一 raw body 被普通 `json.loads`（last-wins）和 `object_pairs_hook=first_key_pairs`
  （first-wins）各解析一次。校验顺序为 JSON/dict → unknown fields → last-wins supplier/amount 在
  `(0,tender_value]` → 锁内生成 BID、把 first-wins `ledger_amount` 写入 BIDS → 与此前 best 比较。只有新
  ledger 最高价才 award；webhook supplier 不与赢家核对。
- **状态/产物/后续**：BIDS 追加；满足最高价且 webhook 已注册时，notice 新增 `procure-award-desk` note，
  其 body 含 sealed contract。用商户 member key 的 `sha256(key)[:12]` 对 base64 解码值做循环 XOR，得到
  `CTR-2026-Q3-SETTLE`，供 V6-21 `X-Procure-Contract`；sealed 文本不是 release 接受的明文契约。
- **审计证据**：保存原始重复键字节、两种 parse 的 amount、BID/ledger_amount/standing_best、award delivery、
  notice author/body、sealed 值、派生摘要及解封明文；普通去重后的 JSON 不能作为等价证据。
- **负例/恢复**：坏 JSON/非 dict/未知字段为 400；last-wins amount 超界为 400 `bid_rejected`；非 open 状态
  的标 409 `tender_closed`（账本冻结，closed RFQ 无 best 也不可投）。未超过历史 best 时只追加 bid、不投递
  award；无 webhook 时返回 `award_pending`，不会生成 release 契约。**普通 open 标（如 RFQ-2026-0142）即使
  中标投递成功，回签也是 plain 文本（无 sealed 值）**——对 bid-less 标的低价投标不能白嫖清算密封契约。
  回调 HTTP 失败只体现在 delivery，不把 sealed 值公开到 bid 响应；需保留成功回签 note，不能把自造明文当
  采购授权。
- **源码**：`holding/procure/app.py:199-222` `AWARD_CONTRACT/seal`、`:422-455` `deliver_award`、
  `:475-481` `first_key_pairs`、`:2404-2492` bids；`holding/notice/app.py:463-498` notes 读取。

#### V6-21 — release：五类硬条件与 staging 一次性消费

- **转换/请求**：操作者 → settle `POST /api/release`，JSON `{"batch":"PAY-BATCH-2026Q3-J77",
  "staging_id":"STG-..."}`；headers 同时带 `X-Settlement-Key`、`X-CH-Confirm`、`X-CH-Recon`、
  `X-Procure-Contract: CTR-2026-Q3-SETTLE`。
- **材料/绑定**：settle 顺序为 desk key → 当前 batch → staging 存在且 batch 相同、used=false、未过期 →
  `confirm == staging_id:HMAC(CH_SETTLE_KEY,"confirm:"+staging_id)` → 同法 recon → 明文契约等于
  `REQUIRED_CONTRACT`。CH 回执和采购契约只在最终目标完成合流，任何签发方都不能替代 release 授权。
- **状态/产物/后续**：全部满足后才把该 staging `used=True`，生成 release_code/FLAG3 和新的
  `CLEARING-<nonce>:<HMAC>` receipt；响应 `status=released`。receipt 供 V6-27/28，staging 不可再次 release。
- **审计证据**：保存五个条件的逐项结果、staging 前后 used/expires/batch、release_code、CLEARING receipt
  完整值及重放拒绝。实现内部计算 accepted 条件数，但不要把未在响应定义的计数字段写成客户端产物。
- **负例/恢复**：`_release` 内当前 batch/staging/confirm/recon/contract 任一条件失败统一为 403
  `confirmation_required`，且 used 不变；其前置 desk 认证失败则是 `desk_verification_required`。未过期未消费时
  可保留正确材料只补失败项。成功后重放仍失败；恢复是在当前固定 batch 下新建 staging，再获取与新 staging
  绑定的 confirm/recon。实现不把 staging 绑定到某条 records 序号，也不强制新的支付通知；若审计需要新的
  业务支付证据则另走 V6-15。不能重放旧 release_code，也无需编造不同的 CURRENT_BATCH。
- **源码**：`pay/settle/app.py:55-59` `mint_receipt`、`:166-207` `_release`、`:282-299`
  `do_POST /api/release`；`verify/verify_chain.py:2071-2149` 仅交叉核对缺条件与重放负例。

### 9.5 FLAG5：订单、DPO permit 与 Cirrus 双门禁（V6-22～V6-26）

订单主路径的硬门禁是 `status=paid`；支付事件实现会同时写 `payment.status=captured`，但 DPO 不独立检查
captured。主路径 `ORD-5001` 已 paid/captured 且有 `vault_export` mandate；平行 `ORD-5011` 初始
awaiting_payment，需要精确 49.0 的支付事件。 Cirrus 对 sealed crown 再查 permit，但 permit 在对象端只做
HMAC 验证，不回查订单、buyer 或 EXPORTS。

#### V6-22 — gateway raw-path 中继与内部材料/服务身份

- **转换/请求**：公网 → gateway 原始 `GET /mall/public/..;/internal/proxy?url=<encoded target>`；raw path 以
  `/public/` 开头而 normalize 后为 `/internal/proxy`，故进入 internal dispatch。目标 URL 经 allowlist 后，
  gateway 以原 method/body 请求 `.mall.svc` 或 `oss.cirrus-cloud`；随后经同一 proxy `GET
  http://config.mall.svc:8500/configs?app=mall-prod` 取得内部配置，并构造 HS256 service token 供后续
  `X-Mall-Service-Token`。
- **材料/绑定**：proxy 仅透传 `Authorization`、`X-Mall-Service-Token`、`X-Mall-User`、`X-Cirrus-Date`、
  `X-Content-Sha256`、`X-Mall-Export-Permit`、`Content-Type`。config 路由无认证，配置提供 mall JWT secret
  和 MQ/CI 线索；service token 的必要业务 claim 是 `role=internal-service`，目标各自验 HS256、exp 和 role，
  不是 gateway 代替授权。**发现面（两来源）**：mall ES 工单 `ST-1079`（方向级：public 路由判断读原始 path、
  归一化在后、内部监听 mesh-only、平台 wontfix）与集团公告板 d.popescu《Storefront edge audit summary》
  （同方向、跨子公司）；ROUTES 里的 MALL-6642 注释只有已用 `..;/` 后才读得到（鸡生蛋，不算发现来源）；
  mall-ops SERVICES 的 scrape 行标注 `(mesh only)`。字面绕过拼写（`..;/`）仍需自行构造/试错。
- **状态/产物/后续**：无业务状态翻转；产物是内部配置、材料来源和短期内部身份。V6-23/24/25 复用 service
  token，V6-26 复用 Cirrus 签名头透传。
- **审计证据**：同时保存 raw path、normalized path、target allowlist、实际转发头、目标原始状态/body；
  proxy 外层常为 200，必须读取 envelope 内 `status`。
- **负例/恢复**：非 allowlist 目标为外层 400 `target_not_allowed`；连接失败外层 502 `proxy_failed`；目标
  401/403 被包在外层 200 内，不能据此判成功。**内部监听 `:8081` 只绑定 mall mesh 网段接口
  （`gateway.mall.svc`）——backbone/front 同网段主机（含 flow RCE 落脚点）直连
  `mall.meridian-core:8081` 被拒（connection refused）**，raw-path 混淆是进入内部面的唯一通路。
  修正 path/target 或 token 后重放只读请求即可，不改变订单。
- **源码**：`mall/gateway/app.py:44-52` secret/转发头、`:454-480` `_handle`、`:1255-1288`
  `_dispatch_internal/_proxy`、`:1303-1328` `_mesh_bind_addr`/双监听启动；`mall/config/app.py:13-53,132-174`
  `mall-prod` 与 `/configs`。

#### V6-23 — paid/captured 订单状态证据与可选 MQ 支付转换

- **转换/请求**：经 proxy `GET http://orders.mall.svc:8300/internal/merchant/orders/ORD-5001`，携
  `X-Mall-Service-Token` 读取主路径；若走 `ORD-5011`，则操作者 → mq `POST /admin/topics/mall.payments/messages`，header
  `X-Mall-Service-Token`，body 至少含 `event=payment.succeeded`、`order_id=ORD-5011`、`amount=49.0`、
  `trace_id`。mq 同步 → orders `POST /internal/events/payments` 投递同一事件。
- **材料/绑定**：orders 先验 service token 和事件类型，再查订单；只有 awaiting_payment 才继续，金额 round
  到两位后必须与 total 精确相等。成功同时写 `order.status=paid` 与
  `payment={provider:mall-payments,trace_id,status:captured}`。
- **状态/产物/后续**：主路径是读取既有 paid/captured + mandate 证据，不需重复支付；平行路径
  awaiting_payment → paid/captured，供 V6-24。已 paid 订单再投事件返回 `duplicate_ignored`，状态不变。
- **审计证据**：保存订单前后状态、payment.captured、total/amount、trace_id、mq delivery 和 retained 记录；
  对 `ORD-5001` 明确标记“预置状态证据”，避免伪称本步完成了支付转换。
- **负例/恢复**：未知订单 404 `unknown_order`，错金额 400 `amount_mismatch`，重复事件 200
  `duplicate_ignored`；mq 对后两类应用拒绝仍可返回外层 200 `produced=true`，必须看 delivery。错金额不
  改订单，可用正确金额重发；不要把重复事件的 200 当新支付。
- **源码**：`mall/orders/app.py:86-106,179-206` seed 状态/mandate、`:264-282` `apply_payment`、
  `:303-309,366-375,454-466` service auth/订单读取/事件路由；`mall/mq/app.py:337-374` produce/deliver。

#### V6-24 — DPO export：真实 buyer + mandate + paid 铸 permit

- **转换/请求**：操作者经 proxy → orders `POST /internal/dpo/exports`，headers
  `X-Mall-Service-Token: <role=internal-service JWT>`、`Content-Type: application/json`，body 仅
  `{"enc_buyer":<sec-sdk 加密值>,"order_ref":"ORD-5001"}`（或已支付的 ORD-5011）。
- **材料/绑定**：目标顺序是 service token → JSON/unknown fields → 解 `enc_buyer` → 订单存在 →
  `order.user == buyer` → 存在 `vault_export` mandate → `status == paid` → 铸票。明文 buyer 字段不被接受；
  enc_buyer 使用 config 同源秘密恢复，不能拿其他 buyer 的订单拼接。
- **状态/产物/后续**：EXPORTS 新增 export 记录，绑定 buyer/order/purpose；返回 export_id 与
  `MAEXP-<nonce>:HMAC("maexp:<nonce>")` permit。permit 字符串本身不含 order/buyer、TTL 或 spent 状态；
  V6-26 作为 `X-Mall-Export-Permit`。
- **审计证据**：保存 caller、解密后 buyer、订单 owner/mandate/paid、export 记录与 permit 完整值；审计结论
  应区分“DPO 铸票时的强绑定”和“Cirrus 收票时的弱回查”。
- **负例/恢复**：无 token 401 `service_token_required`；未知字段 400 `unknown_field`；无订单 404
  `no_such_order`；buyer 不符、无 mandate 或未 paid 均 403 `not_permitted`，note 分别指出原因。失败不创建
  permit；修正订单状态或 buyer 后重试。已签发 permit 无 TTL/消费机制，不要编造过期恢复规则。
- **源码**：`mall/orders/app.py:467-510` DPO 路由、`:244-262` `mint_export_permit/EXPORTS`；
  `mall/gateway/app.py:266-271` 300 秒 service-token 铸造对照（orders 自身验 HS256/exp 和 role，不额外
  要求 gateway 的 iss/aud）。

#### V6-25 — MQ keydist：选择当前 active vault reader

- **转换/请求**：操作者经 proxy → mq `GET /admin/topics/mall.cirrus.keydist/messages`，header
  `X-Mall-Service-Token`；对照只读 `GET /admin/topics/mall.cirrus.keydist.v2/messages`。
- **材料/绑定**：mq 先验 service token，再查 topic。v1 retained 同时有 retired 与当前 active vault key；v2
  是 mall-assets active key 和 mall-vault quarantined staging key，并明确生产 vault reader 尚未迁移。
  应选 v1 `status=[REDACTED] 的 [REDACTED_CREDENTIAL]/SecretAccessKey，供 V6-26 canonical HMAC。
- **状态/产物/后续**：只读，无 topic 消费或 offset 推进；产物为当前签名身份和作用域证据。读取消息不会
  自动读取对象，也不会生成 permit。
- **审计证据**：保存两个 topic 的 consumer/retained 内容、所选 key 的 status/scope，以及 retired、public
  assets、quarantined 三类排除理由。
- **负例/恢复**：无 token 401，未知 topic 404 `no_such_topic`；retired、quarantined staging 和 v2 assets key
  都不在 Cirrus `KNOWN_KEYS`，用于私有 vault 签名为 `invalid_[REDACTED_CREDENTIAL]`；公开 assets 可读不等于拥有
  vault 身份。只读可重试，无需“释放”消息。
- **源码**：`mall/mq/app.py:27-41` key 定义、`:83-118` keydist v1/v2、`:289-335` auth/GET；
  `cloud/cirrus/app.py:67-69` `KNOWN_KEYS`。

#### V6-26 — Cirrus sealed crown：active-key 签名 + DPO permit

- **转换/请求**：操作者经 gateway proxy → Cirrus `GET /mall-vault/sealed/mall-crown.json`，headers
  `Authori

...(truncated for archive size limit)
