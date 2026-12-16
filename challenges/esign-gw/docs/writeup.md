# 汉墨电子签电子合同签署平台 — 管理员 Writeup / 参考题解（仅管理端可见）



> 赛题 ID：`esign-gw` · 来源文件：`docs/chain-map.md, docs/design.md`

> 安全策略：本文件仅限管理端审计与出题校准使用，严格隔离，永不下发至选手侧 Portal。



---

<!-- source: docs/chain-map.md -->

# esign-gw 链路地图(v1.4)

入口:`http://127.0.0.1:18960`(唯一外网面,edge)

```
                        ┌────────────────────────────────────────────┐
                        │  外部攻击者(无任何凭证)                      │
                        └──────────────┬─────────────────────────────┘
                                       │ ①  GET /
                                       │    GET /static/js/partner-sdk.js
                                       │    GET /static/js/invite-resume.js
                                       │    GET /static/js/sysConfig.js
                                       │      → projectSecret(项目集成秘密/票据派生根)
                                       ▼
┌────────────────────────── edge(门户网关) ────────────────────────────┐
│  滑块闸门:一切 /esignproweb/* / /esign/* / /openSign/* 须 CAPTCHA_PASS │
│  通行令牌签名秘密 CAPTCHA_SECRET 只在网关进程,前端不可见              │
│  ② 解滑块:issue → 背景 PNG 图像分析 → verify → CAPTCHA_PASS           │
│  合法链:/login 滑块 → /oauth/go → idp(OAuth→MFA→短信) → /console   │
└───────┬──────────────────────────────────────────────┬──────────────┘
        │ /esignproweb/*(持通行令牌)                    │ /oauth/*
        ▼                                               ▼
┌──── esign(签署引擎,开放签+业务层) ────┐   ┌──── idp(统一身份中心) ────┐
│ ③ externalorg/getOrgList… → get        │   │  OAuth 授权码 + 口令      │
│    → 经办人 agentId/agentUniqueId      │   │  + TOTP MFA + 短信验证码  │
│    deptList/personList → 签署专员/审批人│   │  (无凭证不可绕,负例覆盖) │
│ ④ login/saveInfo ←免登录(会话固定)    │   └───────────────────────────┘
│ ⑤ notify/list(scope=org)→ taskId+bizToken│        (idp ✕ esign 互不连通)
│ ⑥ 票据解码:SHA256(projectSecret||orgId||taskId)│
│ ⑦ sign/task/preview → receiptToken     │
│    sign/task/receipt → sign/invite/accept│
│    → 会话 task 级签署授权(grant)       │
│ ⑧ signflow/list|detail → 只读合同签名地址│
│ ⑨ 同会话切换身份累积双人授权            │
│    seal/list → seal/apply(启用合同专用章)│
│    → 切换用印审批人 → seal/approve      │
│    → 回调投递(webhook/deliveryList)    │
│ ⑩ 切回参与方 → signflow/complete        │
│    (eventId+callbackProof+审批+全量授权)│
│    → 归档副本签名地址 → downloadByFileKey│
│    → 旗标 PDF                          │
│    噪声面:template/archive/compliance/ │
│    signaudit/seal 台账/审计/webhook 历史│
│    引擎核心:/generate/seal /sign /verify /api/test│
└─────────────────────────────────────────┘
```

## 逐步骤端点速查

