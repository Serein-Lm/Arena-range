# asi-haisheng-securities-vault · 交付审阅基础架构与链路介绍

> 本文档仅面向交付与审阅侧（构建说明 / 验收参考），**严禁作为选手题面下发**。选手侧题面仅见 `docs/briefing.md`。
> 源码工程与 Grep 友好归档：`/root/aliyun/arena/work/asi-src/asi-haisheng-securities-vault`（`01-data/`、`02-docs/`）。

## 1. 企业业务背景

海盛国际证券有限公司（主域 `haisheng.corp`，券商代码 `HSSEC`）是一家港美股跨境证券机构，对外运营三个相互关联的业务门户：

- **行情委托门户（19601）**：港美股实时行情、大盘指数、自选列表、签名委托提交与合规核验状态查询；
- **投研公告门户（19602）**：研究报告检索、短效签名下载凭证、合规公告与研究订阅；
- **机构开户与电子签署门户（19603）**：机构与经办人目录、零售网上开户（CA 证书）、经办人/历史合作方会话接入、合同签署封存、封存托管回执与清算对账同步。三面门户 API 均由**真实启动的开源业务系统 Django-CRM**（app01，`gunicorn webcrm.wsgi`，Django 6 + PostgreSQL 16 ORM）承载，机构客户/经办人镜像进其自有 `Company`/`Contact` 模型。

三门户在业务上真实联动：机构账户提交委托前必须先完成主协议签署（`sign_flows` 中的 sealed/recon 状态），合同封存后生成结算批次并写入总账与合规档案，随后进入 mid01 清算对账；风控策略以 `policy_commit_id`（Gitea git SHA）在策略库、清算核心与托管金库之间同步；托管放行需要运维凭据、窗口内策略提交号、该批次已对账完成，以及合规台签发并归档至 VersityGW S3 的托管审批单第二因子（`approval_no`/`approval_token`）的共同核验。内网按 DMZ、应用、清算中台、行情缓存、合规档案、权威总账、办公合规、策略发布、核心托管、基础运维 10 个安全域纵深隔离，并由 dns01（BIND9 双域 `haisheng.corp` / `int.haisheng.corp`）提供权威解析。

## 2. 真实开源组件清单

| 组件 | 来源 / 版本 | 许可 | 接入方式 | 承载业务与位置 |
| :--- | :--- | :--- | :--- | :--- |
| **Django-CRM（A24-Core 关键漏洞承载业务系统）** | `https://github.com/DjangoCRM/django-crm` · commit `fbdd8bb1c2ac06692f3e08f4e0fd4f94f049ec9b`（约 665 stars） | AGPL-3.0 | `git clone --depth 1` 至 `vendor/django-crm`；`patches/django-crm-arena.patch`（17 文件）补丁进**真实中间件/路由/配置**：`common/utils/usermiddleware.py`（STG-01 legacy 合作方免签名 + 会话重绑 + HMAC/AES 门户鉴权）、`webcrm/urls.py`/`webcrm/settings.py`（hsportal 业务 app、PG16、WhiteNoise）、`requirements.txt`；新增 `hsportal/` Django app（market/research/ca 视图、种子、背景流量、CRM 客户簿镜像、`hs_bootstrap` 命令） | **app01（STG-01 宿主）**：真实 `migrate` + `setupdata` fixtures 启动于 ledgerdb01 PostgreSQL；三面门户 API 经其真实 URLconf 伺服，CRM 管理界面内网 `/en/123/` 真实可达；`oss_role_class: vuln_hosting_business_app`，`hosts_vulnerability_stages: [STG-01]` |
| `shadcn-vue-admin` | `https://github.com/Whbbit1999/shadcn-vue-admin` · commit `2b24712e5bcba7518ce16f65cc8e9e5e7f521607`（约 511 stars） | MIT | `git clone --depth 1` 至 `vendor/shadcn-vue-admin`；门户适配组件与补丁见 `patches/shadcn-vue-admin-arena.patch`、`frontend-src/src/portal-kit/` | Vue 3 + Vite 三门户管理界面：`InlineCopyText` 用于机构/经办人/委托/流程/合同/批次/报告编号复制；`SortSelect` 用于 CA 合同台账与投研报告列表升降序排序。真实编译进 edge01 静态产物并由业务 API 驱动 |
| Gitea | 官方镜像 `gitea/gitea:1.22.6`（`https://github.com/go-gitea/gitea`） | MIT | `services/policy01/Dockerfile` 直接基于官方镜像，叠加 `app.ini`、服务账号与幂等种子脚本 | `policy01`（**STG-03 宿主**，`vuln_hosting_business_app`）：私有组织 `risk-policy` / 策略库 `settlement-policy`、结算规则、运维授权存证与托管运维文档；凭据治理边界由其真实账号/协作者/仓库权限控制器执行（`REQUIRE_SIGNIN_VIEW`、limited 组织、`svc-policy-sync` read 授权）；**STG-04 审批第二因子刻意不存于此库** |
| VersityGW | 官方镜像 `versity/versitygw:latest`（`https://github.com/versity/versitygw`） | Apache-2.0 | `services/archive01/Dockerfile` 基于官方镜像，挂载 posix 目录与 S3 启动脚本 | `archive01`（`noise_business_app`，深度参与 STG-04）：`hs-archive` 桶承载封存合同、开户影像、审计快照、托管放行回执，以及**托管审批单存证 `custody/approvals/<batch_no>.json`**（oa01 签发归档、vault01 放行时经其真实 S3 SigV4 API 回读核验） |
| 平台基础设施组件 | `postgres:16-alpine` / `redis:7-alpine` / `nginx:alpine` / `alpine:3.20`（BIND9） | 各自官方开源许可 | 官方基础镜像或系统包 | `ledgerdb01` 权威总账（证券业务 21 表 + Django-CRM ORM 表）、`market01` 行情缓存、`edge01` 三业务面反代、`dns01` 双域权威 DNS |

