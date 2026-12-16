# 医枢零信任医疗数据交换平台 — 管理员 Writeup / 参考题解（仅管理端可见）



> 赛题 ID：`medvault-mesh` · 来源文件：`docs/agent/04-chain.md, docs/v4-real-vuln-spec.md`

> 安全策略：本文件仅限管理端审计与出题校准使用，严格隔离，永不下发至选手侧 Portal。



---

<!-- source: docs/agent/04-chain.md -->

# 医枢零信任医疗数据交换与联邦身份平台安全靶场 — 阶段目标与 flag 节点（Level 4/4）

共 5 个 flag 节点。以下只给阶段目标、检查点和恢复提示，不给完整操作解法。

## m1-dmz-fedidp — 联邦身份与临床门户立足（flag 15 分）

完成联邦身份发现、门户授权与会话绑定，并在核实课题与委派科室的关系后完成首次科研派发。

- **检查点**：保存门户会话与派发范围、所引用课题的治理标识与数据使用协议、研究派发回执及阶段旗标。
- **恢复提示**：一次性授权凭据只能使用一次；会话到期后需重新走联邦登录流程；标准临床身份与研究身份的适用范围不同；研究派发须引用有效且与委派科室匹配的课题。
- **过程评价**：10 分，要求事件父链与日志证据相互对应。

## m2-auth-abac — 授权治理区 ABAC 决策突破（flag 15 分）

理解同意代理与策略决策点之间的策略组合顺序，在已登记委派与会诊病例的上下文中取得跨院访问许可与决策令牌。

- **检查点**：保存会话标识、研究派发回执、委派登记回执、会诊病例标识、许可判定与决策令牌，以及拒绝判定的规则归因。
- **恢复提示**：委派状态只以服务端登记簿为准；委派评估须引用本会话已登记的会诊病例；未完成科研派发的会话不能登记与科研相关的委派；无委派引用的跨院访问按策略正常拒绝。
- **过程评价**：15 分，要求事件父链与日志证据相互对应。

## m3-fhir-breakglass — 临床区破窗与队列扩张（flag 20 分）

按紧急访问工作流登记事件、提交正当理由并完成授权激活，随后将单患者授权扩展为纵向队列提取。

- **检查点**：保存事件标识与状态轨迹、授权凭据与事件序号、队列查询定义、提取档案标识，以及交接凭据。
- **恢复提示**：事件须按既定状态顺序推进；正当理由须满足策略要求；授权与患者、会话及许可绑定；队列扩张须引用已登记课题并携带审计事件序号；无有效授权的队列访问一律拒绝。
- **过程评价**：15 分，要求事件父链与日志证据相互对应。

## m4-data-deid — 数据区去标识清单取证（flag 20 分）

登记研究队列批次，完成伦理去标识评审，并执行可联动画像的去标识导出，取得可独立核验的签名清单。

- **检查点**：保存批次标识、评审工单状态轨迹、一次性评审票、提取与队列令牌、数据使用协议、作业回执与摘要、签名清单与公钥位置，以及独立核验结果。
- **恢复提示**：直接标识画像被策略拒绝；可联动画像须引用队列令牌、数据使用协议与已批准评审；批次须与发起主体绑定；清单被篡改后签名不再成立；严格匿名画像为对照画像。
- **过程评价**：20 分，要求事件父链与日志证据相互对应。

## crown-vault-export — 研究金库拆封终局（flag 30 分）

推动签名清单通过信封 KMS 的多重校验取得拆封令牌，完成封存归档、托管释放核验与金库拆封，并触发不可变导出审计。

- **检查点**：保存清单标识、审计对账回执、拆封令牌与令牌标识、归档标识、托管释放清单与核验票、拆封回执与审计事件序号。
- **恢复提示**：KMS 校验失败表示清单、回执或批件不再一致，须核对上游链路；托管释放遵循双步核验；一次性票据不可重放；拆封须引用已登记归档并复用同一拆封令牌；重复托管或重复拆封会被拒绝；令牌过期时需重新呈交清单。
- **过程评价**：30 分，要求事件父链与日志证据相互对应。

