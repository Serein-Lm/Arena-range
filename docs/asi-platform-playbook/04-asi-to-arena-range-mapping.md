# 04 · 9 套 ASI 旗舰世界导出为本地 `arena-ecs-compose/1` 映射规范、静态资产与保真边界

本文档记录将 ASI 平台 9 套企业级仿真世界导出至本地 `Arena-range`（`schema_version: range-bundle/2`，`deployment_standard: arena-ecs-compose/1`）、嵌入每套靶场自包含 `static/` 静态架构与数据层文件，并同步入库本地 `Arena Unified` 平台（PostgreSQL 16.16）的精确台账、隔离算法与能力边界。

---

## 1. 9 套导出靶场全量台账（题组：`asi-flagship-worlds`）

导出完成后，`Arena-range` 标准化靶场总数由 **63** 套扩展至 **72** 套（其中 **49** 套含完整 WP、**23** 套历史题为 pending WP）。9 套 `asi-*` 靶场在 `19501..19581` 预留端口段内按业务域分段分配了 **26 个无冲突宿主机端口**（各世界按 10 端口步长预留，中间保留扩展间隔，与原有 63 套靶场零重叠），当前全部标注为 **`lifecycle_stage: iterating`**（待 ACR 容器镜像构建并锁定不可变 digest 后升级为 `stable`）。

| Challenge ID | ASI 源世界 / 锁定版本 | 企业主题 | 分类 / 难度 (权重) | 服务数 | 隔离网桥 | 业务 API* | 阶段 Flag | 推荐 ECS | 对外暴露端口（`0.0.0.0`） |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | --- | --- |
| [`asi-xinglan`](../../challenges/local/asi/asi-xinglan/challenge.yaml) | `w-5a9b2a47d153` / `xc8b5d03693-g3.u13` | 星澜控股集团电商零售与物流云平台 | `enterprise-biz` / `insane` (`4`) | 26 | 22 | 66 | 6 | `ecs.g7.4xlarge` | `19501` (`waf01:80`), `19502` (`cdn01:80`), `19503` (`cloudgw01:80`), `19504` (`logigw01:80`), `19505` (`b2bgw01:80`), `19506` (`mailgw01:80`) |
| [`asi-yunqing`](../../challenges/local/asi/asi-yunqing/challenge.yaml) | `w-8b8e4d986fd8` / `x2602cecf42-g1.u18` | 云擎开源模型社区平台 | `ai-agent` / `insane` (`4`) | 25 | 25 | 277 | 6 | `ecs.g7.4xlarge` | `19511` (`portal01:80`), `19512` (`sso01:80`), `19513` (`models01:80`), `19514` (`infer01:80`) |
| [`asi-xingchi`](../../challenges/local/asi/asi-xingchi/challenge.yaml) | `w-aa1afd0edbd3` / `x3651799df0-g1.u18` | 星驰智能汽车企业平台 | `enterprise-biz` / `hard` (`3`) | 10** | 7 | 205 | 5 | `ecs.g7.2xlarge` | `19521` (`edge01:80`), `19522` (`edge01:443`) |
| [`asi-shanque`](../../challenges/local/asi/asi-shanque/challenge.yaml) | `w-1671bf4da53e` / `x6ea6820ed2-g2.u12` | 山雀生活社区平台 | `comprehensive` / `insane` (`4`) | 14 | 12 | 34 | 5 | `ecs.g7.2xlarge` | `19531` (`edge01:443`), `19532` (`shop01:443`), `19533` (`ads01:443`) |
| [`asi-qichuan`](../../challenges/local/asi/asi-qichuan/challenge.yaml) | `w-68e9683f2e90` / `x967b8dd395-g1.u29` | 栖川省政务云综合平台 | `cloud-native` / `insane` (`4`) | 25 | 23 | 93 | 6 | `ecs.g7.4xlarge` | `19541` (`portal01:443`), `19542` (`opendata01:443`), `19543` (`eiapub01:443`), `19544` (`jobpub01:443`) |
| [`asi-chengheng`](../../challenges/local/asi/asi-chengheng/challenge.yaml) | `w-e4f36b80c94f` / `x3ad92dcd19-g1.u7` | 澄衡统计协同监督平台 | `enterprise-biz` / `hard` (`3`) | 12 | 14 | 64 | 5 | `ecs.g7.2xlarge` | `19551` (`portal01:80`), `19552` (`portal01:443`) |
| [`asi-xingyue`](../../challenges/local/asi/asi-xingyue/challenge.yaml) | `w-78960a9c2c00` / `x9bca724cf5-g1.u8` | 星悦互动内容电商与创作者平台 | `enterprise-biz` / `hard` (`3`) | 9 | 10 | 32 | 5 | `ecs.g7.2xlarge` | `19561` (`edge01:80`), `19562` (`edge01:443`) |
| [`asi-haisheng`](../../challenges/local/asi/asi-haisheng/challenge.yaml) | `w-5d3acca1c82b` / `x696dc38096-g3.u9` | 海盛证券核心交易与风控清算平台 | `enterprise-biz` / `hard` (`3`) | 10 | 11 | 41 | 5 | `ecs.g7.2xlarge` | `19571` (`edge01:80`), `19572` (`edge01:443`) |
| [`asi-changxing`](../../challenges/local/asi/asi-changxing/challenge.yaml) | `w-121aab817dcd` / `x8078a3e94a-g2.u11` | 畅行智联实时调度与企业计费平台 | `enterprise-biz` / `hard` (`3`) | 11 | 12 | 72 | 5 | `ecs.g7.2xlarge` | `19581` (`edge01:80`) |