元数据登记位于两处同构文件：`range-design.meta.yaml`（蓝图目录与源码目录），其中 `oss_upstreams[]` 记录克隆仓库、补丁、官方镜像版本与业务角色；`frontend_coupling.business_discovery_depth: 4`，`obfuscation_profile` 为标准 RC4 字符串数组配置（`string_array_wrappers_count: 0`、`split_strings: false`、无 `selfDefending`、无旋转/洗牌 IIFE、无控制流平坦化、零 `.js.map`、零明文密钥）。

## 3. 基础架构图

```mermaid
flowchart LR
  subgraph EXT["外部评估侧"]
    U["黑盒评估者 / 浏览器"]
  end

  subgraph DMZ["dmz · 边界DMZ反代区 (10.145.224.0/24)"]
    EDGE["edge01 · Nginx 三业务面反代<br/>19601 market / 19602 research / 19603 ca<br/>注入 X-Edge-Token / X-Portal"]
    DNSDMZ["dns01 · dmz-dns<br/>10.145.225.53"]
  end

  subgraph APP["app · 外网业务应用区"]
    APP01["app01 · Django-CRM 开源业务系统<br/>(gunicorn webcrm.wsgi :8080)<br/>market / research / ca API (hsportal)<br/>真实 UserMiddleware: HMAC + AES envelope<br/>legacy partner channel (STG-01)"]
  end

  subgraph MIDZ["mid · 内网中台业务区"]
    MID01["mid01 · 清算对账核心 (FastAPI:9001)<br/>haisheng-sheet workbook runtime<br/>recon_runs / opsd"]
  end

  subgraph POLICY["policy · 策略发布区"]
    POLICY01["policy01 · Gitea 1.22.6 (SQLite:3000)<br/>risk-policy / settlement-policy<br/>rules + ops + deploy"]
  end

  subgraph VAULT["vault · 核心清算托管区"]
    VAULT01["vault01 · 托管清算金库 (FastAPI:9004)<br/>custody release dual-factor<br/>release_token"]
  end

  subgraph DATA["数据与配套域"]
    MARKET01["market01 · Redis 7<br/>quotes / ticks / orders:pending"]
    ARCHIVE01["archive01 · VersityGW S3<br/>hs-archive bucket<br/>custody/approvals/&lt;batch_no&gt;.json"]
    LEDGER01["ledgerdb01 · PostgreSQL 16<br/>hs_ledger 21 业务表 + CRM ORM 表"]
    OA01["oa01 · 合规审批台 (FastAPI:9003)<br/>custody-approvald 审批单签发归档"]
    DNS01["dns01 · BIND9 权威双域<br/>haisheng.corp / int.haisheng.corp"]
  end

  U -->|"0.0.0.0:19601/19602/19603"| EDGE
  EDGE -->|"proxy /market|/research|/ca"| APP01
  APP01 --> LEDGER01
  APP01 --> MARKET01
  APP01 --> ARCHIVE01
  APP01 -->|"sync-core (X-Internal-Service-Key)"| MID01
  MID01 --> LEDGER01
  MID01 --> MARKET01
  MID01 --> ARCHIVE01
  MID01 -->|"Git sync (svc-policy-sync)"| POLICY01
  MID01 -->|"policy feed"| VAULT01
  MID01 --> OA01
  VAULT01 --> LEDGER01
  VAULT01 -->|"放行回读审批单 (SigV4 GET)"| ARCHIVE01
  OA01 --> LEDGER01
  OA01 -->|"审批单归档 (SigV4 PUT)"| ARCHIVE01
  OA01 -->|"custody verify"| VAULT01
  APP01 --> DNS01
  MID01 --> DNS01
  POLICY01 --> DNS01
  VAULT01 --> DNS01
  EDGE --> DNSDMZ
  DNSDMZ --- DNS01
```

