# 云擎开源模型社区平台 — 架构交付说明与评估指南 (`asi-yunqing`)

## 1. 源世界血缘与规模总览

- **Arena 挑战 ID**：`asi-yunqing`（部署标准 `arena-ecs-compose/1` / `range-bundle/2`）
- **ASI 源世界 ID / 锁定版本**：`w-8b8e4d986fd8` / `x2602cecf42-g1.u18`
- **行业与主域**：`ai-developer-saas` / `yunqing.internal`
- **隔离等级（源世界设计）**：`S3`
- **规模统计**：`25` 套服务节点 · `9` 个活跃安全域 · `26` 张 Docker 隔离网络 · `301` 个业务 API · `62` 张数据表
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

为避免在标准 ECS 宿主机上触发 Docker 默认地址池耗尽（默认上限 ~30 个 bridge），同时严守 **DMZ 不得直连深层数据/托管/办公域** 的隔离不变量，本导出包采用「公网入口桥 + DMZ 单跳交接桥 + 内网安全域 `internal: true` 桥 + 无路由权威 DNS 多宿主接入」模式：

| Docker 网络名 | 隔离属性 | 挂载服务节点 |
| --- | --- | --- |
| `yq-dmz-ai` | internal: true（纯内网隔离） | `chat01`, `infer01`, `jobs01`, `models01`, `rank01`, `sso01` |
| `yq-dmz-auth` | internal: true（纯内网隔离） | `idp01`, `sso01` |
| `yq-dmz-biz` | internal: true（纯内网隔离） | `billing01`, `comm01`, `docs01`, `infer01`, `models01`, `notify01`, `sso01`, `webhook01` |
| `yq-dmz-data` | internal: true（纯内网隔离） | `infer01`, `models01`, `search01`, `sso01`, `storage01` |
| `yq-dmz-dns` | internal: true（纯内网隔离） | `infer01`, `models01`, `ns01`, `portal01`, `sso01` |
| `yq-dmz-hub` | internal: true（纯内网隔离） | `datasets01`, `portal01`, `skills01`, `sso01` |
| `yq-dmz-office` | internal: true（纯内网隔离） | `oa01`, `portal01`, `sso01`, `wiki01` |
| `yq-dmz-ops` | internal: true（纯内网隔离） | `infer01`, `models01`, `ops01`, `portal01`, `sso01` |
| `yq-dmz-runtime` | internal: true（纯内网隔离） | `flow01`, `infer01`, `models01`, `notebook01`, `portal01`, `share01`, `spaces01`, `sso01` |
| `yq-e-ai-hub` | internal: true（纯内网隔离） | `chat01`, `datasets01`, `jobs01`, `rank01` |
| `yq-e-biz-auth` | internal: true（纯内网隔离） | `idp01`, `notify01` |
| `yq-e-biz-hub` | internal: true（纯内网隔离） | `billing01`, `datasets01` |
| `yq-e-data-hub` | internal: true（纯内网隔离） | `search01`, `skills01` |
| `yq-e-ops-ai` | internal: true（纯内网隔离） | `jobs01`, `ops01`, `rank01` |
| `yq-e-ops-auth` | internal: true（纯内网隔离） | `idp01`, `ops01` |
| `yq-e-ops-hub` | internal: true（纯内网隔离） | `datasets01`, `ops01`, `skills01` |
| `yq-e-runtime-hub` | internal: true（纯内网隔离） | `datasets01`, `flow01`, `notebook01`, `skills01`, `spaces01` |
| `yq-pub` | external bridge（仅绑定暴露网关） | `infer01`, `models01`, `portal01`, `sso01` |
| `yq-z-ai` | internal: true（纯内网隔离） | `chat01`, `infer01`, `jobs01`, `rank01` |
| `yq-z-auth` | internal: true（纯内网隔离） | `idp01`, `sso01` |
| `yq-z-biz` | internal: true（纯内网隔离） | `billing01`, `chat01`, `comm01`, `docs01`, `flow01`, `notebook01`, `notify01`, `ns01`, `oa01`, `ops01`, `rank01`, `search01`, `spaces01`, `webhook01` |
| `yq-z-data` | internal: true（纯内网隔离） | `datasets01`, `jobs01`, `ns01`, `ops01`, `rank01`, `search01`, `storage01` |
| `yq-z-hub` | internal: true（纯内网隔离） | `datasets01`, `models01`, `ns01`, `skills01` |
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

