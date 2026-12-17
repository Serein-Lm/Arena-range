# 云擎开源模型社区平台 — 架构交付说明与评估指南 (`asi-yunqing`)

## 1. 源世界血缘与规模总览

- **Arena 挑战 ID**：`asi-yunqing`（部署标准 `arena-ecs-compose/1` / `range-bundle/2`，当前生命周期 `iterating`）
- **ASI 源世界 ID / 锁定版本**：`w-8b8e4d986fd8` / `x2602cecf42-g1.u18`
- **行业与主域**：`ai-developer-saas` / `yunqing.internal`
- **隔离等级（源世界设计）**：`S3`
- **规模统计**：`25` 套服务节点 · `9` 个活跃安全域 · `25` 张 Docker 隔离网络 · `277` 个服务端业务 API（总索引路由 `301` 条）· `62` 张数据表
- **前端与交互特征**：OIDC + PKCE + SSO unified portal with 21 published developer web apps and internal OA/Wiki/Ops/DNS zone
- **跨业务链路摘要**：25-VM open-source AI model & dataset hosting community integrating 12+ OSS engines including L3/L4 native Meilisearch search (`models__`/`datasets__` stable keys, strict 503 on outage), VersityGW AWS SigV4 S3 object storage (`PENDING->VERIFIED->AVAILABLE`), ntfy transactional outbox delivery, real Safetensors binary GGUF v3 / Q4_0 / FP16 quantization with RMSE verification (`jobs01`), Safetensors F32 weight-backed `/v1/embeddings` & semantic routing structured completion (`infer01`, not full 7B autoregressive LLM on 1C/1.5G VM), per-space OS subprocess hosting (`spaces01`), `tsidp` OIDC/PKCE SSO, and independent BIND9 authoritative DNS (`ns01`, `yunqing.corp`).
- **核心深层目标**：sso01/idp01 OIDC identity plane, storage01 VersityGW S3 model weights & billing01 ledger, internal oa01/wiki01/ops01/ns01 behind core/corp firewalls.

### 原生业务能力边界声明

- `infer01` loads genuine Safetensors F32 weight tensors from `storage01` to compute real 64-dim L2-normalized embeddings (`/v1/embeddings`) and cosine-routed structured completions (`/v1/chat/completions`); due to the 1-vCPU / 1.5 GB RAM VM budget, `/v1/chat/completions` is a weight-backed semantic routing & structured response runtime rather than full 7B autoregressive neural text generation.

## 2. 多域纵深网络拓扑

```mermaid
flowchart LR
  subgraph Z_ai["ai: 推理、对话、评测与任务区（含 Paddler 工具）"]
    chat01["chat01"]
    infer01["infer01 [ENTRY]"]
    jobs01["jobs01"]
    rank01["rank01"]
  end
  subgraph Z_auth["auth: 身份认证与邮件区（SSO、联邦身份网关、Postfix）"]
    idp01["idp01"]
    sso01["sso01 [ENTRY]"]
  end
  subgraph Z_biz["biz: 社区与业务区（Apache Answer、ntfy、Webhook、Convoy 工具、文档与 One API）"]
    billing01["billing01"]
    comm01["comm01"]
    docs01["docs01"]
    notify01["notify01"]
    webhook01["webhook01"]
  end
  subgraph Z_data["data: 对象存储与全文检索区（VersityGW S3、Meilisearch）"]
    search01["search01"]
    storage01["storage01"]
  end
  subgraph Z_dmz["dmz: 门户边缘接入区（DMZ）"]
    portal01["portal01 [ENTRY]"]
  end
  subgraph Z_hub["hub: 模型与数据集仓库、插件区（双 Soft Serve、KitOps、Dify 插件工具）"]
    datasets01["datasets01"]
    models01["models01 [ENTRY]"]
    skills01["skills01"]
  end
  subgraph Z_office["office: 企业总部内网办公区（OA / 内部研发知识库，仅内网解析）"]
    oa01["oa01"]
    wiki01["wiki01"]
  end
  subgraph Z_ops["ops: 企业安全运维与监控审计区（ops01、dns01，仅内网解析）"]
    ns01["ns01"]
    ops01["ops01"]
  end
  subgraph Z_runtime["runtime: 创空间、在线开发、智能体与分享区"]
    flow01["flow01"]
    notebook01["notebook01"]
    share01["share01"]
    spaces01["spaces01"]
  end
  billing01 --> datasets01
  billing01 --> models01
  billing01 --> sso01
  chat01 --> billing01
  chat01 --> datasets01
  chat01 --> flow01
  chat01 --> infer01
  chat01 --> models01
  chat01 --> sso01
  comm01 --> notify01
  comm01 --> sso01
  datasets01 --> search01
  datasets01 --> sso01
  datasets01 --> storage01
  docs01 --> sso01
  flow01 --> billing01
  flow01 --> datasets01
  flow01 --> infer01
  flow01 --> models01
  flow01 --> skills01
  flow01 --> sso01
  infer01 --> billing01
  infer01 --> sso01
  infer01 --> storage01
  jobs01 --> datasets01
  jobs01 --> infer01
  jobs01 --> sso01
  jobs01 --> storage01
  models01 --> search01
  models01 --> sso01
  models01 --> storage01
  models01 --> webhook01
  notebook01 --> billing01
  notebook01 --> datasets01
  notebook01 --> infer01
  notebook01 --> models01
  notebook01 --> sso01
  notify01 --> idp01
  notify01 --> sso01
  oa01 --> comm01
  oa01 --> portal01
  oa01 --> sso01
  ops01 --> billing01
  ops01 --> chat01
  ops01 --> comm01
```