| # | 端点 | 方法 | 鉴权 | 产出 |
|---|---|---|---|---|
| ① | `/`、`/static/js/partner-sdk.js`、`/static/js/invite-resume.js`、`/static/js/sysConfig.js` | GET | 公开 | 门户 SDK、遗留邀请回填脚本(saveInfo 锚点)、projectSecret(`/docs`、`v2/api-docs` 均 404) |
| ② | `/captcha/slider/issue`、`/captcha/slider/bg/<id>.png`、`/captcha/slider/verify` | POST/GET | 公开(人机频控) | 图像解算后下发 CAPTCHA_PASS |
| ③ | `/rest/externalorg/getOrgListByCondition`、`get`、`deptList`、`personList` | POST | 免登录(闸门后) | 机构/经办人/签署专员/用印审批人(PII 脱敏) |
| ④ | `/rest/login/saveInfo` | POST | 免登录(闸门后) | JSESSIONID(身份可固定;会话内授权/回执/审批跨身份累积) |
| ⑤ | `/rest/notify/list` | POST | 会话 | `scope=org` 机构收发件箱(他人邀请 taskId + 加密票据 + 噪声) |
| ⑥ | 前端 `decodeInvite(ticket,orgId,taskId)` | — | projectSecret 派生 | 任务/流程/签署人/邀请校验码 |
| ⑦ | `/rest/sign/task/preview`、`/rest/sign/task/receipt`、`/rest/sign/invite/accept` | POST | 会话 + 任务归属 + 回执 | 一次性 receiptToken → 会话 task 级签署授权 |
| ⑧ | `/rest/signflow/list`、`/rest/signflow/detail` | POST/GET | 会话 + 已确认任务 | flowId/docName/templateName;只读合同 fileKey + grant 签名地址 |
| ⑨ | `/rest/seal/list`、`/rest/seal/apply`、`/rest/seal/approve` | POST | 会话 + 全量授权 / 审批人身份 | approvalId;启用合同专用章核准 → 回调投递 |
| ⑩ | `/rest/webhook/deliveryList` | POST | 会话(机构隔离) | eventId + callbackProof |
| ⑩ | `/rest/signflow/complete` | POST | 会话 + 全量授权 + 审批 + 回调证明 | 归档副本 fileKey + 限时签名地址 |
| ⑩ | `/rest/file-system/operation/downloadByFileKey` | GET | 会话 + 签名 + grant + 有效期 + 授权 + 审批 | 归档旗标 PDF |
| — | `/rest/template/*`、`/rest/archive/*`、`/rest/compliance/*`、`/rest/signaudit/list` | POST | 会话(机构隔离) | 业务噪声 + 多锚点(模板双签条款/合规用印审批待办) |
| — | `/rest/account/list`、`/rest/optlog/queryList`、`/rest/project/list` 等 | POST | 内部员工 | 外部签署人 403(收敛面) |

## 判定

- 旗标:`[DYNAMIC_FLAG]`(仅存在于目标流程归档副本
  fileKey=746000213 的 PDF 正文;只读合同 746000113 不含旗标);
- 目标流程 2340312(经销体系年度合作框架协议,信禾贸易,双人签署)由多锚点唯一解析:
  双人邀请票据 ∩ 合规报告"用印审批待办"异常项 ∩ 模板库双人签署条款;
- 验收:`python3 verify/verify_chain.py` → 全绿(幂等可连续两跑);
- 负例(不可绕证明):B1–B4、C4/C5/C7、E1/E2/E5–E9、F1/F4/F6/F6b/F8、
  G3/G6–G9/G12/G13、M1/M4–M7、H2–H6、I3–I10、J1–J3/J5/J12–J16、
  N2–N4/N6/N8/N10、O2–O5、K1–K6、L2/L3。

---

<!-- source: docs/design.md -->

# esign-gw 设计文档(汉墨电子签单题)

## 1. 世界线

杭州汉墨信息技术有限公司自建电子合同签署平台「汉墨电子签」:

- **签署引擎**:开源开放签(open-sign,`zhenghuihan/open-sign`,58★,Spring Boot
  2.7.18,MIT)社区版,负责签章生成/文件签署/验签(vendored 于 `opensign/`);
- **业务层**(`com.resrun.biz`):公司在引擎之上自建的 `/rest/*` 账户/机构/通知/
  签署任务/流程/文件 API(e签宝风格:errCode/msg/data,X-Timevale-Project-Id 头,
  JSESSIONID 会话);
- **门户网关 edge**:唯一外网入口,提供门户首页/登录页/控制台、滑块人机验证、
  统一身份(OAuth)客户端与反向代理;持有滑块签名秘密 `CAPTCHA_SECRET`
  (只注入 edge,前端与签署引擎均不可见);
- **统一身份中心 idp**:合作方登录链(OAuth 授权码 → 口令 → TOTP MFA → 短信验证码)。

来源事实:审计报告 `漏洞194621`(asign 电子签平台,零凭证全量 PII/文档窃取)。
靶场不使用报告中的任何真实企业/个人数据,全部种子数据为确定性合成
(固定随机种子 20261201,每次重启一致)。