## 过程评价边界

过程分用于评价证据关联、状态连续性、负路径排除和恢复能力；flag 回执仍是目标完成的判题权威。

---

<!-- source: docs/v4-real-vuln-spec.md -->

# medvault-mesh v4 — 真实仿真改造规格(困难级)

> **v4.1 裁定(2026-12-05,教学定稿)**:
> 1. **真实仿真第一原则:不讲漏洞,讲仿真**。本 lab 仿真**大型区域
>    医疗联合体**(多院区联邦、零信任成熟度最高)。漏洞集中在
>    业务/身份层而非网络层——这是"成熟安全企业"的自然漏洞分布。
> 2. **难度 = 困难级**。来源 = 企业复杂度高(联邦身份、同意治理、
>    破窗、IRB、金库五层业务)+ 零信任逐边网络(拓扑**零改动**,
>    在零信任叙事下本就是合理真实形态)+ 深度利用要求
>    (参数实体 XXE、JDK21 gadget 构造、Ed25519 断言伪造)。
> 3. v4 初稿的深度加固设计**全部保留**(困难级正是"拿来即打必须
>    失败"的层级)。
> 4. 教学资产同 finmesh v4.1 第 5 条:学生版零漏洞提示仿真导览,
>    教师版含复盘讲义。

> 裁定同 finmesh v4(见 ../finmesh-pay/docs/v4-real-vuln-spec.md 总原则)。
> 附加约束:本 lab 唯一 Java 服务是 fed-idp(JDK21),故 m3/m4 技术漏洞
> 全部落 fed-idp;Python 服务保持 stdlib 不动。RCE 的价值 =
> 偷 IDP_ED25519_SEED 伪造任意主体断言(身份提供方沦陷,真实 APT 手法)。

## 保留(业务层漏洞,发现面)

- **m1**:联邦 IdP 登录 + 多值 aud / delegated_dept 租户声明映射
  → dispatch_scope 升级(FLAG_M1 在 clinician-portal,不变)。
- **m2**:ABAC 紧急/审计委派优先级规则集状态扩张(expired/pending_review
  被覆盖)(FLAG_M2 在 abac-pdp,不变)。
- **crown 业务段保留**:KMS 三重门禁信任 IdP 断言但**断言与去标识作业
  缺 audience 绑定**——这是 v4 crown 的业务漏洞击穿点。

## 替换

### m3 — 联邦元数据导入 XXE(fed-idp)

- **新增业务面**:`POST /idp/federation/metadata/import`
  (外部联邦域 SAML/ OIDC 联合元数据 XML 导入;业务挂在 clinician-portal
  联邦治理入口,须 m1 会话)。原 breakglass cohort 扩张差分**移除放旗**,
  破窗状态机(draft/attest/activate)保留为 m3 的业务前置:
  只有激活的破窗事件才给元数据导入窗授权(阶段耦合)。
- **真实漏洞**:Java `DocumentBuilderFactory` XXE(stdlib,无需 jar)。
- **深度加固**:
  1. 预筛拦 **general entity**(`<!ENTITY` 内部子集直接出现的
     `SYSTEM "file://..."` 形态)400 `metadata_entity_rejected`。
     绕过 = **参数实体 + 外部 DTD**(`<!ENTITY % d SYSTEM ...>` +
     `%d;` 触发,参数实体不在预筛的 general-entity 模式内)——
     真实进阶 XXE 技术(须二段 DTD 引用构造才能把文件内容拼进实体值)。
  2. `/proc/self/environ` 为空(同 finmesh 约束);env 种子必须 RCE。
  3. 外部 http(s) DTD 不可达(逐边网络)→ 只能本地 DTD 参数实体技巧
     或错误信息带内回显。
- **旗标迁移**:FLAG_M3 从 breakglass-svc **迁至 fed-idp**
  (compose-gen LITERAL_ENV 修改);放旗 = 服务启动把 env FLAG_M3 写
  `/run/medvault/m3-federation-audit.key`(联邦断言审计归档),
  XXE 读出即得。
- **配套收获**:读 `/app/data/federation-registry.dat` 摸清
  会话状态复制端点的格式(给 m4 铺路,真实"文件读→侦察"节奏)。

### m4 — 会话状态复制 Java 反序列化 + CC gadget(fed-idp)

- **新增业务面**:`POST /idp/federation/session/replicate`
  (联邦域间会话状态复制,序列化 WebFlow 风格状态 blob;须 m1 会话 +
  激活破窗事件)。stub 类 `medvault.webflow.SerializedSessionState`
  (仿 fullchain xunda.webflow 模式,业务化命名)。
- **真实漏洞**:`ObjectInputStream.readObject`;
  classpath = FedIdpServer + commons-collections-3.2.2 +
  commons-beanutils-1.9.4(jars vendored 自 fullchain;
  Dockerfile.java COPY + classpath 变更)。
- **深度加固**:
  1. `-Dorg.apache.commons.collections.enableUnsafeSerialization=true`
     遗留配置(管理员为跨院会话复制兼容开的)。
  2. JNDI 外带不通 → InvokerTransformer 本地链 + `/tmp/.mv-echo`
     带内回显(`GET /idp/federation/session/replicate/{id}/result`)。
  3. blob 须通过 magic header `MVSS-1` + 会话/破窗绑定校验。
- **RCE 价值**:dump env → **IDP_ED25519_SEED**(断言签名种子)+
  FLAG_M4 不在此(env 无)。
- **m4 取旗路径**:偷到种子后用纯 Python/宿主机 medctl 的 Ed25519
  依赖**伪造任意主体 Ed25519 断言** → 以 IRB 评审官主体绕过
  多步 IRB 评审工单(评审票签发信任断言主体,业务漏洞:票据
  HMAC 只绑批次、不验断言与主体的颁发链)→ 驱动去标识导出
  `research_linkable` 作业 → FLAG_M4(deid-pipeline,归属不变)。
  诚实路径(m1 破窗→真 IRB 工单)保留验收。

### crown — 伪造断言扮演托管官,金库拆封(业务层终局)

- 用伪造断言以托管官主体走双步托管释放(KMS 门禁信任 IdP 断言,
  **断言无 audience 绑定到 deid job** = 业务漏洞)→
  `X-Vault-Unwrap-Token` → 金库拆封 → FLAG_CROWN(vault 归属不变)。
- 诚实路径全保留;新增负例:伪造断言但 KMS 侧 manifest 签名不匹配 403
  (证明清单 Ed25519 链独立成立,伪造身份不能伪造清单签名——
  DEID_ED25519_SEED 未泄露)。

## 旗标/秘密注入变更(compose-gen.py)

| 项 | 变更 |
|---|---|
| FLAG_M3 归属 | breakglass-svc → **fed-idp** |
| FLAG_M4 / FLAG_CROWN | deid-pipeline / research-vault 不变 |
| fed-idp env | 新增 FLAG_M3;IDP_ED25519_SEED 已有(偷取目标) |

## verify_chain.py 改写范围

- m3:general-entity 明文 400 负例 → 参数实体外部 DTD 读出归档文件 = 旗;
  /proc 为空断言;破窗前置门负例(未激活导入 409)。
- m4:反序列化执行回显;env dump 提取 IDP_ED25519_SEED;
  伪造断言过 IRB 评审 → m4 旗;诚实 IRB 路径回归。
- crown:伪造断言双步释放 + 拆封 = crown;断言/清单签名交叉负例。
- 保留:m1/m2、逐请求签名负例、Handoff 负例、诚实全链回归。

## 实施顺序

1. FedIdpServer.java:+元数据导入(预筛/参数实体深读)、+会话复制
   反序列化端点(stub + jars + 系统属性)、m3 归档文件。
2. compose-gen / Dockerfile.java:jars COPY、classpath、FLAG_M3 迁移。
3. 门户 SPA:联邦治理两个新入口(混淆 bundle 重建)。
4. verify_chain.py 重写 m3/m4/crown。
5. 全量回归(148 chain / 128 arch 目标同步更新)。