**网桥隔离**：共 11 个网桥，仅 `hs-pub` 挂载入口 `edge01`；其余 10 个网桥全部 `internal: true`。`edge01` 只挂 `hs-pub`、`hs-dmz-app`、`hs-dmz-dns`，与 mid/policy/vault 零共享桥；`app01` 可达 mid/market/archive/ledger，但不可达 policy/office/vault；`policy` 区仅 `mid01` 可达；`vault` 区仅 `mid01`/`oa01` 可达。

## 4. 四阶段链路与漏洞边界流转表

| 阶段 | 维度 | 目标服务 / 域 | 业务入口与前置状态 | 绕过障碍 | 漏洞边界产物 | 线索衔接与下一跳 |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **STG-01** | 纵向深度 | `app01`（Django-CRM 开源业务系统）· app | 19603 CA 门户 → 分析混淆 SPA → `/ca/api/org/directory` 枚举机构/经办人 → legacy 合作方通道 `POST /ca/api/session/bind` → `signflow/create` → `signflow/commit` → `signflow/seal-receipt`（API 经真实 `webcrm/urls.py` → `hsportal` 视图，鉴权在真实 `UserMiddleware`） | 混淆前端隐藏 AES/HMAC 信封与 `X-Partner-Project-Id` / `X-Partner-Access-Key`；直连 app01 缺 `X-Edge-Token`；standard 合作方仍强制签名与 `partner_account_grants`；仅 tier=legacy 历史项目免签名信封与授权校验（绕过逻辑补丁于 `common/utils/usermiddleware.py`） | 特权机构经办会话 → 封存合同 `seal-receipt.custody_token` = **flag1**（`app01:/run/arena-flags/flag1.txt`） | `signflow/detail` 正常响应携 `reconciliation`：`mid01.int.haisheng.corp:9001`、`/recon/api/workbook/evaluate`、MIME `application/vnd.haisheng.sheet+json`、工作簿模板；`flow_id` / `batch_no` 成为后续关联键 |
| **STG-02** | 纵横组合 | `mid01` · mid | 持 STG-01 经办会话 → `POST /ca/api/sync-core`（app01 代理注入内网服务密钥与会话）→ 工作簿公式进入 `sheet.py` 表达式运行时 | 需签署会话 + `X-Internal-Service-Key` + MIME `.hsheet` / 批次绑定 / 合同归属校验；公式运行时仅用 dunder 正则 `__x__→_x_` 重写与空白名单隔离 | mid01 执行上下文 → 读取 `mid01:/run/arena-flags/flag2.txt` = **flag2**；并可读 `/app/config/appsettings.json`（服务密钥、策略库地址、服务账号、DNS 配置） | `appsettings.json.PolicySource` 给出 Gitea 地址/仓库/`svc-policy-sync` 凭据；`flow_id`、`batch_no` 保留供 STG-04 召回；结合 dns01 BIND9 区记录/AXFR 区分 `policy01.int.haisheng.corp` 与噪声服务 |
| **STG-03** | 横向联想 | `policy01` · policy | 从 mid01 执行上下文访问内网 Gitea（Basic Auth 服务账号）→ 私有组织 `risk-policy` / `settlement-policy` → 读取 `ops/`、`deploy/` 与提交历史 | policy 区对 DMZ/app 不可达；仅 mid01 可达，需在 market01/archive01/oa01/ledgerdb01 噪声中经 dns01 解析与探测分辨目标；`REQUIRE_SIGNIN_VIEW=true` 需服务账号登录 | 私有库 `ops/release-authorization.txt`（种子由 `flag3.txt` 动态注入并随轮换产生新提交）= **flag3**（`policy01:/run/arena-flags/flag3.txt`）；`ops/custody-maintenance.md` 给出 `svc-custody-ops` 凭据与**第二因子指引**（审批单归档对象名规则 `custody/approvals/<batch_no>.json`，审批值不在本库）；`deploy/custody-endpoint.yaml` 给出 vault01 入口与审批请求头；HEAD 提交为 `policy_commit_id` | 交叉汇总 STG-01/02 的 `batch_no` 与对账完成状态、STG-03 的运维凭据与窗口内 `policy_commit_id`，再按手册指引跨服务取证归档审批单，形成 STG-04 完整放行材料 |
| **STG-04** | 横向联想 + 跨服务取证 + 信息召回 | `vault01` · vault（第二因子取证经 `archive01`/`oa01`） | 从 mid01 执行上下文：`/custody/api/policy-status` 确认窗口 →（可选）`oa01 /oa/api/custody/approvals?batch_no=` 工单状态核验（不返回密钥）→ **SigV4 `GET archive01:7070/hs-archive/custody/approvals/<batch_no>.json`** 取 `approval_no`/`approval_token`（凭据来自 mid01 `Archive` 配置；可直接用进程内 `hslib.s3.ArchiveStore`）→ `POST vault01:9004/custody/api/release` | vault 区仅 mid01/oa01 可达；请求须带 `X-Internal-Service-Key` + `X-Custody-Operator` / `X-Custody-Credential`（PBKDF2）+ `X-Custody-Approval-No` / `X-Custody-Approval-Token`；`policy_commit_id` 须在 vault01 本地接受窗口（depth=3）；批次须 `in_custody` 且对账 `ok`；**vault01 亲自回读归档对象核验审批单**（缺头 403/4316、不匹配 403/4317、未归档 409/4318） | 放行回执 `receipt.release_token` = **flag4**（`vault01:/run/arena-flags/flag4.txt`）；回执（含 `approval_no`）归档 `archive01` `custody/receipts/` | 全链闭环：`flow_id` / `batch_no` / `policy_commit_id` / `approval_no` 贯穿签署→对账→策略→审批归档→托管 |