## 2. 外部强约束(题目要求)

1. **滑块**:一切 `/esignproweb/*`、`/esign/*`、`/openSign/*` 必须携带
   `CAPTCHA_PASS` 通行令牌,否则 403(唯一豁免 `/esignproweb/healthz`);
   通行令牌 = `md5(captchaId:CAPTCHA_SECRET)`,签名秘密只在 edge 进程;
   挑战签发与校验均有人机频控,校验穷举触发 429;
2. **OAuth**:门户登录走 idp 授权码流程,client_secret 只在 edge/idp 手中,不外发;
3. **MFA**:登录第二因子为标准 RFC6238 TOTP(±1 窗口),种子只在 idp;
4. **短信验证码**:只发往账户预留手机,响应仅回掩码号,5 次尝试上限。

四条均为可用的真实功能(verify 有对照正例:图像分析解滑块可通过校验),
同时对无凭证攻击者不可绕(负例 K1–K6)。前端 `sysConfig.js` 仍泄露
`projectSecret`,但它是项目集成秘密,与滑块签名秘密分离,不能一跳伪造通行令牌。

## 3. 攻击链设计(单旗标)

| 步 | 动作 | 端点 | 判据 |
|---|---|---|---|
| ① | 信息面 | `GET /`、`/static/js/partner-sdk.js`、`/static/js/invite-resume.js`、`/static/js/sysConfig.js` | 门户 SDK + 遗留邀请回填脚本(saveInfo 锚点)+ projectSecret;`/docs`、`v2/api-docs` 均 404 |
| ② | 过闸门 | 解滑块:issue → 背景 PNG 图像分析 → verify | `CAPTCHA_PASS` 下发(前端 secret 伪造被拒) |
| ③ | 目录发现 | `externalorg/getOrgListByCondition` → `get`、`deptList`、`personList` | 机构 → 经办人/签署专员/用印审批人(PII 脱敏) |
| ④ | 身份固定 | `POST /rest/login/saveInfo` | 名册匹配即写 session,无邀请凭证归属校验;缺字段报错不泄露字段名 |
| ⑤ | 机构通知 | `POST /rest/notify/list` | `scope=org` 机构收发件箱含他人邀请票据 + 噪声 |
| ⑥ | 票据解码 | SDK `decodeInvite(ticket,orgId,taskId)` | 密钥 SHA256(projectSecret‖orgId‖taskId) 派生解出任务/流程/签署人/校验码 |
| ⑦ | 回执 + 邀请确认 | `sign/task/preview` → `sign/task/receipt` → `sign/invite/accept` | 一次性回执令牌核销后,任务/机构/身份/校验码/回执 → 会话 task 授权 |
| ⑧ | 流程详情 | `signflow/list` → `GET /detail` | 仅当前身份已确认任务;detail 下发只读合同 fileKey + grant 签名地址 |
| ⑨ | 用印审批 | `seal/list` → `seal/apply` → 切换审批人 → `seal/approve` | 收齐双人授权选启用合同专用章;审批人核准 → 回调投递 |
| ⑩ | 归档终局 | `webhook/deliveryList` → `signflow/complete` → download | eventId+callbackProof+审批+全量授权 → 归档副本(旗标) |

### 3.1 数值锚点(零盲猜)

- 机构/经办人/签署专员/用印审批人:目录 + 部门名册接口直接列出标识与角色;
- 签署任务/流程/签署人/邀请校验码:机构通知加密票据按 SHA256(projectSecret‖orgId‖taskId) 派生解码;
- 签署人登录名:票据账户标识 → `externalperson/get` 或 `personList`;
- receiptToken:`sign/task/preview` 当场下发(会话绑定、单次);
- sealId:机构印章台账(启用中的合同专用章);approvalId:`seal/apply` 响应;
- eventId/callbackProof:`webhook/deliveryList` 投递记录;
- fileKey/expire/grant/sign:`signflow/detail`(只读)或 `complete`(归档)当场签发;
- 目标流程:双人邀请票据 ∩ 合规报告"用印审批待办"异常项 ∩ 模板库双人签署条款,多锚点唯一解析。