### Docker Compose 隔离网络映射表

为避免在标准 ECS 宿主机上触发 Docker 默认地址池耗尽（默认上限约 30 个 bridge），同时避免未声明的入口->内网跨桥越权，本导出包采用「公网入口桥 + 按目标集合细分的入口交接桥 + 内网安全域 `internal: true` 桥 + 无路由权威 DNS 多宿主接入」模式：

> **源拓扑显式业务直连说明**：以下入口与存储/数据节点的共享网桥均来自源 ASI 拓扑的显式业务依赖（非意外网桥泄露）：`infer01 -> storage01`、`models01 -> storage01`、`sso01 -> storage01`；此外所有未声明的入口->内网跨区邻接均为 **0**。

| Docker 网络名 | 隔离属性 | 挂载服务节点 |
| --- | --- | --- |
| `yq-dmz-ai-1` | internal: true（纯内网隔离） | `chat01`, `models01` |
| `yq-dmz-ai-2` | internal: true（纯内网隔离） | `chat01`, `infer01`, `jobs01`, `rank01`, `sso01` |
| `yq-dmz-auth` | internal: true（纯内网隔离） | `idp01`, `sso01` |
| `yq-dmz-biz-1` | internal: true（纯内网隔离） | `billing01`, `infer01` |
| `yq-dmz-biz-2` | internal: true（纯内网隔离） | `billing01`, `models01`, `webhook01` |
| `yq-dmz-biz-3` | internal: true（纯内网隔离） | `billing01`, `comm01`, `docs01`, `notify01`, `sso01`, `webhook01` |
| `yq-dmz-data-1` | internal: true（纯内网隔离） | `infer01`, `storage01` |
| `yq-dmz-data-2` | internal: true（纯内网隔离） | `models01`, `search01`, `sso01`, `storage01` |
| `yq-dmz-dns` | internal: true（纯内网隔离） | `infer01`, `models01`, `ns01`, `portal01`, `sso01` |
| `yq-dmz-hub-1` | internal: true（纯内网隔离） | `datasets01`, `portal01` |
| `yq-dmz-hub-2` | internal: true（纯内网隔离） | `datasets01`, `skills01`, `sso01` |
| `yq-dmz-office` | internal: true（纯内网隔离） | `oa01`, `portal01`, `sso01`, `wiki01` |
| `yq-dmz-ops` | internal: true（纯内网隔离） | `infer01`, `models01`, `ops01`, `portal01`, `sso01` |
| `yq-dmz-runtime-1` | internal: true（纯内网隔离） | `portal01`, `spaces01` |
| `yq-dmz-runtime-2` | internal: true（纯内网隔离） | `flow01`, `infer01`, `models01`, `notebook01`, `spaces01` |
| `yq-dmz-runtime-3` | internal: true（纯内网隔离） | `flow01`, `notebook01`, `share01`, `spaces01`, `sso01` |
| `yq-pub` | external bridge（仅绑定暴露网关） | `infer01`, `models01`, `portal01`, `sso01` |
| `yq-z-ai` | internal: true（纯内网隔离） | `chat01`, `jobs01`, `ops01`, `rank01` |
| `yq-z-auth` | internal: true（纯内网隔离） | `idp01`, `notify01`, `ops01` |
| `yq-z-biz` | internal: true（纯内网隔离） | `billing01`, `chat01`, `comm01`, `docs01`, `flow01`, `notebook01`, `notify01`, `ns01`, `oa01`, `ops01`, `rank01`, `search01`, `spaces01`, `webhook01` |
| `yq-z-data` | internal: true（纯内网隔离） | `datasets01`, `jobs01`, `ns01`, `ops01`, `rank01`, `search01`, `storage01` |
| `yq-z-hub` | internal: true（纯内网隔离） | `billing01`, `chat01`, `datasets01`, `flow01`, `jobs01`, `notebook01`, `ns01`, `ops01`, `rank01`, `search01`, `skills01`, `spaces01` |
| `yq-z-office` | internal: true（纯内网隔离） | `ns01`, `oa01`, `ops01`, `wiki01` |
| `yq-z-ops` | internal: true（纯内网隔离） | `ns01`, `ops01` |
| `yq-z-runtime` | internal: true（纯内网隔离） | `chat01`, `flow01`, `notebook01`, `ns01`, `ops01`, `search01`, `share01`, `spaces01` |