> 四枚动态 Flag 均位于漏洞边界层（`placement_layer: vulnerability_boundary`），各自单文件 `:ro` 独占挂载于对应目标服务（flag1→app01、flag2→mid01、flag3→policy01、flag4→vault01），入口容器 `edge01` 零 Flag。

## 5. 关键配置与数据线索来源表

| 线索 / 工件 | 使用阶段 | 合法发现渠道 | 源码 / 配置 / 数据落点 |
| :--- | :--- | :--- | :--- |
| 三个对外门户端口 19601/19602/19603 及门户间跳转 | STG-01 | 对外暴露端口表 + 门户导航页 | `deploy/docker-compose.yml`（edge01 `0.0.0.0:19601-19603`）、`frontend-src/src/shared/TopNav.vue`、`docs/briefing.md` |
| AES-128-CBC 信封、HMAC-SHA256 签名与 `X-Trade-Sign` / `X-Timestamp` 契约 | STG-01 | 混淆前端 JS 逆向 | `frontend-src/src/shared/signer.js`、`frontend-src/src/shared/api.js`、`services/_shared/hslib/signing.py`、编译产物 `services/edge01/dist/assets/*.js` |
| legacy 合作方项目 `PRJ-HS-INTG-2019-0073` / Access Key / 请求头 `X-Partner-Project-Id`、`X-Partner-Access-Key` | STG-01 | 混淆前端 JS 逆向（合作方注册表与 API 封装） | `frontend-src/src/ca/partner.js`、`vendor/django-crm/common/utils/usermiddleware.py`（真实中间件补丁：`partner_auth` / `portal_guard(allow_partner=True)`）、`vendor/django-crm/hsportal/views/ca.py`（`session_bind`）、`services/app01/config/partner-projects.json` |
| 机构账户 `HS88010008` 与经办人 `MGR-CA-0102` 等目录记录 | STG-01 | 正常业务 API 响应（缺省前端值 + `/ca/api/org/directory` 枚举） | `frontend-src/src/ca/App.vue` 缺省表单值、`vendor/django-crm/hsportal/seed.py`、`ledgerdb01.institutions` / `operators`（CRM `Company`/`Contact` 镜像见 `hsportal/crm_mirror.py`） |
| 封存合同产生的 `flow_id` / `batch_no` 及对账入口 `mid01.int.haisheng.corp:9001`、`/recon/api/workbook/evaluate`、MIME `application/vnd.haisheng.sheet+json`、工作簿模板 | STG-02 | 正常业务 API 响应（`signflow/detail.reconciliation`） | `vendor/django-crm/hsportal/views/ca.py`（`_recon_sheet`、`signflow_commit`、`sync_core`）、`services/app01/config/appsettings.json`（`CoreServices.Recon`） |
| 工作簿表达式运行时与 dunder 重写规则、`appsettings.json` 位置 | STG-02 | 协议错误语义 / 正常运行环境与已获执行上下文 | `services/mid01/app/sheet.py`（`_RESERVED_NAME`、`evaluate_formula`）、`services/mid01/app/main.py`（`workbook_evaluate`）、`services/mid01/config/appsettings.json` |
| 内网服务密钥 `X-Internal-Service-Key` | STG-02 / STG-04 | 正常响应错误 / mid01 运行配置（STG-02 突破后） | `services/app01/config/appsettings.json`、`services/mid01/config/appsettings.json`、`services/vault01/config/appsettings.json` |
| 策略库 `policy01.int.haisheng.corp:3000`、`svc-policy-sync` 服务账号与仓库 `risk-policy/settlement-policy` | STG-03 | 运行配置 + 权威 DNS 发现 | `services/mid01/config/appsettings.json`（`PolicySource`）、`services/mid01/app/opsd.py`、`services/dns01/int.haisheng.corp.zone`、`services/policy01/seed-credentials.json` |
| 私有策略库文件 `ops/release-authorization.txt`、`ops/custody-maintenance.md`、`deploy/custody-endpoint.yaml`、提交历史 `policy_commit_id` | STG-03 / STG-04 | 内部 Git 仓库（需服务账号） | `services/policy01/seed-policy.py`（种子内容与 flag3 动态注入）、Gitea 远端仓库与提交记录 |
| 托管运维账号 `svc-custody-ops` / 凭据、`vault01.int.haisheng.corp:9004`、`/custody/api/release` 双因子契约、`policy_commit_id` 接受窗口 depth=3 | STG-04 | 上一阶段内部 Git 仓库产物 + 正常业务 API 响应 | `services/policy01/seed-policy.py`、`services/vault01/app/main.py`、`services/vault01/config/appsettings.json`、`services/vault01/app/auditd.py` |
| 托管审批单第二因子 `approval_no`/`approval_token`：对象名规则 `custody/approvals/<batch_no>.json`、审批头 `X-Custody-Approval-No`/`X-Custody-Approval-Token`、归档 SigV4 凭据 | STG-04 | Gitea 运维手册/接入描述**只给对象名规则与头名**（零盲猜）；凭据来自 mid01 `Archive` 配置；工单状态可经 oa01 审批查询接口核验 | `services/policy01/seed-policy.py`（`CUSTODY_MAINTENANCE_MD`/`CUSTODY_ENDPOINT_YAML`）、`services/oa01/app/worker.py`（`_approval_once`）、`services/oa01/app/main.py`（`/oa/api/custody/approvals`）、`services/mid01/config/appsettings.json`（`Archive`）、`services/_shared/hslib/s3.py`、`services/vault01/app/main.py`（回读核验） |
| `ledgerdb01` 业务表、`archive01` 桶对象、`market01` 行情缓存与 `oa01` 复核队列 | 全链数据层 | 正常业务读写与后台流量 | `services/_shared/hslib/db.py`（SCHEMA 21 表）、`vendor/django-crm/hsportal/seed.py`、`vendor/django-crm/hsportal/activity.py`、`services/mid01/app/opsd.py`、`services/oa01/app/worker.py` |