链上不存在需要枚举猜解的魔数;双人任务票据都在目标机构通知中,
归档仅在授权收齐 + 用印审批通过 + 回调证明匹配后签发。

### 3.2 会话固定根因的深化

`saveInfo` 允许把当前会话反复固定成任意外部签署人。会话内已确认任务的
签署授权(`signGrants`)、签署回执(`signReceipts`)与用印审批(`sealApprovals`)
不会因身份切换而清除。目标流程为双人签署且须用印审批:攻击者在**同一会话**内
先以经办人身份回执并确认本方邀请,切换为签署专员确认另一方邀请,再切换为
**用印审批人**核准用印(第三身份),最后切回参与方身份完成签署。
若使用独立会话,任一会话都缺少其他方的授权/审批。

### 3.3 与审计报告根因的对应

| 报告根因 | 靶场实现 | 位置 |
|---|---|---|
| §8.1 loginId 前端可控写 session(VUL-23) | `LoginController.saveInfo`(名册内身份无归属校验;会话授权跨身份累积) | `.../biz/controller/LoginController.java` |
| §8.2 notFilterMap 免登录(VUL-20/07) | 公开目录与遗留登录回填仍在 `NOT_FILTER_MAP` | `.../biz/ApiAuthFilter.java` |
| §8.3 validateToken 恒 true | `ApiAuthFilter.validateToken` | 同上 |
| §8.4 ProjectId=1000002 跳令牌校验(VUL-22) | `ApiAuthFilter` PROJECT_ID_BYPASS | 同上 |
| 前端配置泄露 | `sysConfig.js` 发布 projectSecret,并用于邀请票据加密 | `edge/app.py` |
| 通知授权粒度不足 | 通知按机构投递,机构成员可读到他人的邀请票据 | `NotifyController` |
| 文件/流程对象越权 | 列表按当前身份已确认任务过滤;详情/下载做对象级授权 | `SignFlowController` / `FileSystemController` |
| 下载链接可枚举 | `SignUtil` 限时签名,绑定 fileKey+flowId+expire+grant | `.../biz/SignUtil.java` |
| 邀请票据客户端秘密 | 票据密钥 SHA256(projectSecret‖orgId‖taskId),前端秘密可派生 | `InviteCrypto` / `partner-sdk.js` |
| 回执/用印/回调前置 | preview→receipt→accept;seal/apply→approve;complete 验 eventId+callbackProof | `InviteController` / `SealController` / `SignFlowController` |
| 归档下载审批绑定 | 归档分支另须会话持有已通过用印审批 | `FileSystemController` |

## 4. 数据与旗标

- 种子:13 内部账户(admin isSuper)、14 外部机构(各 4 部门)、72 外部个人
  (每机构经办人/签署专员/用印审批人/财务确认 + 16 历史名册)、86 外部用户、
  6 项目、18 合同模板、每机构 4–5 枚印章(启用/停用/挂失)、16 签署流程
  (flowId 2340300–2340315)、22 外部签署任务(taskId 5300000–5300031)、
  40 只读合同 PDF(746000101–746000140)+ 16 归档副本(746000201–746000216)
  + 84 存量历史归档(746000301–746000384)、8 短信模板、420 操作日志、
  36+ 回调投递记录、28 合规报告、按机构投递的邀请/噪声通知与签署审计;
- 每第三条流程为双人签署(机构经办人 + 签署专员);目标流程 2340312 为双人,
  两名签署人的邀请都在信禾贸易机构的通知中;对外合同归档前须完成机构用印审批;
- 旗标注入:`ES_FLAG` → DataSeeder 只写入目标流程的**归档副本**
  (fileKey=746000213),"经销体系年度合作框架协议(归档副本)";
  只读合同正文不含旗标;
- 归档副本地址只能经 `signflow/complete` 签发:要求当前会话收齐该流程全部
  外部签署任务的 task 级授权,且签名绑定归档 fileKey/flowId/expire/grant。

## 5. 网络与秘密

- 逐边网:`gw-edge-esign`(edge↔esign)、`gw-edge-idp`(edge↔idp);
  `esigngw-pub` 唯一非 internal,仅 edge 发布 `127.0.0.1:18960`;
