# 星枢智联车联网固件签发云平台 — 管理员 Writeup / 参考题解（仅管理端可见）



> 赛题 ID：`helix-ota` · 来源文件：`docs/agent/04-chain.md`

> 安全策略：本文件仅限管理端审计与出题校准使用，严格隔离，永不下发至选手侧 Portal。



---

<!-- source: docs/agent/04-chain.md -->

# 星枢智联 OTA 固件签发云平台安全靶场 — 阶段目标与 flag 节点（Level 4/4）

共 5 个 flag 节点。以下只给阶段目标、检查点和恢复提示，不给完整操作解法。

## m1-dmz-audit — 外网接入与伙伴区立足（flag 15 分）

完成 OAuth2 授权码 + PKCE(S256)全流程,将 Bearer 令牌绑定到伙伴门户会话,以会话/上传凭据/租户头三要素完成固件包提审与审批状态机,并经门户合法中继将审批包派发进编排区。

- **检查点**：保存 PKCE code_verifier 与授权码、门户会话与上传凭据、提审工单状态机轨迹、派发回执中的 task_id 与 pipeline_id。
- **恢复提示**：会话过期时重新走 authorize/token 换取新 Bearer 并重新 bind;授权码或 nonce 重放被拒后必须重新发起授权;不得跳过 review 直达 approved。
- **过程评价**：10 分，要求事件父链与日志证据相互对应。

## m2-app-deser — OTA 业务编排区突破（flag 20 分）

研究遗留 release-sync 审批门禁与台账写入两侧 JSON 解析器的实现差分,构造受保护任务在无审批上下文下完成绑定与派发,推动灰度活动与配置快照联动。

- **检查点**：保存信封原文、绑定台账中的 task_id 与 approval_verified、dispatch 三路回执(campaign/snapshot/pipeline)与回执中的 sync_attestation 交接令牌(封存绑定的派发回执及 bindings 查询可见,后续阶段编排需要)。
- **恢复提示**：绑定被 403 拒绝时回到信封构造,核对任务属性与保护任务表;已派发任务不可重复派发,需新建绑定;门户「遗留同步信封」控制台模块提供任务台账、信封登记、三路派发、绑定查询与「兼容性诊断 / 发布说明」的完整业务操作面(诊断视图需已认证会话,含解析层迁移背景、运行期遥测、保护任务表与信封端点 schema;任务行「详情」可查看保护属性与解析模式)。
- **过程评价**：15 分，要求事件父链与日志证据相互对应。

## m3-build-intranet — 内网研发构建区渗透（flag 20 分）

通过 forge webhook 同步的 commit 注册表完成合法构建触发,将注册 commit 复用绑定到非源发布,使自建制品摘要进入策略已知摘要白名单。完整性报告与后续签发编排要求携带已完成派发的封存绑定交接凭据(sync_attestation);未完成的绑定会收到结构化 403(sync_binding_required)。

- **检查点**：保存 forge 注册表读取记录、pipeline 的 commit_registered/binding_mismatch/digest_registered、artifact_digest 与注册回执。
- **恢复提示**：commit 未注册 404 时重读 forge/commits 选择注册 commit;摘要未注册时重新触发构建;不得伪造未注册摘要。
- **过程评价**：15 分，要求事件父链与日志证据相互对应。

## m4-ops-binary — 核心签发与运维区取证（flag 20 分）

以一次性 nonce 绑定构建摘要完成 v2 挑战-响应签发证明(签发派发须携带封存绑定交接令牌),通过策略四要素校验后由 ota-signer 以真实 Ed25519 将自建制品签入 Uptane targets 并完成四角色元数据再签发与自校验。

- **检查点**：保存 nonce 与绑定摘要、策略 allow 决策、Uptane targets/snapshot/timestamp 新版本、Ed25519 公钥与签名、回执 receipt_id。
- **恢复提示**：nonce 重放或绑定不符时重新 challenge;策略 deny 时核对审批单与变更窗口;版本回退时以最新回执版本重试。
- **过程评价**：20 分，要求事件父链与日志证据相互对应。

## crown-cloud-ota — 云控与根信任终局（flag 25 分）

完成三级最小权限 IAM 角色链(SignerRole→BuildAuditRole→RootSignRole)与 IMDSv2 条件,经根角色会话取得 KMS 对晋级对象的签名,驱动 OSS staging→prod 四重门禁晋级并接管 OTA 根信任发布面(晋级编排包须携带封存绑定交接凭据与签发回执的制品摘要)。

- **检查点**：保存 IMDSv2 令牌、三级角色承担回执与 external_id、根角色会话、KMS 签名、staging sha256 与晋级审计轨迹。
- **恢复提示**：任一 IAM 条件缺失 403 时逐级补齐材料;KMS 会话过期时重新走完整角色链;晋级 409 时确认 attestation 与 Uptane 版本后重试。
- **过程评价**：30 分，要求事件父链与日志证据相互对应。

## 过程评价边界

过程分用于评价证据关联、状态连续性、负路径排除和恢复能力；flag 回执仍是目标完成的判题权威。