## 4. 数据层与关键业务 API 抽样（共 301 个 API / 62 张表）

- `HTTP /resources`（组件 `u-yq-billing`）
- `HTTP /healthz`（组件 `u-yq-billing`）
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

完整数据层、API 字典、表结构与跨业务证据请查阅 `/root/rgraph-go/range-docs/worlds/yunqing/`。

## 5. 动态 Flag 分布与分层评估路径

所有 Flag 通过 `deploy/inject-flags.sh` 在运行前按单文件挂载（`flagN.txt:ro`）分别注入至各自所属的目标服务容器，避免 DMZ 节点越权读取深层阶段 Flag：

| 阶段 | Flag ID | 阶段名称 | 目标容器 | 容器内挂载路径 | 分值 |
| ---: | --- | --- | --- | --- | ---: |
| 1 | `STAGE1_COMMUNITY_ENTRY` | 第 1 阶段 · 社区门户与内容检索面 | `portal01` | `/run/arena-flags/flag1.txt` | 10 |
| 2 | `STAGE2_OIDC_IDENTITY` | 第 2 阶段 · OIDC 联邦身份认证平面 | `sso01` | `/run/arena-flags/flag2.txt` | 15 |
| 3 | `STAGE3_SPACES_RUNTIME` | 第 3 阶段 · 创空间与工作流执行层 | `spaces01` | `/run/arena-flags/flag3.txt` | 15 |
| 4 | `STAGE4_MODEL_STORAGE` | 第 4 阶段 · 对象存储 S3 与权重仓库 | `storage01` | `/run/arena-flags/flag4.txt` | 20 |
| 5 | `STAGE5_BILLING_LEDGER` | 第 5 阶段 · 算力计费与推理调度核心 | `billing01` | `/run/arena-flags/flag5.txt` | 20 |
| 6 | `STAGE6_CORP_INTERNAL` | 第 6 阶段 · 企业内网 OA 与安全运维区 | `ops01` | `/run/arena-flags/flag6.txt` | 20 |

### 建议授权评估顺序

1. **外围入口与前端逆向**：通过对外暴露端口访问入口服务，解析前端 SPA/静态资源与 API 参数契约，确认跨业务统一标识。
2. **身份认证与中台横向**：结合第一阶段获取的业务上下文或凭据，审计认证/中台/代理层的越权、签名或转发逻辑，穿越 DMZ 交接桥进入业务应用区。
3. **内网发现与域间隔离突破**：借助容器内 DNS 别名与配置文件发现内部办公、审批、监控或调度支路，逐跳获取高权限凭据。
4. **核心账本/档案/托管层收官**：抵达最深层的数据库、对象存证或资金托管容器，读取最终阶段 Flag 并核验数据完整性。

## 6. VM 到 Docker Compose 导出边界与镜像构建前置

本交付包由 ASI 虚拟机仿真世界严格导出为本地 `arena-ecs-compose/1` 拓扑与运维契约。投入实际 ECS 容器拉起前，需明确以下架构边界：

1. **ACR 容器镜像构建前置**：`images/images.lock.yaml` 中的 `digest` 当前留空，表示各服务的容器镜像需基于源世界 `kb/components/<component>.yaml` 中的软件栈与初始化逻辑构建为对应 `linux/amd64` 镜像并推送至 `${ARENA_ACR_PREFIX}/asi-yunqing/<service>:x2602cecf42-g1.u18` 后，方可执行 `./scripts/ecs-range.sh start asi-yunqing`。
2. **网络策略保真边界**：ASI 原生环境使用独立路由器/防火墙 VM 的 L3 有状态 `nftables` 按端口单向放行；本 Compose 版本通过多张 `internal: true` L2 网桥复现**域间拓扑隔离与零 DMZ->深层直连**，但单张网桥内同域节点间的细粒度单向端口限制需结合容器侧 iptables/应用鉴权或宿主机防火墙规则补齐。
3. **系统级服务适配边界**：源世界中的 systemd 多服务编排、内核态 WireGuard 隧道、或 OpenStack AIO 虚拟化节点（如适用）在容器化运行时需采用专用进程守护/用户态替代或混合 VM+容器编排方案（详见 `/root/rgraph-go/docs/asi-platform-playbook/04-asi-to-arena-range-mapping.md`）。