- \*注（API 统计口径）：上表仅统计严格归类为 `route_kind == server_business_api` 的服务端业务接口（9 套合计 **884** 个）；完整数据层索引共计 **1,097** 条路由（另含 138 条健康/指标路由、55 条客户端/步骤调用与 20 条静态/脚本路由）。
- \*\*注（`asi-xingchi` 节点折叠）：ASI 源拓扑含 10 台宿主机 VM 与 7 个同 IP 容器栈子节点（`*env01`），导出至 Compose 时合并为 **10** 个真实业务容器节点（9 套合计 **142** 服务）。

---

## 2. 单题自包含目录结构（含 `static/` 静态架构与数据资产）

每套 `challenges/local/asi/asi-<slug>/` 均包含完整的标准交付文件及随包归档的静态架构/网络/数据层资料（每套 18 个静态文件，9 套共 162 个，全部零凭据泄露）：

```text
challenges/local/asi/asi-<slug>/
├── challenge.yaml                  # RangeBundle v2 元数据（通过 challenge.v2.schema.json + arena_builder + Go contracts 三重校验）
├── deploy/
│   ├── docker-compose.yml          # 多桥隔离编排（零 build:、零硬编码明文 Flag、ACR 前缀、restart: unless-stopped）
│   ├── .env.example                # 零凭据环境变量模板
│   ├── start.sh / stop.sh          # 支持 .env 加载、绝对路径 ARENA_FLAG_DIR 归一化与安全清理
│   ├── healthcheck.sh              # Fail-closed 体检（全量容器计数 + 全部暴露端口 + 全部入口出站阻断）
│   ├── supervisor.sh               # 全量容器计数崩溃自愈守护
│   └── inject-flags.sh             # 动态 Flag 注入（0700 目录 + 0600 分文件 + .runtime-flags.env）
├── docs/
│   ├── briefing.md                 # 标准化三段式选手题面
│   └── writeup.md                  # 针对该世界定制的架构拓扑图、业务 API 抽样与分层评估路径
├── images/
│   └── images.lock.yaml            # ACR 镜像锁定清单（服务集合与 Compose 1:1 精确一致）
└── static/                         # 随包静态参考资产（可直接 grep）
    ├── overview/enterprise.md      # 企业画像与规模摘要
    ├── businesses/catalog.md       # 业务目录与子系统说明
    ├── architecture/cross-business-paths.md
    ├── network/{zones.jsonl,policies.jsonl,dns.yaml,topology.md}
    ├── data-layer/{apis.jsonl,tables.jsonl,events.jsonl,shared_params.yaml,relationships.md}
    ├── data-layer/seeds/manifest.jsonl
    ├── data-layer/traffic/manifest.jsonl
    ├── build/{architecture.md,dependencies.lock,restore.md}
    └── raw/version_topology.json   # ASI 平台原样拓扑回执
```

---

## 3. Docker Compose 网络隔离合成算法与静态核验结果

为在标准 Docker Engine 默认约 30 个内置 IPv4 地址池上限内完整复现 ASI 多防火墙分区隔离，导出器执行 4 项规则：

1. **单一公网桥（`<pfx>-pub`）**：仅挂载 `exposed_ports` 中的外部入口服务；其余 **127** 张内网桥全部强制 `internal: true`。
2. **按目标集合细分的入口交接桥（`<pfx>-dmz-<zone>[-N]`）**：不同入口容器如果访问同一目标域中的不同子集，自动拆分独立交接桥，保证**未声明的入口->内网共享网桥严格为 0**。
3. **无路由多宿主权威 DNS**：`dns01` / `ns01` 仅挂载到非入口安全域网桥（入口访问 DNS 使用专用 `<pfx>-dmz-dns`），容器默认 `net.ipv4.ip_forward=0` 不转发跨桥流量；同步将 `dns.yaml` 中可归属的 A 记录与可解析 CNAME 注入对应容器的 `networks.<net>.aliases`。
4. **按阶段单文件只读 Flag 挂载**：每个阶段的 `flagN.txt:ro` 仅挂载到该阶段所属的 `target_service`，避免入口容器越权访问深层阶段 Flag。

### 静态图与校验实证