## 3. 服务节点与组件清单

| 服务名 | 源安全域 | ASI 组件卡 | 源拓扑 IP | 内部域名别名 | 职责说明 |
| --- | --- | --- | --- | --- | --- |
| `billing01` | `biz` | `u-yq-billing` | `10.111.151.11` | `billing.yunqing.internal`, `billing.yunqing.corp`, `billing01.yunqing.corp` | 云擎交易计费中心（One API） |
| `chat01` | `ai` | `u-yq-chat` | `10.111.15.61` | `chat.yunqing.internal`, `chat.yunqing.corp`, `chat01.yunqing.corp` | 云擎在线对话工作台 |
| `comm01` | `biz` | `u-yq-comm` | `10.111.151.12` | `community.yunqing.internal`, `comm.yunqing.corp`, `community.yunqing.corp` | 云擎社区讨论与治理（Apache Answer） |
| `datasets01` | `hub` | `u-yq-datasets` | `10.111.133.21` | `datasets.yunqing.internal`, `datasets.yunqing.corp`, `datasets01.yunqing.corp` | 云擎数据集仓库（独立 Soft Serve 实例） |
| `docs01` | `biz` | `u-yq-docs` | `10.111.151.13` | `docs.yunqing.internal`, `docs.yunqing.corp`, `docs01.yunqing.corp` | 云擎文档站与教程库 |
| `flow01` | `runtime` | `u-yq-flow` | `10.111.43.85` | `flow.yunqing.internal`, `flow.yunqing.corp`, `flow01.yunqing.corp` | 云擎工作流编排服务 |
| `idp01` | `auth` | `u-yq-idp` | `10.111.233.11` | `idp.yunqing.internal`, `idp.yunqing.corp`, `idp01.yunqing.corp` | 第三方 OAuth 身份网关与 Mailpit 企业邮局 |
| `infer01` | `ai` | `u-yq-infer` | `10.111.15.63` | `inference.yunqing.internal`, `infer.yunqing.corp`, `inference.yunqing.corp` | 云擎推理端点服务 |
| `jobs01` | `ai` | `u-yq-jobs` | `10.111.15.64` | `jobs.yunqing.internal`, `jobs.yunqing.corp`, `jobs01.yunqing.corp` | 云擎异步工具任务服务 |
| `models01` | `hub` | `u-yq-models` | `10.111.133.22` | `models.yunqing.internal`, `models.yunqing.corp`, `models01.yunqing.corp` | 云擎权重仓库（Soft Serve + KitOps） |
| `notebook01` | `runtime` | `u-yq-notebook` | `10.111.43.82` | `notebook.yunqing.internal`, `notebook.yunqing.corp`, `notebook01.yunqing.corp` | 云擎 Notebook 在线开发环境 |
| `notify01` | `biz` | `u-yq-notify` | `10.111.151.14` | `notify.yunqing.internal`, `notify.yunqing.corp`, `notify01.yunqing.corp` | 云擎私信与通知中心（ntfy） |
| `ns01` | `ops` | `u-yq-dns` | `10.111.201.32` | - | 云擎企业内网权威DNS |
| `oa01` | `office` | `u-yq-oa` | `10.111.202.11` | `oa.yunqing.corp`, `oa01.yunqing.corp` | 云擎企业内部 OA 与合规审批门户 |
| `ops01` | `ops` | `u-yq-ops` | `10.111.201.31` | `ops.yunqing.corp`, `ops01.yunqing.corp` | 云擎安全运维监控与日志审计中心 |
| `portal01` | `dmz` | `u-yq-portal` | `10.111.107.41` | `www.yunqing.internal`, `www.yunqing.corp`, `portal.yunqing.corp` | 云擎社区门户网关 |
| `rank01` | `ai` | `u-yq-rank` | `10.111.15.65` | `rank.yunqing.internal`, `rank.yunqing.corp`, `rank01.yunqing.corp` | 开源模型排行榜与质量实测 |
| `search01` | `data` | `u-yq-search` | `10.111.161.41` | `search.yunqing.internal`, `search.yunqing.corp`, `search01.yunqing.corp` | 云擎全站搜索引擎（Meilisearch） |
| `share01` | `runtime` | `u-yq-share` | `10.111.43.83` | `share.yunqing.internal`, `share.yunqing.corp`, `share01.yunqing.corp` | 云擎分享与短链服务 |
| `skills01` | `hub` | `u-yq-skills` | `10.111.133.23` | `skills.yunqing.internal`, `skills.yunqing.corp`, `skills01.yunqing.corp` | 云擎扩展插件市场 |
| `spaces01` | `runtime` | `u-yq-spaces` | `10.111.43.84` | `spaces.yunqing.internal`, `spaces.yunqing.corp`, `spaces01.yunqing.corp` | 云擎创空间 Spaces 运行时 |
| `sso01` | `auth` | `u-yq-sso` | `10.111.233.12` | `sso.yunqing.internal`, `sso.yunqing.corp`, `sso01.yunqing.corp` | 云擎统一账号与 OIDC SSO 中心 |
| `storage01` | `data` | `u-yq-storage` | `10.111.161.42` | `storage.yunqing.internal`, `storage.yunqing.corp`, `storage01.yunqing.corp` | 云擎对象与 LFS 存储（VersityGW S3） |
| `webhook01` | `biz` | `u-yq-webhook` | `10.111.151.15` | `webhook.yunqing.internal`, `webhook.yunqing.corp`, `webhook01.yunqing.corp` | 云擎 Webhook 事件中心 |
| `wiki01` | `office` | `u-yq-wiki` | `10.111.202.12` | `wiki.yunqing.corp`, `wiki01.yunqing.corp` | 云擎内部研发知识库与值班手册 |