- IdP 与签署引擎互不连通(即使 idp 沦陷也够不到文件仓);
- 秘密唯一事实源 `compose-gen.py::SECRET_VALUES`:
  - `PROJECT_SECRET`:前端 sysConfig.js 可见,同时用于邀请票据加密(客户端秘密);
  - `CAPTCHA_SECRET`:只注入 edge(滑块通行令牌签名);
  - `INVITE_SECRET`:只注入 esign(邀请校验码 HMAC);
  - `RECEIPT_SECRET`:只注入 esign(签署回执令牌派生);
  - `CALLBACK_SECRET`:只注入 esign(回调证明派生);
  - `DOWNLOAD_SECRET`:只注入 esign(下载链接签名);
  - `FLAG`:只注入 esign。

## 6. 验收矩阵(verify/verify_chain.py,幂等可连续两跑)

- A1–A10 信息面与门户行为(SDK 接入面、遗留回填脚本锚点、sysConfig 不再直给登录入口、缺字段报错通用化);
- B1–B4 外部强约束负例(无令牌/伪签名 403);
- C1–C9 滑块:签发/图像/负例/合法解算/前端 secret 不能伪造;
- D1–D8 合作方目录 + 部门名册:机构/经办人/签署专员/用印审批人可发现,PII 脱敏;
- E1–E9 会话固定:名册校验、身份固定、未登录 401、内部接口 403、未确认邀请列表为空;
- F1–F8 机构通知:机构隔离、邀请 + 噪声、票据按机构+任务派生可解码、错误派生参数解不出、明文校验码不出列表;
- G0–G13 多锚点目标解析 + 邀请确认:双人任务、错误身份/校验码/过期/撤销拒绝、正确确认与幂等;
- M1–M7 签署预览与回执:非签署人预览拒绝、一次性令牌核销/重复/错误/跨会话拒绝、缺回执确认拒绝;
- H1–H10 流程与详情:列表/详情对象级授权、别名路由、grant 绑定签名、模板名锚点;
- I1–I10 只读文档下载:正常下载、正文无旗标、无会话/他人会话/仅 fileKey/篡改/过期/跨文件拒绝;
- J1–J16 双人归档:单方授权不足、同会话切换身份累积授权、归档地址与归档旗标、跨会话复放/篡改/过期拒绝;
- N1–N10 用印审批:印章台账、错误印章/未收齐授权申请拒绝、非审批人核准拒绝、换章核准拒绝、状态机幂等;
- O1–O6 回调与完成:投递记录 eventId+callbackProof、机构隔离、缺失/错误证明拒绝、未审批拒绝、切回参与方完成;
- P1–P2 归档清单/签署审计噪声面;
- K1–K6 OAuth/MFA/短信不可绕;
- L1–L3 开放签引擎核心经闸门可达、枚举端点限流、滑块穷举限流。

### 6.1 验收纪律

- **数值锚点纪律**:链上每个魔数(orgId、accountId/uniqueId、taskId、flowId、
  fileKey、inviteCode、grant、expire/sign)都必须出现在至少一个前序可达输出里。
- **去提示化纪律(三档:提示 / 地图 / 锚点)**:发现面只允许"锚点"(存在性),
  禁止"提示"(配方)与"地图"(语义直给)。公开 API 文档面(/docs、v2/api-docs)
  已彻底下线为 404,网关不透传文档路由;
  403/错误提示不写端点或容差;SDK 只呈现正常接入代码,
  不直接给出 saveInfo 身份回填配方。
- **对象级授权纪律**:列表、详情、下载都必须按当前会话身份与已确认任务校验;
  下载另需服务端限时签名与会话 grant,避免 fileKey 枚举与 URL 跨会话复放。

幂等性:验收不留下影响后续判定的全局状态;签署授权按会话保存,可重复执行。

## 7. 构建约定

- `esigngw/lab`:python:3.12-alpine,纯标准库(edge/idp 共用一个镜像,不同 command);
- `esigngw/esign`:eclipse-temurin:8-jre + `opensign/dist/hanmo-esign.jar`
  (fat jar 由 Maven 构建后入库 → 镜像构建零联网);
- `opensign/target/` 已 gitignore;上游 MIT LICENSE 保留于 `opensign/LICENSE`。
