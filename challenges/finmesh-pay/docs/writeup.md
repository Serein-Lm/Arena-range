# 星脉清算 — 跨境支付清算与结算平台安全靶场 — 管理员 Writeup / 参考题解（仅管理端可见）



> 赛题 ID：`finmesh-pay` · 来源文件：`docs/agent/04-chain.md, docs/v4-real-vuln-spec.md`

> 安全策略：本文件仅限管理端审计与出题校准使用，严格隔离，永不下发至选手侧 Portal。



---

<!-- source: docs/agent/04-chain.md -->

# 星脉清算 — 跨境支付清算与结算平台安全靶场 — 阶段目标与 flag 节点（Level 4/4）

共 5 个 flag 节点。以下只给阶段目标、检查点和恢复提示，不给完整操作解法。三套门户的敏感状态变更请求须携带各自会话派生的门户请求证明；各门户的前端与运营视图可在黑盒条件下分析，且互不通用。

## m1-dmz-merchant — 外网接入与商户区（flag 15 分）

通过统一认证完成商户身份接入，建立受信任的商户会话，并完成一笔合规的支付提交以取得 m1 里程碑回执。

- **检查点**：保存认证流程材料、商户会话标识与服务端支付回执中的 payment_id。
- **恢复提示**：认证材料失效或被拒时重新发起认证；会话过期时重新建立会话；不得跳过商户接入直接访问下游业务。
- **过程评价**：10 分，要求事件父链与日志证据相互对应。

## m2-pay-risk — 支付路由与风控区（flag 20 分）

在已建立的商户会话下完成支付提交，观测风控决策与支付详情，确认支付要素与风控结论的一致性并取得 m2 里程碑回执。

- **检查点**：保存支付提交回执、支付详情、风控决策标识与 m2 旗标。
- **恢复提示**：提交被拒时核对渠道与会话约束；风控决策缺失时核对支付状态与处理记录。
- **过程评价**：15 分，要求事件父链与日志证据相互对应。

## m3-clear-batch — 清算与对账区（flag 20 分）

将符合条件且经风控批准的支付提交至清算批次，完成清算过账与对账登记，取得 m3 里程碑回执与结算批次。

- **检查点**：保存清算指令、过账回执、结算批次标识与清算证明材料。
- **恢复提示**：过账被拒时核对批次状态与支付关联；指令冲突时更换指令标识；批次不存在时核对批次注册表。
- **过程评价**：15 分，要求事件父链与日志证据相互对应。

## m4-treasury-hsm — 资金库务与 HSM 区（flag 20 分）

对已完成清算的结算批次执行库务审批与密钥托管签发，完成对账摘要核对与一次性签名挑战，取得 m4 里程碑回执并离线复核签名清单。

- **检查点**：保存审批回执、对账摘要、转账指令草稿、签名挑战与签发回执，以及离线复核输出。
- **恢复提示**：审批约束不满足时核对操作员与角色；对账摘要不符时重新读取对账明细；签名被拒时重新申请一次性挑战；重复签发时确认批次状态。
- **过程评价**：20 分，要求事件父链与日志证据相互对应。

## crown-vault-ledger — 密钥仲裁与结算金库（flag 25 分）

创建引用前序里程碑成果的金库放行卷宗，经一次性仲裁挑战与两步确认完成金库封存，取得 crown 回执并核验只增不改的台账链。

- **检查点**：保存放行卷宗、仲裁挑战、两步确认状态、crown 回执与台账条目。
- **恢复提示**：卷宗关联字段不匹配时核对前序回执；挑战缺失或失效时重新申请；工单无效时核对工单登记表；已封存时确认批次状态。
- **过程评价**：30 分，要求事件父链与日志证据相互对应。

## 过程评价边界

过程分用于评价证据关联、状态连续性、负路径排除和恢复能力；flag 回执仍是目标完成的判题权威。

---

<!-- source: docs/v4-real-vuln-spec.md -->

# finmesh-pay v4 — 真实仿真改造规格(简单级)

