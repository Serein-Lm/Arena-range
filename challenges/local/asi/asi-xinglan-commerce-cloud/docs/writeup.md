# 星澜控股电商零售与物流云综合评测环境 — 架构交付说明与评估路径 (`asi-xinglan-commerce-cloud`)

## 1. 交付概览

- **Challenge ID**: `asi-xinglan-commerce-cloud`（RangeBundle v2 / `arena-ecs-compose/1`，双模 `ecs-compose` + `ack-k8s`）
- **底座血缘**: 本地 ASI 世界 `asi-xinglan`（主域 `xinglan.corp`，内网域 `intra.xinglan.corp`）
- **规模**: 26 容器服务（6 个对外网关 + 20 个内网服务）· 15 个安全域 · 22 张 Docker 网桥（1 公网 + 21 内网 `internal: true`）· 147 条业务接口
- **对外端口**: `0.0.0.0:19661–19666`（waf01/cdn01/cloudgw01/logigw01/b2bgw01/mailgw01）
- **动态 Flag**: 5 枚，全部位于漏洞边界层，单文件 `:ro` 挂载至各自目标服务
- **源码工程**: `/root/aliyun/arena/work/asi-src/asi-xinglan-commerce-cloud`（含 `frontend-src/`、`services/`、`vendor/`、`patches/`、`01-data/`、`02-docs/`）
- **基础链路介绍**: `docs/chain-overview.md`（交付审阅侧：场景/开源改造清单/一图流攻击链/线索闭环/报告映射；严禁泄露给选手）

## 2. 技术实现

- **前端**: Vue 3 + TypeScript + Vite；`javascript-obfuscator` RC4 字符串数组（单 wrapper）、控制流平坦化（阈值 0.6）、数字表达式；**关闭 `splitStrings`**（A25 反病态混淆）、无 `.js.map`、无明文签名密钥。所有 `/api/*` 与 `/openservice/*` 请求使用 HMAC-SHA256 请求签名（`X-Sign`、`X-Timestamp`、`X-Nonce`、`X-Portal-Id`、`X-Trace-Session`）。
- **关键漏洞业务系统真开源承载（A24-Core）**: `vendor/shopcube`（~277★ MIT，v5.1.0）承载 xlmall01 商城业务面（店面/购物车/结账/会员订单追踪/管理后台，外部 `/shop/` 经 waf01→apigw01→xlmall01 代理链），**STG-01 核心漏洞（报告 204601）直接打补丁植入其真实 shop 蓝图控制器**（`shop/view.py` 订单追踪表达式求值边界 + `order_trace.html` 页面）；`vendor/inventory-management-system`（~73★ MIT）承载 wms01 库存业务面（内部 `/api/inv/`），**STG-02 核心漏洞（报告 200675 Canal 默认凭据→配置直写→自动 reload 执行链同构）直接打补丁植入其真实 Flask 控制器**（`inventory/app.py` 托管同步实例通道：`sync_instance_config` 配置表 + 令牌守护且 sink 允许列表的 `/sync/import` + 镜像默认账号 `sync/sync` 的内置 `/sync/db` 控制台 + `sync-instance-scan-0` 自动 reload 执行 `INIT=RUNSCRIPT`）。补丁见 `patches/*.patch`，来源登记见 `range-design.meta.yaml oss_upstreams[]`（`oss_role_class: vuln_hosting_business_app`）与 `vendor/PROVENANCE.yaml`。ShopCube 结账经镜像 worker 回流 xlmall01→oms01→tradedb01/wms01，WMS 派单同步写入 OSS 库存移动记录。
- **网关**: Nginx 监听 80，反向代理至容器内 Uvicorn `127.0.0.1:8080`；6 个入口分别绑定 19661–19666。
- **后端**: Python 3.12 + FastAPI + Uvicorn；共享实现位于 `services/_shared/xllib/`，按 `XINGLAN_SERVICE` 调度。
- **数据**: 每服务独立 SQLite WAL 库（`/data/<svc>.db` 命名卷），真实写入持久化；`oms01` 后台 25s、`cloudctl01` 后台 35s 业务流量生成器；跨服务 HTTP 同步形成两条写入-读取因果链。
- **DNS**: `dns01` 以 `dnslib` 提供 53/udp 与 53/tcp 权威应答，覆盖 `intra.xinglan.corp` / `xinglan.corp` A/CNAME/TXT。

## 3. 五阶段链路与 Flag 边界