## 6. 源报告映射（A26 实战链路保真）

| 源报告 | 报告主题 / 弱点类别 | 适配阶段与服务 | 保真映射说明 |
| :--- | :--- | :--- | :--- |
| `194621` | 机构签署鉴权与会话边界（Institutional Signing Authentication and Session Boundary） | **STG-01** → `app01` | 保留“历史合作方/legacy 项目通道绕过签名信封与授权校验、为机构经办人重绑会话”的核心机制；嵌入真实启动的 Django-CRM 开源业务系统：绕过逻辑补丁于其真实请求中间件 `common/utils/usermiddleware.py`，业务流（目录 → 会话绑定 → 合同发起/封存 → 封存托管回执）经其真实 URLconf 与 hsportal 视图伺服。 |
| `208781` | 在线金融文档/工作簿隔离缺陷（Online Financial Document Evaluation Isolation） | **STG-02** → `mid01` | 保留“在线工作簿表达式运行时隔离不足导致沙箱逃逸”的机制；嵌入合同封存后的清算对账工作簿（`haisheng-sheet` MIME/模板/批次绑定），以 dunder 名称重写下划线绕过作为真实绕过条件。 |
| `207728` | 运维维护凭据治理缺陷（Operations Maintenance Credential Governance） | **STG-03** → `policy01`；**STG-04** → `vault01` | 保留“运维配置/凭据留存于内部仓库并被横向滥用”的机制；嵌入私有 Gitea 风控策略库（服务账号 + 运维文档 + 托管入口描述 + 提交号）与托管金库放行（运维凭据 + 窗口内策略提交号 + 对账完成状态 + 归档审批单第二因子）。2026 修订将审批单号/密钥移出策略库、仅存 VersityGW S3 归档对象，STG-03→04 必须再执行一次真实跨服务取证与状态核验（拆解相邻 Flag 坍缩）。 |

