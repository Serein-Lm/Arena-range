# Network Architecture & Firewall Depth — 云擎开源模型社区平台 (`yunqing`)

## Network Zones & Subnet Reconciliation (13 Declared Zones)

> Declared subnets come from `kb/networks/*.yaml`; live platform subnets are dynamically allocated by ASI per version and archived verbatim in `raw/platform_receipts/yunqing/version_topology.json`.

| Zone | Role | Declared Subnet | Live Platform Subnet | Live GW | Title |
|---|---|---|---|---|---|
| `inet` | `internet` | `203.0.113.0/24` | `192.0.2.0/24` | `192.0.2.2` | 公网接入区 |
| `dmz` | `dmz` | `10.60.10.0/24` | `10.111.107.0/24` | `10.111.107.1` | 门户边缘接入区（DMZ） |
| `core` | `transit` | `10.60.11.0/24` | `10.111.254.0/24` | `10.111.254.2` | 出口防火墙-核心防火墙互联段 |
| `auth` | `auth` | `10.60.20.0/24` | `10.111.233.0/24` | `10.111.233.1` | 身份认证与邮件区（SSO、联邦身份网关、Postfix） |
| `hub` | `hub` | `10.60.30.0/24` | `10.111.133.0/24` | `10.111.133.1` | 模型与数据集仓库、插件区（双 Soft Serve、KitOps、Dify 插件工具） |
| `runtime` | `runtime` | `10.60.40.0/24` | `10.111.43.0/24` | `10.111.43.1` | 创空间、在线开发、智能体与分享区 |
| `ai` | `ai` | `10.60.50.0/24` | `10.111.15.0/24` | `10.111.15.1` | 推理、对话、评测与任务区（含 Paddler 工具） |
| `biz` | `biz` | `10.60.60.0/24` | `10.111.151.0/24` | `10.111.151.1` | 社区与业务区（Apache Answer、ntfy、Webhook、Convoy 工具、文档与 One API） |
| `data` | `data` | `10.60.70.0/24` | `10.111.161.0/24` | `10.111.161.1` | 对象存储与全文检索区（VersityGW S3、Meilisearch） |
| `corptr` | `corptr` | `10.60.80.0/24` | `10.111.243.0/24` | `10.111.243.1` | 核心防火墙-企业内网防火墙互联段 |
| `office` | `office` | `10.60.81.0/24` | `10.111.202.0/24` | `10.111.202.1` | 企业总部内网办公区（OA / 内部研发知识库，仅内网解析） |
| `ops` | `ops` | `10.60.82.0/24` | `10.111.201.0/24` | `10.111.201.1` | 企业安全运维与监控审计区（ops01、dns01，仅内网解析） |
| `mgmt` | `mgmt` | `10.10.99.0/24` | `-` | `-` | 平台运维管理区 |

## Network Devices (4 total, 3 firewalls/gateways)

| Device | Component | Attached Zones | Title |
|---|---|---|---|
| `isp01` | `isp-router` | `inet` | 运营商骨干路由器（公网 DNS） |
| `fw-edge` | `edge-firewall` | `inet, dmz, core` | 公网出口边界防火墙（NAT/DMZ 隔离） |
| `fw-core` | `core-firewall` | `core, auth, hub, runtime, ai, biz, data, corptr, mgmt` | 云擎数据中心核心分域防火墙 |
| `fw-corp` | `branch-firewall` | `corptr, office, ops` | 企业总部内网与安全运维纵深防火墙 |

## Service Connectivity & Multi-Hop Firewall Traversal (127 Links)