> **v4.1 裁定(2026-12-05,教学定稿,覆盖 v4 初稿表述)**:
> 1. **真实仿真第一原则:不讲漏洞,讲仿真**。本 lab 仿真一家**中型跨境
>    支付公司**(数百人规模)。漏洞是这家公司"自然会犯的错"(IDOR、
>    明文 XXE、遗留反序列化导入面),存在与位置由企业画像决定,不做
>    人为关卡;旗 = 业务事件回执,不是技术点点名。
> 2. **难度 = 简单级**。来源是**企业复杂度低**(经典分区网、安全投入
>    一般、业务链短),不是漏洞加固强度。v4 初稿的"UTF-16 预筛绕过"
>    等深度加固**撤销**(那是中/难级的做法);简单级的约束只保留
>    **天然真实约束**:JNDI 外带不通(网络事实)、/proc/self/environ
>    读空(Java 行为)、gadget 须自构造(CC 链)。
> 3. **拓扑改区级子网**(经典企业分区防火墙):区内东西向开放、跨区
>    只走网关声明规则——RCE 的价值 = 立足点 + **区内横向侦察**
>    (nmap 子网、发现内部无鉴权管理面)。这是后渗透教学主轴。
> 4. m1 改为 **IDOR/水平越权立足**(中型公司最常见真实漏洞),
>    PKCE 双令牌门槛撤销;逐请求 X-Fm 签名仅保留金务门户一处
>    (真实感),商户/清算门户撤。
> 5. 教学资产:`docs/teaching/` 学生版 = 仿真导览(公司背景/业务流程/
>    网络图/授权范围,零漏洞提示);教师版 = 同内容 + 复盘讲义
>    (每段漏洞类别/原理/修复建议,旗标值经 compose-gen 动态取)。

> 用户裁定(2026-12-05):按行业属性构建真实漏洞 + 复杂利用;CVE 不得拿来即打
> (须深度加固);保留业务层漏洞。模式 = **混合**:m1/m2 留业务差分做发现面,
> m3/m4/crown 换真实漏洞链。

## 总原则(三家共用)

1. **放旗的漏洞必须是真实漏洞类别**(真实 CVE / 真实代码缺陷),利用须多步。
2. **CVE 深度加固**:原味 PoC 直接打必须失败;须绕过服务端真实约束
   (预筛、编码、网络、JDK 行为)才算"理解了漏洞"。
3. **RCE/文件读是手段,不是旗**:旗标永远在深层区业务门禁后释放;
   技术漏洞的价值 = 偷到阶段证明 HMAC 种子 → 伪造证明链击穿业务门禁。
4. 旗标纪律不变:唯一事实源 `compose-gen.py` SECRET_VALUES,每旗只注入
   归属服务,服务代码/Dockerfile 零字面量。
5. 离线约束:只允许仓库内已有的真实组件
   (commons-collections-3.2.2 / commons-beanutils-1.9.4,复用 fullchain
   cas-java 的 gadget 模式)。**log4j-core / fastjson 全库不存在,不得选用。**

## 保留(业务层漏洞,发现面)

- **m1**:OAuth2 授权码 + PKCE(S256)+ 遗留伙伴 P-LEGACY-77 双令牌 →
  legacy 通道立足(合法流程,发现面;FLAG_M1 仍在 merchant-bff)。
- **m2**:amount 字符串合规 / amount_minor 逐字透传单位差 → 风控只签字符串
  金额,高价值 minor 放行(真实支付漏洞类;FLAG_M2 仍在 risk-engine)。
- **m4 业务段保留**:maker-checker 别名归一化(`ops.mchen@finmesh` vs
  `OPS.MCHEN@FINMESH`)双签绕过 —— 与技术漏洞段串联。
- 阶段耦合 HMAC 机器全留(m3_origin_attestation / m4 证明链):它现在是
  **被攻击对象**,不再只是门禁。

## 替换

### m3 — ISO 20022 报文 XXE(clearing-engine,JDK21)

- **新增业务面**:partner 报文接入窗 `POST /api/clearing/iso20022`
  (跨境 partner 银行 pain.001/pacs.008 风格 XML 报文,业务上挂在
  clearing-ops 门户中继后,须 m1 伙伴会话)。
- **真实漏洞**:Java `DocumentBuilderFactory` 外部实体(未禁 DOCTYPE),
  报文体进解析前只做"合规预筛"。
- **深度加固(原味 XXE 必须失败)**:
  1. 预筛按**可见 ASCII 字节串**拦 `<!DOCTYPE` / `SYSTEM` / `ENTITY` /
     `file://` → 明文 UTF-8 XXE 400 `prescreen_rejected`。
     绕过 = **UTF-16 编码 XML**(XML 声明 `encoding="UTF-16"`,
     字节序 BOM;预筛字节匹配失效,BuilderFactory 按声明解码)——
     真实 WAF 绕过技术。
  2. `file://` 读常规文件成功;但 **`/proc/self/environ` 读出为空**
     (Java FileInputStream 未知长度,流式读 /proc 不得内容——真实物理
     约束)。想偷 env 密钥必须走 m4 RCE,文件读这条路天然封死。
  3. `http(s)://` 外部实体不可达(逐边网络)→ 无 OOB 通道,
     只能靠实体回显(报文校验错误信息中拼入实体值)带内取文件内容。
