# 01 · 如何借助 ASI 平台构建企业级网络拓扑

本文总结如何借助 ASI 平台的四层声明式卡片模型与命令行工具 `asiw`，从零设计或基于底座迭代构建具备**多域纵深隔离、独立权威内网 DNS、异构前后端技术栈与跨业务实值联动**的企业级仿真网络拓扑。

---

## 1. ASI 核心对象与四层声明式模型

ASI 将「网络拓扑」「业务编排」「节点镜像配方」「运行态版本快照」彻底解耦，所有变更通过不可变版本流推进：

```mermaid
flowchart LR
  D["描述目录 (world.yaml + kb/)"] -->|desc check / desc push| R["修订版 r-*"]
  R -->|自动预检| P["desc precheck (真实度门禁)"]
  P -->|plan / plan --reinstall| O["改动清单 op-*"]
  O -->|apply / apply --confirm| V["不可变世界版本 *.uN"]
  V -->|自动体检| I["world check & world issues"]
  V -->|session open| S["运行现场 s-* (调试/to-card/黑盒验收)"]
```

一个完整自定义世界描述目录包含四个清晰层次：

```text
<world-dir>/
├── world.yaml                    # 世界顶层声明：industry / network / patterns / domain / org / title / publish / steps
└── kb/
    ├── networks/
    │   └── u-<org>-net.yaml      # 网络拓扑卡：zones / devices / policy / derive_flows / attack_boundary
    ├── patterns/
    │   └── u-<org>-platform.yaml # 业务编排卡：roles / bind / connects / steps
    └── components/
        └── u-<org>-*.yaml        # 节点组件卡：vcpu/ram/disk、ports、files、cloud-init recipe、health checks
```

### 各层职责边界

| 层级 | 关键字段 | 设计铁律 |
| --- | --- | --- |
| `world.yaml` | `industry`, `network`, `patterns`, `domain`, `org`, `title`, `about`, `publish`, `steps` | 仅声明世界级装配与外部发布；不写死私有 IP；全程采用完全虚构的企业名与地名 |
| `kb/networks/*.yaml` | `attack_boundary: true`, `zones[]`, `devices[]`, `policy[]`, `derive_flows: false` | 显式设置 `derive_flows: false`，强制所有跨区放行由 `policy` 白名单声明，杜绝隐式全通 |
| `kb/patterns/*.yaml` | `roles{}`, `bind[]`, `connects[]`, `steps[]` | 定义「角色 -> 组件 -> 安全域」映射以及主机间业务依赖边（`connects`），避免多套世界拓扑同构 |
| `kb/components/*.yaml` | `resources`, `kb.ports`, `kb.services`, `kb.recipe.{packages,files,runcmd}`, `health` | 每个业务节点封装独立服务栈、真实数据库/中间件与健康检查；敏感凭据使用 `@@SECRET@@` 占位 |

---

## 2. 企业级多域纵深拓扑设计方法

### 2.1 分层安全域与多防火墙串联（S3 / S4 范式）

生产级企业网络绝非单一 DMZ + 内网扁平结构，在 ASI 中通过「边界防火墙 + 互联过渡段（Transit）+ 核心防火墙 + 敏感隔离防火墙」构建严格多跳纵深。以 `haisheng`（海盛证券：10 VM / 3 台防火墙 / 14 个声明区）与 `changxing`（畅行智联：11 VM / 4 台防火墙 / 16 个声明区）为例：

```mermaid
flowchart LR
  INET["inet (公网区)"] --> FW1["fw-edge (NAT/边界防火墙)"]
  FW1 --> DMZ["dmz (edge01 反代/WAF)"]
  FW1 --> TR1["transit (边界-核心过渡段)"]
  TR1 --> FW2["fw-core (核心防火墙)"]
  FW2 --> APP["app / market / mid (应用与中台区)"]
  FW2 --> DATA["ledger / archive / policy (权威总账与风控策略区)"]
  FW2 --> OPS["ops (dns01 权威 DNS / 运维监控)"]
  FW2 --> TR2["custtr (核心-托管过渡段)"]
  TR2 --> FW3["fw-cust (合规托管防火墙)"]
  FW3 --> OFF["office (oa01 合规审批)"]
  FW3 --> VAULT["vault (vault01 独立资金托管)"]
```

