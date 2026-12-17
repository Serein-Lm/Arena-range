# Business Services Catalog — 云擎开源模型社区平台 (`yunqing`)

## External Published Entrypoints (21)
- `billing01` → `billing.yunqing.internal` (platform published FQDN: `billing.yunqing.internal`) (`source: world.yaml`)
- `chat01` → `chat.yunqing.internal` (platform published FQDN: `chat.yunqing.internal`) (`source: world.yaml`)
- `comm01` → `community.yunqing.internal` (platform published FQDN: `community.yunqing.internal`) (`source: world.yaml`)
- `datasets01` → `datasets.yunqing.internal` (platform published FQDN: `datasets.yunqing.internal`) (`source: world.yaml`)
- `docs01` → `docs.yunqing.internal` (platform published FQDN: `docs.yunqing.internal`) (`source: world.yaml`)
- `flow01` → `flow.yunqing.internal` (platform published FQDN: `flow.yunqing.internal`) (`source: world.yaml`)
- `idp01` → `idp.yunqing.internal` (platform published FQDN: `idp.yunqing.internal`) (`source: world.yaml`)
- `infer01` → `inference.yunqing.internal` (platform published FQDN: `inference.yunqing.internal`) (`source: world.yaml`)
- `jobs01` → `jobs.yunqing.internal` (platform published FQDN: `jobs.yunqing.internal`) (`source: world.yaml`)
- `models01` → `models.yunqing.internal` (platform published FQDN: `models.yunqing.internal`) (`source: world.yaml`)
- `notebook01` → `notebook.yunqing.internal` (platform published FQDN: `notebook.yunqing.internal`) (`source: world.yaml`)
- `notify01` → `notify.yunqing.internal` (platform published FQDN: `notify.yunqing.internal`) (`source: world.yaml`)
- `portal01` → `www.yunqing.internal` (platform published FQDN: `www.yunqing.internal`) (`source: world.yaml`)
- `rank01` → `rank.yunqing.internal` (platform published FQDN: `rank.yunqing.internal`) (`source: world.yaml`)
- `search01` → `search.yunqing.internal` (platform published FQDN: `search.yunqing.internal`) (`source: world.yaml`)
- `share01` → `share.yunqing.internal` (platform published FQDN: `share.yunqing.internal`) (`source: world.yaml`)
- `skills01` → `skills.yunqing.internal` (platform published FQDN: `skills.yunqing.internal`) (`source: world.yaml`)
- `spaces01` → `spaces.yunqing.internal` (platform published FQDN: `spaces.yunqing.internal`) (`source: world.yaml`)
- `sso01` → `sso.yunqing.internal` (platform published FQDN: `sso.yunqing.internal`) (`source: world.yaml`)
- `storage01` → `storage.yunqing.internal` (platform published FQDN: `storage.yunqing.internal`) (`source: world.yaml`)
- `webhook01` → `webhook.yunqing.internal` (platform published FQDN: `webhook.yunqing.internal`) (`source: world.yaml`)

## All Service Roles & Nodes

| Role | Component | Zone | Count | Ports | Responsibility |
|---|---|---|---:|---|---|
| `billing` | `u-yq-billing` | `biz` | 1 | `tcp/80` | 云擎交易计费中心（One API） |
| `chat` | `u-yq-chat` | `ai` | 1 | `tcp/80` | 云擎在线对话工作台 |
| `comm` | `u-yq-comm` | `biz` | 1 | `tcp/80` | 云擎社区讨论与治理（Apache Answer） |
| `datasets` | `u-yq-datasets` | `hub` | 1 | `tcp/80` | 云擎数据集仓库（独立 Soft Serve 实例） |
| `dns` | `u-yq-dns` | `ops` | 1 | `udp/53,tcp/53,tcp/8053` | 云擎企业内网权威DNS |
| `docs` | `u-yq-docs` | `biz` | 1 | `tcp/80` | 云擎文档站与教程库 |
| `flow` | `u-yq-flow` | `runtime` | 1 | `tcp/80` | 云擎工作流编排服务 |
| `idp` | `u-yq-idp` | `auth` | 1 | `tcp/80` | 第三方 OAuth 身份网关与 Mailpit 企业邮局 |
| `infer` | `u-yq-infer` | `ai` | 1 | `tcp/80` | 云擎推理端点服务 |
| `jobs` | `u-yq-jobs` | `ai` | 1 | `tcp/80` | 云擎异步工具任务服务 |
| `models` | `u-yq-models` | `hub` | 1 | `tcp/80` | 云擎权重仓库（Soft Serve + KitOps） |
| `notebook` | `u-yq-notebook` | `runtime` | 1 | `tcp/80` | 云擎 Notebook 在线开发环境 |
| `notify` | `u-yq-notify` | `biz` | 1 | `tcp/80` | 云擎私信与通知中心（ntfy） |
| `oa` | `u-yq-oa` | `office` | 1 | `tcp/80` | 云擎企业内部 OA 与合规审批门户 |
| `ops` | `u-yq-ops` | `ops` | 1 | `tcp/80` | 云擎安全运维监控与日志审计中心 |
| `portal` | `u-yq-portal` | `dmz` | 1 | `tcp/80` | 云擎社区门户网关 |
| `rank` | `u-yq-rank` | `ai` | 1 | `tcp/80` | 开源模型排行榜与质量实测 |
| `search` | `u-yq-search` | `data` | 1 | `tcp/80` | 云擎全站搜索引擎（Meilisearch） |
| `share` | `u-yq-share` | `runtime` | 1 | `tcp/80` | 云擎分享与短链服务 |
| `skills` | `u-yq-skills` | `hub` | 1 | `tcp/80` | 云擎扩展插件市场 |
| `spaces` | `u-yq-spaces` | `runtime` | 1 | `tcp/80` | 云擎创空间 Spaces 运行时 |
| `sso` | `u-yq-sso` | `auth` | 1 | `tcp/80` | 云擎统一账号与 OIDC SSO 中心 |
| `storage` | `u-yq-storage` | `data` | 1 | `tcp/80` | 云擎对象与 LFS 存储（VersityGW S3） |
| `webhook` | `u-yq-webhook` | `biz` | 1 | `tcp/80` | 云擎 Webhook 事件中心 |
| `wiki` | `u-yq-wiki` | `office` | 1 | `tcp/80` | 云擎内部研发知识库与值班手册 |