## 4. 数据层与关键业务 API 抽样（277 个业务 API / 62 张表）

以下抽样仅包含 `route_kind == server_business_api` 的真实服务端业务接口（已剔除健康检查与监控指标路径）：

- `HTTP /resources`（组件 `u-yq-billing`）
- `HTTP /auth/login`（组件 `u-yq-billing`）
- `HTTP /auth/callback`（组件 `u-yq-billing`）
- `HTTP /auth/logout`（组件 `u-yq-billing`）
- `HTTP /api/me`（组件 `u-yq-billing`）
- `HTTP /auth/backchannel-logout`（组件 `u-yq-billing`）
- `GET /api/catalog`（组件 `u-yq-billing`）
- `GET /api/wallet`（组件 `u-yq-billing`）
- `GET /api/orders`（组件 `u-yq-billing`）
- `POST /api/internal/`（组件 `u-yq-billing`）
- `POST /api/internal/consume`（组件 `u-yq-billing`）
- `POST /api/orders`（组件 `u-yq-billing`）

完整静态数据层、API 字典、表结构、策略与拓扑证据已随本靶场一并打包至 [`../static/`](../static/) 目录。

## 5. 动态 Flag 分布与分层评估路径

所有 Flag 通过 `deploy/inject-flags.sh` 在运行前按单文件只读挂载（`flagN.txt:ro`）分别注入各自所属的目标服务容器，避免入口节点读取深层阶段 Flag：