**关键设计规则**：
1. **默认拒绝 + 最小显式放行**：在 `kb/networks/*.yaml` 中显式声明 `derive_flows: false` 与 `attack_boundary: true`，保证 DMZ 区域只能按明确端口访问第一跳应用网关（如 `dmz -> app: tcp/8080`），不得直连 `ledger` / `data` / `office` / `vault` / `iot` / `records`。
2. **双支路隔离（防止单点横向全通）**：对于多业务线企业（如 `changxing` 的「调度支路 `disptr -> fw-disp`」与「企业计费支路 `credtr -> fw-cred`」，或 `chengheng` 的「清川/沅川双省三级级联」），通过独立过渡段与二级防火墙拆分横向面，保证突破单一支路不能直接访问另一支路核心库。
3. **非同构拓扑原则**：多套企业世界应具备差异化的真实架构形态。我们构建的 9 套旗舰世界涵盖 **11–36 个声明安全域（6–24 个活跃宿主安全域）**、**2–14 台防火墙（3–16 台网络设备）**，经 VF2 严格图同构检测验证 `36/36` 两两非同构。

### 2.2 公网发布（`publish`）与独立内网权威 DNS

ASI 会将 `publish` 声明自动映射为运营商公网路由器（`isp01`）上的公网 IP 与 `.example` 公网解析，而企业内网应建设**独立权威内网 DNS（推荐 BIND9）**：
- 在独立 `ops` / `dns` / `names` 安全域部署 `dns01`（或 `ns01`）节点，配置 BIND9 托管企业主域与内网子域（如 `xinglan.corp` + `intra.xinglan.corp`、`haisheng.corp` + `int.haisheng.corp`）。
- 在 `policy` 中**仅放行**各业务区到 DNS 区的 `udp/53`、`tcp/53`（及可选诊断端口 `tcp/8053`），绝不因此扩大业务端口放行面。
- 边界入口网关（`edge01` / `waf01` / `portal01`）的 Nginx `server_name` 应同时兼容公网 `.example` 域名与内网 `.corp` 域名（或配置 `default_server`），防止外部经公网 FQDN 访问时落入默认 404。

---

## 3. 组件卡编写与模板动态注入

### 3.1 零硬编码 IP 与凭据的模板上下文

ASI 在渲染组件卡和模式步骤时提供动态上下文替换，严禁把某次运行态的随机 IP 或固定明文凭据写死进卡片：

| 占位符 / 语法 | 适用范围 | 典型用途 |
| --- | --- | --- |
| `${{.IP}}` | 组件卡与步骤 | 引用当前节点自身分配的私有 IP |
| `${{.Bind.<slot>.IP}}` | 组件卡内（需在 `pattern` 声明 `bind`） | 引用显式绑定上游组件（数据库、Redis、对象存储）的 IP |
| `${{range .World.Members}}...${{end}}` | 组件卡内（适合 DNS / 监控 / 汇聚节点） | 遍历全网成员 `.Name` 与 `.IP`，动态生成 BIND9 Zone 文件或 Prometheus Targets |
| `${{.Hosts.<member>.IP}}` | **仅限 Pattern Steps** | 在部署后置步骤中按主机名精确寻址（组件卡渲染上下文中不存在 `.Hosts`） |
| `@@SECRET_NAME@@` | 组件卡与步骤 | 由平台实例化时自动生成高熵随机密钥，避免静态弱口令或明文泄露 |

### 3.2 真实异构业务与企业级前端规范

- **后端异构与真实开源底座**：跨业务线混用 Go 1.22、Python/WSGI、Node.js 20、Java/Spring，并集成真实轻量级开源引擎（PostgreSQL 16、MariaDB、MySQL 8、Redis 7、Meilisearch、VersityGW S3、Gitea、Apache Answer、Vikunja、Remark42、ntfy、Prometheus/Grafana、BIND9），保证事务持久化与真实错误语义。
- **跨业务共通参数与实值闭环**：不同门户和微服务间共享真实业务主键（订单号、工单号、办件编号、模型权重哈希、风控策略 `policy_commit_id`、资金流水号），API 返回真实业务实体而非空壳响应。
- **编译混淆前端与请求签名**：采用 Vite / esbuild 对 React 18、Vue 3、Svelte 5、SolidJS、Preact 10、Lit 3 进行生产打包（Terser + `javascript-obfuscator`），结合浏览器端 `WebCrypto` HMAC-SHA256 请求签名与严格安全头（CSP / HSTS / `nosniff` / `DENY`）。