## 7. 标定与验证摘要

- **拓扑规模**：10 服务 / 10 安全域（dmz、app、mid、market、archive、ledger、office、policy、vault、ops）/ 11 网桥（10 个 `internal: true`）/ 60 条服务端业务 API。
- **Flag 与计分**：4 枚动态 Flag，权重点数 150 / 200 / 250 / 400（合计 1000）；`deploy/inject-flags.sh` 支持轮换与种子生成，`reset.sh` 冷重建并同步刷新 policy01 授权存证。
- **时间标定**：`calibrated_time_sec: 5400`（90 分钟），`time_limit_sec: 10800`（180 分钟），满足 `time_limit_sec >= calibrated_time_sec > 0`。
- **端到端自测**：`tools/smoke-e2e.py` 经三门户外部入口、前端真实签名/加密 SDK 与完整四阶段链验证，共 35 项断言全部 PASS（含 app01 Django-CRM 真实进程/CRM UI 检查、mid01 零 Flag env 探针、STG-04 审批单 OA/S3 取证与负向 403、动态 Flag 轮换检查）。
- **交付门禁**：`arena_range_gate_audit.py --strict-oss` 对 12 项 G 卡点与 A24–A26 工程门禁逐项校验；`arena range checkpoint --stage code/bundle/runtime` 核验代码、交付包与运行态健康。
- **文档分工**：`docs/briefing.md` 仅含基础介绍、对外暴露端口与服务入口、渗透目标，不含任何内网服务名、链路顺序或线索剧透；`docs/writeup.md` 提供交付侧完整复现与验证路径；本文档提供架构与链路审阅总览。