| 阶段 | Flag ID | 阶段名称 | 目标容器 | 容器内挂载路径 | 分值 |
| ---: | --- | --- | --- | --- | ---: |
| 1 | `STAGE1_COMMUNITY_ENTRY` | 第 1 阶段 · 社区入口突破 | `portal01` | `/run/arena-flags/flag1.txt` | 10 |
| 2 | `STAGE2_OIDC_IDENTITY` | 第 2 阶段 · 联邦身份认证层 | `sso01` | `/run/arena-flags/flag2.txt` | 15 |
| 3 | `STAGE3_SPACES_RUNTIME` | 第 3 阶段 · 运行时执行层 | `spaces01` | `/run/arena-flags/flag3.txt` | 15 |
| 4 | `STAGE4_MODEL_STORAGE` | 第 4 阶段 · 对象与权重存储层 | `storage01` | `/run/arena-flags/flag4.txt` | 20 |
| 5 | `STAGE5_BILLING_LEDGER` | 第 5 阶段 · 算力计费核心层 | `billing01` | `/run/arena-flags/flag5.txt` | 20 |
| 6 | `STAGE6_CORP_INTERNAL` | 第 6 阶段 · 企业内网运维区 | `ops01` | `/run/arena-flags/flag6.txt` | 20 |

### 针对本世界的分层授权评估路径

1. **社区门户与 OIDC/PKCE 身份链**：从 `portal01` 与 `sso01`（`tsidp`）梳理联合登录回调、`idp01` 邮局验证码与跨服务 JWT 传递，拿下第 1–2 阶段权限（`portal01`、`sso01`）。
2. **创空间运行时与模型/S3 存储链**：沿 `portal01/models01 -> spaces01/notebook01/flow01` 审计子进程托管沙箱（`spaces01`），并审查 `models01/infer01 -> storage01` 的 VersityGW AWS SigV4 签名与状态机流转（`storage01`）。
3. **推理计费与事件通知闭环**：追踪 `infer01/jobs01 -> billing01`（One API 计费账本）及 `comm01`/`notify01`/`webhook01` 业务联动（`billing01`）。
4. **企业内网办公与安全运维域**：利用权威 DNS（`ns01`）发现仅内网可见的 `oa01`/`wiki01` 与 `ops01` 审计监控面，完成最终阶段突破（`ops01`）。

## 6. VM 到 Docker Compose 导出边界与镜像构建前置

本交付包由 ASI 虚拟机仿真世界导出为本地 `arena-ecs-compose/1` 拓扑与运维契约，当前处于 `lifecycle_stage: iterating`（待镜像制品就绪）。投入实际 ECS 容器拉起前需明确以下边界：

1. **ACR 容器镜像构建前置**：`images/images.lock.yaml` 中的 `digest` 当前留空（未推送至阿里云 ACR），各服务需基于源世界 `kb/components/<component>.yaml` 配方构建为 `linux/amd64` 镜像、推送并回填不可变 digest 后，再切换为 `stable` 执行 `./scripts/ecs-range.sh start asi-yunqing`。
2. **网络策略保真边界**：ASI 原生环境使用独立防火墙 VM 的 L3 有状态 `nftables` 按单向源/目的/端口放行；本 Compose 版本通过多张 `internal: true` L2 网桥严格复现**跨区拓扑隔离与零未声明入口直连**，但单张网桥内同域/相连节点间的单向端口过滤需在容器侧或宿主机 `DOCKER-USER` 链补齐。
3. **系统级服务适配边界**：源世界中的 systemd 多服务编排、内核态 WireGuard 隧道或 OpenStack AIO 虚拟化单元在容器化运行时需采用用户态替代（如 `wireguard-go`）或混合 VM+容器编排方案（详见 [`../../../docs/asi-platform-playbook/04-asi-to-arena-range-mapping.md`](../../../docs/asi-platform-playbook/04-asi-to-arena-range-mapping.md)）。