---

## 4. 完整构建与迭代操作流

### 4.1 从零新建一个自定义世界

不传 `--from` 即可创建空世界，再通过 `desc check` -> `desc push` -> `desc precheck` -> `plan` -> `apply` 从零实例化整张拓扑：

```bash
SK=/root/.gemini/config/skills/asi-world

# 1. 创建空世界（不加 --from）
$SK/asiw --json world create "海盛国际证券核心交易平台"

# 2. 静态校验描述目录（只检查不入库）
$SK/asiw --json desc check <world_id> <world_dir>

# 3. 推送描述目录生成修订版 r-*
$SK/asiw --json desc push <world_id> <world_dir>

# 4. 等待并核查真实度预检结论（fail 必须先修复）
$SK/asiw --json desc precheck <world_id>

# 5. 生成变动清单 op-*，确认 blocked 为空后再 apply
$SK/asiw --json plan <world_id>
$SK/asiw --json apply <world_id> <op_id>

# 6. 检查自动启动体检与平台真实度审计结果
$SK/asiw --json world check <world_id>
$SK/asiw --json world issues <world_id>
```

### 4.2 已有世界的两条迭代路径对比

| 迭代路径 | 适用世界类型 | 核心命令 | 约束与注意事项 |
| --- | --- | --- | --- |
| **组件重装流（推荐）** | 纯组件卡构建、未执行过 `steps` 的世界 | `desc push` -> `desc precheck` -> `plan <wid> --reinstall m1,m2` -> `apply <wid> <op> --confirm m1,m2` | 重装会清空指定节点磁盘并按新版组件卡重建；`requires_confirm` 列表需显式 `--confirm` |
| **步骤追加流（Append-only）** | 历史上已执行过 `N` 步 `steps`（或由 `session to-card` 派生）的世界 | 冻结前 `N` 步原文，在 `world.yaml` / pattern 的 `steps:` 末尾追加 `N+1..N+k` 步 -> `desc push` -> `plan` -> `apply` | 禁止改写/删除已执行的旧步骤，禁止混用组件重装；若需从现场采集步骤，使用 `session to-card <wid> <sid> --name u-xxx -o <dir>` |

---

## 5. 三道质检与黑盒验收闭环

世界 `apply` 完成并不等于可交付，必须走完三道独立核验：

1. **静态拓扑与策略自证**：
   - `asiw --json version topology <world_id> <version>` 导出平台真实落地拓扑，核对所有节点、安全域、设备与 `publish` 入口；
   - `asiw --json version reach <world_id> <version> <src> <dst> --port <p>` 在启动现场前验证关键放行路径与阻断路径。
2. **只读网络设备内省**：
   - 打开临时现场 `asiw --json session open <world_id> --kind exec`；
   - 使用只读设备指令抽检生效规则：
     ```bash
     $SK/asiw --json session exec <world_id> <sid> <fw_device> --ro nft --arg inet
     $SK/asiw --json session exec <world_id> <sid> <fw_device> --ro routes
     $SK/asiw --json session exec <world_id> <sid> <fw_device> --ro dnsmasq
     ```
     （如需查询某条异步命令结果，再执行 `asiw --json session cmd <world_id> <sid> <seq>`。）
3. **零通胀黑盒实战验收**：
   - **真浏览器渲染（Playwright）**：逐一加载对外业务门户，验证静态资源 200、WebCrypto 签名链路正常、0 Console Error、0 Page Error；
   - **多源隔离实测**：从 DMZ 及不同支路并发探测深层数据/托管/办公端口，要求探针自身 `exit_code == 0` 且返回真实阻断结果；
   - **独立权威 DNS 验证**：直连 `dns01:53` 发送 `RD=0` 非递归查询，核验 `AA=1` 权威标志与内部域名解析；
   - **跨业务实值数据联动**：剔除 `/health*` 与监控路由，验证跨业务服务端 API 返回真实 JSON 且业务主键存在实际交集；
   - **会话零泄露铁律**：无论成功还是超时异常，必须在 `finally` / `trap` 中执行 `asiw session release <world_id> <sid>`。