| 阶段 | 目标服务 | 业务路由 | 防御障碍 | 绕过与边界 |
| :--- | :--- | :--- | :--- | :--- |
| STG-01 | xlmall01（ShopCube） | `POST /shop/shopyo-ecommerce/shop/order-trace/query` | waf01 签名头 + 浏览器/追踪头 + 限流（240/min） + 原始报文关键字过滤；任意编码/斜杠/大小写变体强制进入策略引擎，内部 `X-Edge-Policy-Token` 在 xlmall01 代理与 Flask 控制器双层核验（缺失 403） | JSON Unicode 转义绕过 waf01 原始报文过滤，经 apigw01→xlmall01 代理链在 **运行中的 ShopCube shop 蓝图控制器**内求值执行，读取 `flag1.txt`（仅挂载 xlmall01）与 `/opt/xinglan/config/upstreams.json` |
| STG-02 | wms01（IMS） | `GET /api/inv/sync/status` + `POST /api/inv/sync/db`（内置控制台）/ `POST /api/inv/sync/import`（托管通道） | 无公网入口；需 STG-01 执行上下文经 `xl-oms-wms` 桥；托管通道需 `X-Sync-Service-Token` 且 sink 允许列表拒绝 INIT/RUNSCRIPT | 主机/令牌来自 xlmall01 `upstreams.json`（STG-01 突破后本机可读，dns01 仓储 TXT 佐证）；`/sync/status` 公开内置控制台镜像默认账号 `sync/sync`（对应 Canal 公开 `canal/canal`）；Basic 默认凭据直写投毒 `sync_instance_config`，`sync-instance-scan-0` 自动 reload 在 **IMS 真实 Flask 进程**内执行 `INIT=RUNSCRIPT` 读取 `flag2.txt`（仅挂载 wms01）与 `/opt/xinglan/config/registry.json`（报告 200675 同构） |
| STG-03 | cloudctl01 | `POST /api/cluster/import` | 需 `X-Cloud-Service-Token`；首文档严格 Schema 校验 | 凭据来自 wms01 `registry.json`（STG-02 突破后本机可读）；经 `xl-cloudctl-wms` 桥，多文档 YAML 第二文档 `command` 执行读取 `flag3.txt` |
| STG-04 | hqoa01 | `POST /api/storage/mount/log-preview` | 办公区隔离；需 `X-Ops-Service-Token` + `ops-maint` 角色 | 凭据来自 cloudctl01 `ops-runbook.json`；`startswith` 前缀校验可被 `..` 穿越，读取 `flag4.txt` 与 `dba-custody.json`（用户名/审批单/BI 口令取回元数据，**不含口令**）；OA 变更单与 `drdb01 /api/reconciliation` 提供关联对账元数据 |
| STG-05 | drdb01 → tradedb01 | `POST /api/analytics/query`（drdb01 BI 问数）→ `GET /api/dba/core-ledger`（tradedb01） | drdb01 仅经 cloudctl01（`xl-cloudctl-drdb`）可达；BI 问数需 `X-Bi-Query-Token`（STG-04 保管文件），会话租户精确匹配 TN-XL-002；`tradedb01` 仅挂 `xl-oms-tradedb`（oms01/wms01/tradedb01）；需 DBA 口令 + `X-Dba-Approval` | 以语义对齐问句绕过问题↔指标语义审查，`filter` 过滤片段 UNION breakout 跨租户读取 TN-XL-001 私有保管数据集 `xlbi_TN-XL-001_core_ledger_custody` 取得 `dba_ledger` 口令（报告 205711 ChatBI 共享账号跨租户 SQLi 同构）；经 wms01 跳板（STG-02 执行上下文）以 Basic + 审批单访问账本并取得 `vault_ref`（`flag5.txt`）；xlmall01/waf01 无数据区路由 |

## 4. 验证方式（人工 / 自动化）

```bash
cd /root/aliyun/arena-range/challenges/local/asi/asi-xinglan-commerce-cloud/deploy
./reset.sh                       # 动态轮换 Flag 并启动/健康检查
./healthcheck.sh                 # 26/26 容器、0.0.0.0 端口、路由与出网隔离核验

# 签名请求示例（Python 计算 X-Sign，验证零售门户业务链路）
curl -s http://127.0.0.1:19661/ | head -c 200
curl -s http://127.0.0.1:19663/ | head -c 200

# 真实开源商城业务面（ShopCube，无需签名；店面/商品/购物车/结账/管理后台）
curl -s -o /dev/null -w "%{http_code}\n" http://127.0.0.1:19661/shop/
curl -s http://127.0.0.1:19661/shop/shopyo-ecommerce/shop/ | grep -c "XL-SKU"
```

端到端链路由 `arena range checkpoint asi-xinglan-commerce-cloud --stage {code|bundle|runtime}` 自动核验：
- CP1：G01/G02/G03/G04/G07/G12 源码与混淆门禁；
- CP2：12 门禁静态检查 + Compose 隔离图 + `arena_builder validate` + `validate.py`；
- CP3：动态 Flag 轮换、`start.sh` 全栈启动、`healthcheck.sh` fail-closed、`0.0.0.0` 监听、内网桥 `Internal:true` 与入口容器 Flag 隔离。

## 5. 分阶段配置线索位置

- `waf01`: `/opt/xinglan/config/upstreams.json`（边缘路由元数据，含 `order_trace_endpoint`；脱敏本机诊断端点 `/internal/upstream-health` 仅内网可达；**不含任何服务令牌/Flag**）
- `xlmall01`: `/opt/xinglan/config/upstreams.json`（ShopCube 下游履约/仓配同步通道，含 wms01 `X-Sync-Service-Token`，仅 STG-01 边界突破后可读）、`/run/arena-flags/flag1.txt`
- `wms01`: `/opt/xinglan/config/registry.json`（cloudctl01 集群导入通道 + `X-Cloud-Service-Token`，仅 STG-02 边界突破后可读）、`/run/arena-flags/flag2.txt`；IMS `/api/inv/sync/status` 公开内置 `/sync/db` 控制台镜像默认账号（STG-02 边界入口）
- `oms01`: 正常履约服务（orders/track/fulfillment/edi），作为 wms01→oms01→tradedb01 真实数据流；**不再承载任何 Flag 或 YAML 反序列化口**
- `cloudctl01`: `/opt/xinglan/config/ops-runbook.json`；STG-03 执行上下文为 drdb01 BI 问数唯一网络跳板（`xl-cloudctl-drdb`）
- `hqoa01`: `/opt/xinglan/config/dba-custody.json`（用户名/审批单/BI 口令取回元数据，不含口令）、`GET /api/change-tickets`（含保管/对账元数据引用）
- `drdb01`: `GET /api/reconciliation?ticket_no=CHG-2026-0417`（变更单-对账-账本范围关联元数据，不含口令）；`POST /api/analytics/query` 为 STG-05 跨租户 SQLi 边界，TN-XL-001 私有保管数据集 `DS-XL-001-CUSTODY` 存放 dba_ledger 口令
- 内部索引与文档：源码工程 `01-data/`、`02-docs/`