## Open-Source Components & Fusion Levels

| Project | Component | Version | Stack | Level | Verification | Basis | Evidence |
|---|---|---|---|---|---|---|---|
| `Nginx` | `u-yq-billing` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-yq-billing.yaml:L38` |
| `Nginx` | `u-yq-chat` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-yq-chat.yaml:L37` |
| `Nginx` | `u-yq-comm` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-yq-comm.yaml:L38` |
| `Nginx` | `u-yq-datasets` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-yq-datasets.yaml:L39` |
| `BIND9` | `u-yq-dns` | `null` | C apt | **L3** | `confirmed` | `authoritative_bind9_dns_infrastructure` | `kb/components/u-yq-dns.yaml:L35` |
| `Nginx` | `u-yq-docs` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-yq-docs.yaml:L37` |
| `Nginx` | `u-yq-flow` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-yq-flow.yaml:L37` |
| `Nginx` | `u-yq-idp` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-yq-idp.yaml:L40` |
| `Postfix` | `u-yq-idp` | `null` | C apt | **L2** | `static_inferred` | `auxiliary_webhook_or_mail_sink` | `kb/components/u-yq-idp.yaml:L39` |
| `Nginx` | `u-yq-infer` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-yq-infer.yaml:L38` |
| `Nginx` | `u-yq-jobs` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-yq-jobs.yaml:L37` |
| `Nginx` | `u-yq-models` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-yq-models.yaml:L39` |
| `Nginx` | `u-yq-notebook` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-yq-notebook.yaml:L37` |
| `ntfy` | `u-yq-notify` | `2.38.3` | Go binary | **L3** | `confirmed` | `ntfy_runtime_or_api_integration` | `kb/components/u-yq-notify.yaml:L576` |
| `Nginx` | `u-yq-notify` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-yq-notify.yaml:L38` |
| `Nginx` | `u-yq-oa` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-yq-oa.yaml:L37` |
| `Nginx` | `u-yq-ops` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-yq-ops.yaml:L37` |
| `Nginx` | `u-yq-portal` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-yq-portal.yaml:L37` |
| `Nginx` | `u-yq-rank` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-yq-rank.yaml:L38` |
| `Meilisearch` | `u-yq-search` | `1.59.0` | Rust binary | **L3** | `confirmed` | `meilisearch_runtime_or_api_integration` | `kb/components/u-yq-search.yaml:L563` |
| `Nginx` | `u-yq-search` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-yq-search.yaml:L38` |
| `Nginx` | `u-yq-share` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-yq-share.yaml:L37` |
| `Nginx` | `u-yq-skills` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-yq-skills.yaml:L37` |
| `Nginx` | `u-yq-spaces` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-yq-spaces.yaml:L37` |
| `tsidp` | `u-yq-sso` | `0.0.21` | Go binary | **L1** | `confirmed` | `installed_binary_without_active_systemd_exec` | `kb/components/u-yq-sso.yaml:L914` |
| `Nginx` | `u-yq-sso` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-yq-sso.yaml:L37` |
| `VersityGW` | `u-yq-storage` | `1.11.0` | Go binary | **L3** | `confirmed` | `versitygw_runtime_or_api_integration` | `kb/components/u-yq-storage.yaml:L712` |
| `Nginx` | `u-yq-storage` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-yq-storage.yaml:L38` |
| `Convoy` | `u-yq-webhook` | `26.10.0` | Go binary | **L2** | `static_inferred` | `auxiliary_webhook_or_mail_sink` | `kb/components/u-yq-webhook.yaml:L501` |
| `Nginx` | `u-yq-webhook` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-yq-webhook.yaml:L37` |
| `Nginx` | `u-yq-wiki` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-yq-wiki.yaml:L37` |