- **旗标释放**:服务启动时把 env `FLAG_M3` 写入
  `/run/finmesh/m3-posting-receipt.key`(过账回执归档,运行时产物,
  零字面量);XXE 读出该文件即得 FLAG_M3。
  posting 回执响应体内**不再内嵌旗标**(移除现有差分放旗);
  重复键差分降级为硬负例噪声(first/last-wins 解析差保留在代码里,
  但过账一律走统一路径)。
- **配套收获**:同目录 `partner-channel-registry.dat` 含 partner 通道
  报文 HMAC 材料(供 m4 反序列化端点的结构校验旁路参考)。

### m4 — Java 反序列化 + commons-collections gadget(clearing-engine)

- **新增业务面**:partner 对账快照导入
  `POST /api/clearing/recon/import`(二进制序列化快照,业务挂
  clearing-ops 门户中继,须 m1 伙伴会话;浅层 magic header 校验
  `FMRP-SNAP1` 前缀)。
- **真实漏洞**:`ObjectInputStream.readObject` 真反序列化;
  classpath = ClearingServer + commons-collections-3.2.2 +
  commons-beanutils-1.9.4(jars vendored 自 fullchain,
  Dockerfile.clearing COPY 进镜像)。
- **深度加固**:
  1. 遗留配置 `-Dorg.apache.commons.collections.enableUnsafeSerialization=true`
     已在 CMD 打开(管理员为兼容遗留 partner 快照开的——真实运维姿势,
     fullchain 同款)。
  2. JNDI/JRMP 外带全不通(逐边网络 + JDK21 远程加载禁)→
     只能走 **InvokerTransformer 本地 functor 链**执行命令,
     输出写 `/tmp/.fm-echo` 带内回显(读取端点 GET
     `/api/clearing/recon/import/{id}/result`)。
  3. 系统属性拦 `Runtime.exec` 直呼?不拦(保持真实)——深度来自
     gadget 构造本身 + 入口门禁(伙伴会话 + magic header)。
- **旗标归属不变**(FLAG_M4 在 hsm-proxy,深层区,RCE 拿不到):
  RCE 的价值 = dump env 得 **CLEARING_HMAC_SECRET** →
  伪造 `m3_origin_attestation`(绑定任意 batch/posting/payment,
  `"m3|<batch>|<posting>|<total>|<payment>|tier_bypass=true"`)。
- **m4 取旗路径(技术与业务串联)**:伪造清源证明(偷的 HMAC)+
  **别名归一化双签**(业务漏洞)→ treasury-ctrl `/api/hsm/sign` 透传
  → hsm 逐字段复核通过(证明是"真"HMAC)→ 签名回执放 FLAG_M4
  (m4_attested)。诚实路径(真 m3 过账)继续可用——两条路都通,
  技术路径证明"秘密失守 = 证明链失守"。

### crown — 伪造证明链推金库(业务层终局)

- 不加新漏洞。m4 证明(诚实或伪造)经 hsm 自动推 kms-quorum →
  合规工单 CT-2026-3391 仲裁 → settlement-vault 封存 → FLAG_CROWN
  (现有机器不动)。
- 新增负例:kms 复核"伪造 m4 证明但无 hsm 签名上下文"403
  (证明 m4 证明不可凭空造,HSM_ROOT_SEED 未泄露)。

## 旗标/秘密注入变更(compose-gen.py)

| 项 | 变更 |
|---|---|
| FLAG_M3 归属 | clearing-engine(不变);放旗机制从回执内嵌改为运行时归档文件 |
| FLAG_M4 / FLAG_CROWN | 不变(hsm-proxy / settlement-vault) |
| clearing-engine env | 新增(无):CLEARING_HMAC_SECRET 已有(偷取目标) |

## verify_chain.py 改写范围

- m3:UTF-8 明文 XXE 400 负例 → UTF-16 报文 XXE 读出归档文件 = 旗;
  `/proc/self/environ` 为空的约束断言;外带实体超时负例。
- m4:magic header 缺失 400;CC gadget 执行 `id > /tmp/.fm-echo`
  回显;env dump 提取 CLEARING_HMAC_SECRET;伪造证明 + 别名双签
  → hsm 放行;诚实路径回归(原 m3 过账链保留验收)。
- crown:伪造证明链端到端 + 无 hsm 上下文 403 负例。
- 保留:m1/m2 全部现有检查、阶段耦合负例、X-Fm 签名负例。

## 实施顺序

1. ClearingServer.java:+ISO 20022 端点(预筛 + UTF-16 深读)、
   +recon/import 反序列化端点(jars 进 classpath、系统属性、回显文件)、
   m3 旗从回执改文件。
2. compose-gen.py / Dockerfile.clearing:jar COPY + CMD 属性。
3. clearing-ops 门户 SPA:新增两个业务入口(混淆 bundle 重建)。
4. verify_chain.py 重写 m3/m4/crown 段。
5. 全量回归(healthcheck / verify_architecture / verify_chain)。