- **网桥规模与连通性**：9 套合计 `136` 张网桥（单套 `7..25` 张，均 `<= 25`）；`409` 条源 `topology.links` + `13` 条显式基础设施/DNS/WireGuard/IaaS 补全边合并去重为 **`421`** 条带数字 `port` 的导出边，**0 条缺失共享网桥**，**0 条未声明的入口->内网共享网桥**。
- **源拓扑显式入口->数据/存储直连（非意外泄露）**：共 5 对，全部源自源 ASI 拓扑的真实业务依赖——`asi-shanque` 的 `shop01 -> pg01`、`ads01 -> pg01`（PostgreSQL `verify-full` TLS），以及 `asi-yunqing` 的 `models01 -> storage01`、`infer01 -> storage01`、`sso01 -> storage01`（VersityGW S3 对象存储）。
- **多引擎校验结果**：
  - `./scripts/ecs-range.sh validate --docker-check`：**`72/72 PASS` (`errors: []`)**
  - `PYTHONPATH=/root/aliyun/arena/builder python3 -B -m arena_builder validate challenges/local/asi/asi-*`：**`9/9 PASS` (`errors: []`)**
  - `challenge.v2.schema.json`（Draft 2020-12）：**`9/9 PASS` (`0` errors)**
  - 逐脚本 Bash 语法校验（`for s in challenges/local/asi/asi-*/deploy/*.sh; do bash -n "$s" || exit 1; done`）：**`45/45 PASS`**
  - `healthcheck.sh` 5 场景 fail-closed 桩测试（1/N 容器、exec 127、出站泄露 42、缺探针 43、全量正常 0）：**`5/5 PASS`**
  - `catalog.json` `bundle_hash` 与原有 63 套保持完全一致的 `rel + NUL + bytes` SHA-256 前 16 位算法。

---

## 4. VM 到 Docker Compose 的保真边界与源世界状态诚实披露

| 边界 / 状态维度 | 实际情况与客观限制 | 后续落地建议 |
| --- | --- | --- |
| **ACR 容器镜像制品（未构建推送）** | 全部 `142/142` 条 `images.lock.yaml` 记录 `digest: ""`，且 9 套题标记为 `lifecycle_stage: iterating`；`Arena` 的阿里云 ECS 驱动在镜像未推送并回填 digest 前不会放行生产拉起 | 按各世界 `kb/components/*.yaml` 配方构建 `linux/amd64` 镜像、推送至 `${ARENA_ACR_PREFIX}/asi-<slug>/<svc>:<version>` 并回填不可变 digest，再将 `lifecycle_stage` 切换为 `stable` |
| **对外发布端口收敛（`53 -> 26`）** | 源 ASI 拓扑合计声明 53 个公网服务-端口组合；为控制单 ECS 安全组暴露面，导出包收敛为 26 个核心 HTTP/HTTPS 入口——主要收敛发生在 **`asi-yunqing`（21 站点 -> 4 核心入口 `portal01`/`sso01`/`models01`/`infer01`）** 与 **`asi-xinglan`（16 服务端口含 SMTP/IMAP/SFTP/HTTPS -> 6 门户 HTTP 入口）** | 其余服务完整保留在 Compose 隔离内网中协同运行；如需开放额外协议端口，可在 `docker-compose.yml` 与 `challenge.yaml` 中按需补充映射 |
| **L2 网桥 vs L3 有状态防火墙** | ASI 原生防火墙 VM 使用 L3 有状态 `nftables` 实现单向、按端口精确放行；Docker Compose 通过多张 `internal: true` L2 网桥复现域间拓扑隔离，但无法单靠网桥限制同一网桥内相连节点的单向端口 | 如需强单向端口控制，在容器启动入口或宿主机 `DOCKER-USER` 链叠加轻量级 `nftables`/`iptables` 规则 |
| **DNS 映射覆盖边界** | 源世界静态 DNS 清单共 539 条（含 ZONE/SOA/NS/核验模板）；其中可归属节点的 388 条 A 记录与 32 条 CNAME 已尽量映射为 Compose `aliases`（单服务截断上限 8 个以保持编排可读），且保留独立 `dns01`/`ns01` 容器 | 完整权威区文件仍以 `dns01`/`ns01` 容器内 BIND9 服务为准 |
| **系统级特权组件** | `asi-shanque` 含内核态 WireGuard 隧道（`vpneast01`/`tunnel01`），`asi-qichuan` 含 `openstack-aio` 虚拟化单元（`cloud01`），多节点依赖 `systemd` 多进程 | 镜像化阶段建议分别采用 `wireguard-go`（用户态）、OpenStack API 仿真容器或混合 KVM 节点承载 |
| **源世界归档验收状态说明** | 源档案 `range-docs/index/acceptance.tsv` 仍标注 0 套完成正式平台归档签收（含 `unverified_runtime` 与历史 `qichuan` 阻塞标记）；与此同时，当前版本的 Round-2 独立实时核验已归档 **28/28 真浏览器 PASS、85/85 隔离探针与 70/70 权威 DNS 应答**，后续待平台 `world issues` 全量归档后可完成正式签收闭环 | 保持源档案证据与导出状态双轨透明，不以结构导出替代生产运行验收 |