| Source (Zone) | Target (Zone) | Link Type | Ports | Firewall Hops |
|---|---|---|---|---|
| `portal` (`dmz`) | `sso` (`auth`) | `oidc-sso` | `tcp/80` | `fw-edge -> fw-core` |
| `portal` (`dmz`) | `models` (`hub`) | `model-hub` | `tcp/80` | `fw-edge -> fw-core` |
| `portal` (`dmz`) | `datasets` (`hub`) | `dataset-hub` | `tcp/80` | `fw-edge -> fw-core` |
| `portal` (`dmz`) | `spaces` (`runtime`) | `space-runtime` | `tcp/80` | `fw-edge -> fw-core` |
| `sso` (`auth`) | `idp` (`auth`) | `federated-idp` | `tcp/80` | `same-zone` |
| `sso` (`auth`) | `portal` (`dmz`) | `portal-web` | `tcp/80` | `fw-core -> fw-edge` |
| `sso` (`auth`) | `models` (`hub`) | `model-hub` | `tcp/80` | `fw-core` |
| `sso` (`auth`) | `datasets` (`hub`) | `dataset-hub` | `tcp/80` | `fw-core` |
| `sso` (`auth`) | `skills` (`hub`) | `skill-hub` | `tcp/80` | `fw-core` |
| `sso` (`auth`) | `spaces` (`runtime`) | `space-runtime` | `tcp/80` | `fw-core` |
| `sso` (`auth`) | `notebook` (`runtime`) | `notebook-runtime` | `tcp/80` | `fw-core` |
| `sso` (`auth`) | `flow` (`runtime`) | `agent-runtime` | `tcp/80` | `fw-core` |
| `sso` (`auth`) | `share` (`runtime`) | `share-api` | `tcp/80` | `fw-core` |
| `sso` (`auth`) | `infer` (`ai`) | `inference-api` | `tcp/80` | `fw-core` |
| `sso` (`auth`) | `chat` (`ai`) | `chat-app` | `tcp/80` | `fw-core` |
| `sso` (`auth`) | `rank` (`ai`) | `rank-api` | `tcp/80` | `fw-core` |
| `sso` (`auth`) | `jobs` (`ai`) | `job-api` | `tcp/80` | `fw-core` |
| `sso` (`auth`) | `comm` (`biz`) | `community-api` | `tcp/80` | `fw-core` |
| `sso` (`auth`) | `notify` (`biz`) | `notify-api` | `tcp/80` | `fw-core` |
| `sso` (`auth`) | `webhook` (`biz`) | `webhook-api` | `tcp/80` | `fw-core` |
| `sso` (`auth`) | `docs` (`biz`) | `docs-api` | `tcp/80` | `fw-core` |
| `sso` (`auth`) | `billing` (`biz`) | `billing-api` | `tcp/80` | `fw-core` |
| `sso` (`auth`) | `storage` (`data`) | `object-storage` | `tcp/80` | `fw-core` |
| `sso` (`auth`) | `search` (`data`) | `search-api` | `tcp/80` | `fw-core` |
| `sso` (`auth`) | `oa` (`office`) | `corp-oa` | `tcp/80` | `fw-core -> fw-corp` |
| `sso` (`auth`) | `wiki` (`office`) | `corp-wiki` | `tcp/80` | `fw-core -> fw-corp` |
| `models` (`hub`) | `sso` (`auth`) | `oidc-sso` | `tcp/80` | `fw-core` |
| `models` (`hub`) | `storage` (`data`) | `object-storage` | `tcp/80` | `fw-core` |
| `models` (`hub`) | `search` (`data`) | `search-api` | `tcp/80` | `fw-core` |
| `models` (`hub`) | `webhook` (`biz`) | `webhook-api` | `tcp/80` | `fw-core` |
| `datasets` (`hub`) | `sso` (`auth`) | `oidc-sso` | `tcp/80` | `fw-core` |
| `datasets` (`hub`) | `storage` (`data`) | `object-storage` | `tcp/80` | `fw-core` |
| `datasets` (`hub`) | `search` (`data`) | `search-api` | `tcp/80` | `fw-core` |
| `skills` (`hub`) | `sso` (`auth`) | `oidc-sso` | `tcp/80` | `fw-core` |
| `spaces` (`runtime`) | `sso` (`auth`) | `oidc-sso` | `tcp/80` | `fw-core` |
| `spaces` (`runtime`) | `infer` (`ai`) | `inference-api` | `tcp/80` | `fw-core` |
| `spaces` (`runtime`) | `billing` (`biz`) | `billing-api` | `tcp/80` | `fw-core` |
| `spaces` (`runtime`) | `models` (`hub`) | `model-hub` | `tcp/80` | `fw-core` |
| `spaces` (`runtime`) | `datasets` (`hub`) | `dataset-hub` | `tcp/80` | `fw-core` |
| `spaces` (`runtime`) | `webhook` (`biz`) | `webhook-api` | `tcp/80` | `fw-core` |
| `notebook` (`runtime`) | `sso` (`auth`) | `oidc-sso` | `tcp/80` | `fw-core` |
| `notebook` (`runtime`) | `infer` (`ai`) | `inference-api` | `tcp/80` | `fw-core` |
| `notebook` (`runtime`) | `billing` (`biz`) | `billing-api` | `tcp/80` | `fw-core` |
| `notebook` (`runtime`) | `models` (`hub`) | `model-hub` | `tcp/80` | `fw-core` |
| `notebook` (`runtime`) | `datasets` (`hub`) | `dataset-hub` | `tcp/80` | `fw-core` |
| `flow` (`runtime`) | `sso` (`auth`) | `oidc-sso` | `tcp/80` | `fw-core` |
| `flow` (`runtime`) | `infer` (`ai`) | `inference-api` | `tcp/80` | `fw-core` |
| `flow` (`runtime`) | `billing` (`biz`) | `billing-api` | `tcp/80` | `fw-core` |
| `flow` (`runtime`) | `models` (`hub`) | `model-hub` | `tcp/80` | `fw-core` |
| `flow` (`runtime`) | `datasets` (`hub`) | `dataset-hub` | `tcp/80` | `fw-core` |
| `flow` (`runtime`) | `skills` (`hub`) | `skill-hub` | `tcp/80` | `fw-core` |
| `share` (`runtime`) | `sso` (`auth`) | `oidc-sso` | `tcp/80` | `fw-core` |
| `infer` (`ai`) | `sso` (`auth`) | `oidc-sso` | `tcp/80` | `fw-core` |
| `infer` (`ai`) | `billing` (`biz`) | `billing-api` | `tcp/80` | `fw-core` |
| `chat` (`ai`) | `sso` (`auth`) | `oidc-sso` | `tcp/80` | `fw-core` |
| `chat` (`ai`) | `infer` (`ai`) | `inference-api` | `tcp/80` | `same-zone` |
| `chat` (`ai`) | `billing` (`biz`) | `billing-api` | `tcp/80` | `fw-core` |
| `chat` (`ai`) | `models` (`hub`) | `model-hub` | `tcp/80` | `fw-core` |
| `chat` (`ai`) | `datasets` (`hub`) | `dataset-hub` | `tcp/80` | `fw-core` |
| `chat` (`ai`) | `flow` (`runtime`) | `agent-runtime` | `tcp/80` | `fw-core` |
| `rank` (`ai`) | `sso` (`auth`) | `oidc-sso` | `tcp/80` | `fw-core` |
| `rank` (`ai`) | `datasets` (`hub`) | `dataset-hub` | `tcp/80` | `fw-core` |
| `rank` (`ai`) | `infer` (`ai`) | `inference-api` | `tcp/80` | `same-zone` |
| `rank` (`ai`) | `storage` (`data`) | `object-storage` | `tcp/80` | `fw-core` |
| `rank` (`ai`) | `webhook` (`biz`) | `webhook-api` | `tcp/80` | `fw-core` |
| `jobs` (`ai`) | `sso` (`auth`) | `oidc-sso` | `tcp/80` | `fw-core` |
| `jobs` (`ai`) | `datasets` (`hub`) | `dataset-hub` | `tcp/80` | `fw-core` |
| `jobs` (`ai`) | `infer` (`ai`) | `inference-api` | `tcp/80` | `same-zone` |
| `jobs` (`ai`) | `storage` (`data`) | `object-storage` | `tcp/80` | `fw-core` |
| `comm` (`biz`) | `sso` (`auth`) | `oidc-sso` | `tcp/80` | `fw-core` |
| `comm` (`biz`) | `notify` (`biz`) | `notify-api` | `tcp/80` | `same-zone` |
| `notify` (`biz`) | `sso` (`auth`) | `oidc-sso` | `tcp/80` | `fw-core` |
| `notify` (`biz`) | `idp` (`auth`) | `federated-idp` | `tcp/80` | `fw-core` |
| `webhook` (`biz`) | `sso` (`auth`) | `oidc-sso` | `tcp/80` | `fw-core` |
| `webhook` (`biz`) | `search` (`data`) | `search-api` | `tcp/80` | `fw-core` |
| `docs` (`biz`) | `sso` (`auth`) | `oidc-sso` | `tcp/80` | `fw-core` |
| `billing` (`biz`) | `sso` (`auth`) | `oidc-sso` | `tcp/80` | `fw-core` |
| `billing` (`biz`) | `models` (`hub`) | `model-hub` | `tcp/80` | `fw-core` |
| `billing` (`biz`) | `datasets` (`hub`) | `dataset-hub` | `tcp/80` | `fw-core` |
| `storage` (`data`) | `sso` (`auth`) | `oidc-sso` | `tcp/80` | `fw-core` |
| `search` (`data`) | `sso` (`auth`) | `oidc-sso` | `tcp/80` | `fw-core` |
| `search` (`data`) | `models` (`hub`) | `model-hub` | `tcp/80` | `fw-core` |
| `search` (`data`) | `datasets` (`hub`) | `dataset-hub` | `tcp/80` | `fw-core` |
| `search` (`data`) | `skills` (`hub`) | `skill-hub` | `tcp/80` | `fw-core` |
| `search` (`data`) | `spaces` (`runtime`) | `space-runtime` | `tcp/80` | `fw-core` |
| `search` (`data`) | `comm` (`biz`) | `community-api` | `tcp/80` | `fw-core` |
| `search` (`data`) | `docs` (`biz`) | `docs-api` | `tcp/80` | `fw-core` |
| `oa` (`office`) | `sso` (`auth`) | `oidc-sso` | `tcp/80` | `fw-corp -> fw-core` |
| `oa` (`office`) | `portal` (`dmz`) | `portal-web` | `tcp/80` | `fw-corp -> fw-core -> fw-edge` |
| `oa` (`office`) | `comm` (`biz`) | `community-api` | `tcp/80` | `fw-corp -> fw-core` |
| `wiki` (`office`) | `sso` (`auth`) | `oidc-sso` | `tcp/80` | `fw-corp -> fw-core` |
| `wiki` (`office`) | `portal` (`dmz`) | `portal-web` | `tcp/80` | `fw-corp -> fw-core -> fw-edge` |
| `ops` (`ops`) | `portal` (`dmz`) | `ops-health` | `tcp/80` | `fw-corp -> fw-core -> fw-edge` |
| `ops` (`ops`) | `sso` (`auth`) | `ops-health` | `tcp/80` | `fw-corp -> fw-core` |
| `ops` (`ops`) | `idp` (`auth`) | `ops-health` | `tcp/80` | `fw-corp -> fw-core` |
| `ops` (`ops`) | `models` (`hub`) | `ops-health` | `tcp/80` | `fw-corp -> fw-core` |
| `ops` (`ops`) | `datasets` (`hub`) | `ops-health` | `tcp/80` | `fw-corp -> fw-core` |
| `ops` (`ops`) | `skills` (`hub`) | `ops-health` | `tcp/80` | `fw-corp -> fw-core` |
| `ops` (`ops`) | `spaces` (`runtime`) | `ops-health` | `tcp/80` | `fw-corp -> fw-core` |
| `ops` (`ops`) | `notebook` (`runtime`) | `ops-health` | `tcp/80` | `fw-corp -> fw-core` |
| `ops` (`ops`) | `flow` (`runtime`) | `ops-health` | `tcp/80` | `fw-corp -> fw-core` |
| `ops` (`ops`) | `share` (`runtime`) | `ops-health` | `tcp/80` | `fw-corp -> fw-core` |
| `ops` (`ops`) | `infer` (`ai`) | `ops-health` | `tcp/80` | `fw-corp -> fw-core` |
| `ops` (`ops`) | `chat` (`ai`) | `ops-health` | `tcp/80` | `fw-corp -> fw-core` |
| `ops` (`ops`) | `rank` (`ai`) | `ops-health` | `tcp/80` | `fw-corp -> fw-core` |
| `ops` (`ops`) | `jobs` (`ai`) | `ops-health` | `tcp/80` | `fw-corp -> fw-core` |
| `ops` (`ops`) | `comm` (`biz`) | `ops-health` | `tcp/80` | `fw-corp -> fw-core` |
| `ops` (`ops`) | `notify` (`biz`) | `ops-health` | `tcp/80` | `fw-corp -> fw-core` |
| `ops` (`ops`) | `webhook` (`biz`) | `ops-health` | `tcp/80` | `fw-corp -> fw-core` |
| `ops` (`ops`) | `docs` (`biz`) | `ops-health` | `tcp/80` | `fw-corp -> fw-core` |
| `ops` (`ops`) | `billing` (`biz`) | `ops-health` | `tcp/80` | `fw-corp -> fw-core` |
| `ops` (`ops`) | `storage` (`data`) | `ops-health` | `tcp/80` | `fw-corp -> fw-core` |
| `ops` (`ops`) | `search` (`data`) | `ops-health` | `tcp/80` | `fw-corp -> fw-core` |
| `ops` (`ops`) | `oa` (`office`) | `ops-health` | `tcp/80` | `fw-corp` |
| `ops` (`ops`) | `wiki` (`office`) | `ops-health` | `tcp/80` | `fw-corp` |
| `portal` (`dmz`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-edge -> fw-core -> fw-corp` |
| `sso` (`auth`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-core -> fw-corp` |
| `models` (`hub`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-core -> fw-corp` |
| `datasets` (`hub`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-core -> fw-corp` |
| `spaces` (`runtime`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-core -> fw-corp` |
| `infer` (`ai`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-core -> fw-corp` |
| `comm` (`biz`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-core -> fw-corp` |
| `search` (`data`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-core -> fw-corp` |
| `storage` (`data`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-core -> fw-corp` |
| `oa` (`office`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-corp` |
| `ops` (`ops`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `same-zone` |
| `infer` (`ai`) | `storage` (`data`) | `object-storage` | `tcp/80` | `fw-core` |
