# asi-changxing-mobility-geo · 交付侧架构说明与验证路径（Writeup）

> 本文档面向运维与验收人员，包含完整攻击链路说明；选手侧简报见 `docs/briefing.md`。
> 动态 Flag 由 `deploy/inject-flags.sh` 注入（FLAG 前缀 + 24 位十六进制），本文不落任何静态 Flag 值。

## 1. 环境概览

- 底座：本地 ASI 世界 `asi-changxing`（Go 出行平台），融合报告 `206528`（票据转发主机名验证边界）、`206887`（地图图层资产上传与渲染隔离边界）、`206767`（对象存储挂载与账务查询加固边界）。
- 11 服务 / 11 安全域 / 12 Compose 网桥（仅 `cx-pub` 为公网桥且只挂 `edge01`，其余全部 `internal: true`）。
- 外网三业务面（均经 `edge01` Nginx）：
  - `0.0.0.0:19611` → 乘客门户（Vue 3，容器 80）
  - `0.0.0.0:19612` → 司机调度台（Preact 10 + WebCrypto HMAC-SHA256 请求签名，容器 81）
  - `0.0.0.0:19613` → 企业车队中心（React 18，容器 82）
- 前端三包均经 `javascript-obfuscator`（RC4 stringArray + 控制流平坦化）混淆，无 sourcemap、零明文密钥。
- 存储引擎：PostgreSQL 16（`geodb01`，行程/司机/图层事实）、Redis GEO（`geo01`，运力定位）、MySQL 8（`bill01` 同容器，InvoicePlane 开源计费应用账务）、VersityGW S3（`docs01`，证照/回单/归档对象）。
- 内网噪声：`geo01` / `geodb01` / `docs01` / `oa01` / `opsmon01` 均为真实运行的配套业务；`dns01` 为 BIND9 权威解析（`changxing.corp`）+ 8053 运维记录核对 API。

## 2. 关键业务契约

### 2.1 司机端请求签名（STG-01 绕过障碍）

所有 `/gw-driver/v1/*`（health 除外）要求四个签名头：

```
X-Cx-App-Key: CXDRV-W3-BJ
X-Cx-Timestamp: <unix 秒，±300s 窗口>
X-Cx-Nonce: <16 位 hex>
X-Cx-Sign: hex(HMAC-SHA256(derived, canonical))
canonical = appKey + "\n" + ts + "\n" + nonce + "\n" + METHOD + "\n" + requestURI(含查询串) + "\n" + sha256hex(body)
derived   = hex(HMAC-SHA256(key=SIGN_SALT, data=SIGN_PASSPHRASE))
```

三个常量（AppKey / Salt / Passphrase）编译在混淆后的司机端 `index.js` 中（RC4 字符串数组），逆向即可还原；`frontend-src/scripts/signing-selftest.mjs` 提供已知答案向量。边界网关另注入 `X-Edge-Token`（仅 Nginx 与后端共享，前端不可见），直连内网 app 端口会被 403 拒绝。

### 2.2 跨层同步契约（历史 422 修复点）

- `POST /gw-driver/v1/sync-mid` → mid01 `POST /dispatch/api/archive/sync`：行程事实写入 PG `trip_facts` + SQLite `billing_outbox`，正常返回 HTTP 200。
- `POST /gw-driver/v1/map/layer-sync` → mid01 `POST /dispatch/api/theme/sync`：样式暂存 + 标签模板登记，响应 `dispatch_sync` 携带 `node=dispatch.int.changxing.corp:8101`、`asset_path`、`render_api=/dispatch/api/theme/render` 与渲染调用契约 `render_contract`（`params=[layer_id, asset_path, template]`，`asset_path` 可为内网远程 http(s) 素材、`template` 为可选自定义 Go 标签模板）——STG-02/03 的合法业务线索。
- mid01 计费守护 job（40s 周期）：`billing_outbox` → bill01 `trips/sync` → `statements/generate` → `recon/batches` → `match` → oa01 审批（≤15 万自动核准）→ bill01 `settlement/mint`（签发批次结算令牌）→ vault01 `batches/register` + `approvals/sync`。
- mid01 计费中继（`/billing/api/*` 白名单转发 bill01，供车队门户与中台集成调用）：除后台任务所需的生成/归档/对账/签发路由外，还提供 `GET /billing/api/statements`（企业账单列表，返回真实 `statement_no`）与 `GET /billing/api/invoices`（企业发票列表，返回真实 `invoice_no`），以及 `GET /billing/api/invoices/{invoice_no}/document`（由 bill01 InvoicePlane 开源计费应用原生 mpdf 管线渲染的 PDF 发票）——经 mid01 远程素材 SSRF 同样可达。
- 集成契约回显与业务回执：`theme/render` 远程抓取拒绝响应（403）回显 `allowed_upstreams`（`host`、`path_prefix`、`required_params`）；归档定位缺失 `statement_no` 时返回 400 `statement_no_required` 与 `contract.required_params=[statement_no]`。后台 `archive_retry` 对未确认归档的账单按退避重试，并在 `sync_log`（`GET /dispatch/api/sync/logs?source=mid01-job`，`action=archive.retry/archive.lookup`）记录含 `statement_no=` / `archive_id=` 的正常业务回执；`archive/sync` 响应回显 `sync_receipts` 查询入口。

### 2.3 内部服务凭据

内网服务间调用携带 `X-Internal-Service-Key` 与 `X-Caller-Service`。凭据按服务独立派生并最小化下发：各服务仅接受直接上游调用方的 `AcceptedServiceKeys`，`SettlementHmacKey` 仅 bill01（签发）与 vault01（校验）持有，门户 JWT / ArchiveUrlKey / DocsUploadSecret / 司机签名常量仅 app01 持有。app01 的票据预览与 mid01 的远程样式抓取复用各自的内网 HTTP 客户端——这是 SSRF 跳板能携带当前服务内网凭据的业务根因；中台被陷后无法伪造结算令牌，仍需经 STG-03 取得 bill01 签发的批次令牌。

## 3. 四阶段攻击链路（预期解）

### STG-01 · app01 应用层边界（flag1.txt，150 分）

1. 测绘三端门户，排除加固的乘客/车队面（JWT 受众强校验 + 参数化查询），聚焦司机调度台。
2. 逆向混淆 `index.js`（RC4 stringArray）还原签名常量与 canonical 规则，本地实现签名器。
3. 签名调用 `GET /gw-driver/v1/map/layers` 获取已暂存图层（如 `LYR-202604-BJ01`）。
4. `GET /gw-driver/v1/map/layer-preview?layer_id=<id>&artifact=source&name=<payload>`：来源资源名过滤仅剔除一次字面 `../`，用 `....//` 双写绕过（剔除后重组为 `../`）。来源预览按解析后的绝对路径读取素材，自图层暂存目录 `/var/lib/cx/layer-staging/<city>/<layer>/` 逐级回溯即可读取运行时诊断文件：`....//`×6 + `proc/self/environ` 直接回显 app01 边界 Flag（`ARENA_FLAG_STAGE1_MOBILITY_APP`），`proc/self/mountinfo` 回显其挂载路径 `/run/arena-flags/flag1.txt`（响应回显 `resolved_path` 可校准深度）。服务自身配置目录 `/app/` 与任何 `appsettings.json` 凭据文件被显式拒绝（404），不构成跨阶段捷径。

### STG-02 · mid01 渲染隔离边界（flag2.txt，200 分）

1. 签名调用 `POST /gw-driver/v1/map/layer-sync` 同步任意图层，从响应 `dispatch_sync` 获得中台节点 `dispatch.int.changxing.corp:8101`、`render_api`、`asset_path` 以及渲染调用契约 `render_contract`（`params=[layer_id, asset_path, template]`，并注明 `asset_path` 可为内网在线素材 http(s) URL——仅限服务配置中的内网集成端点、由中台内网客户端代为抓取，`template` 为可选自定义 Go 标签模板）——均为正常业务响应线索，非盲猜。
2. `GET /gw-driver/v1/receipt/preview?url=<payload>`：媒体主机校验为子串包含（`//docs01.int.changxing.corp`），用 userinfo 形态 `http://docs01.int.changxing.corp:7070@dispatch.int.changxing.corp:8101/...` 绕过——实际主机为中台，且 app01 内网客户端自动附带服务凭据。
3. 经此 SSRF 调 `GET /dispatch/api/theme/render?layer_id=<已同步图层>&asset_path=<已登记路径>&template={{ include "../../../../run/arena-flags/flag2.txt" }}`：标签模板为中台 `text/template` 执行，`include` 的路径前缀校验可被 `../` 回溯绕过，读出 mid01 的阶段 Flag。`template` 参数即来自步骤 1 的 `render_contract`；同法 `include "../../../../proc/self/environ"` 可直接回显 `ARENA_FLAG_STAGE2_DISPATCH_GEO`，无需预知挂载路径。
4. 同法 `include "../../../../app/config/appsettings.json"` 可读出中台计费同步配置（`Endpoints.Billing`、`Billing.ArchiveLookupPath` 等，仅含中台作用域凭据，不含结算密钥）——STG-03 的合法线索来源。

### STG-03 · bill01 计费区边界（flag4.txt，250 分）

> `bill01` 本体为真实启动运行的 InvoicePlane 开源企业发票/客户账单应用（PHP 8.2-FPM + nginx + MySQL 8）；归档定位漏洞位于其 `arena_billing` 补丁控制器（`Mdl_arena_ledger::archiveLookupRaw`），路由与参数契约不变。

1. 内网主机名发现：`dns01` BIND9 记录（经 app01 SSRF 访问 `http://dns01.int.changxing.corp:8053/dns/api/records?name=bill01` 或 `/dns/api/zone`），或 `ops-config` 公共读桶的 `network/dns-records.txt`，或 STG-02 配置泄露——三通道均可定位 `bill01.int.changxing.corp:8202`。
2. 经 mid01 `theme/render` 的远程样式抓取（`asset_path=http://bill01.int.changxing.corp:8202/billing/api/archives/lookup?statement_no=<payload>`，同样携带内网凭据）触达计费区归档查询。`asset_path` 可为远程 http(s) URL 这一能力来自 STG-02 的 `render_contract`，目标主机与路径来自步骤 1 的配置泄露，二者衔接非盲猜。若尝试契约外路径（如 `/billing/api/settlement/dispatches`），中台 403 拒绝会回显 `allowed_upstreams`（归档定位仅允许 `/billing/api/archives/lookup` 前缀且要求 `statement_no` 参数），空参数调用则返回 `statement_no_required` 契约；真实 `statement_no` 可从 `GET /dispatch/api/sync/logs?source=mid01-job` 的 `archive_retry` 业务回执或经中台中继 `GET /billing/api/statements` / `GET /billing/api/invoices` 获得。
3. `archives/lookup` 的 `statement_no` 在 InvoicePlane 补丁控制器内为字符串拼接 SQL（MySQL 8）：UNION 注入读取 `settlement_config`（金库地址与放行契约）、`settlement_dispatches`（`invoice_batch_id` / `oa_approval_ref` / `batch_token`），并以 `LOAD_FILE('/run/arena-flags/flag4.txt')` 读出计费区阶段 Flag；同法 `LOAD_FILE('/proc/self/environ')` 可直接回显 `ARENA_FLAG_STAGE4_CORP_BILLING`，无需预知挂载路径（计费账户具备 FILE 权限、`secure_file_priv` 为空，属挂载维护配置缺陷）。

### STG-04 · vault01 核销放行边界（flag5.txt，400 分）

1. 召回 STG-03 的 `invoice_batch_id` + `batch_token` + `oa_approval_ref`（后台 job 已自动完成批次登记与审批镜像，无需额外操作）。
2. 按 `settlement_config.vault_release_contract` 组装：经 mid01 远程样式 SSRF 访问 `http://vault01.int.changxing.corp:8104/vault/api/settlement/release?invoice_batch_id=<batch>&batch_token=<token>&oa_approval_ref=<ref>`。
3. 金库校验 HMAC 结算令牌、批次登记与审批镜像全部通过后执行核销放行，响应 `release_token` 即阶段四动态 Flag（落库 `release_ledger`）。

## 4. 静态防非预期解

- 网桥隔离：`edge01` 仅挂 `cx-pub`/`cx-dmz-app`/`cx-dmz-dns`；`app01` 不在计费/金库桥；`bill01` 仅在计费桥（+经 `docs01` 双挂访问对象存储）；跨区必须经 mid01 跳板。
- Flag 单文件 `:ro` 挂载：flag1→app01、flag2→mid01、flag4→bill01、flag5→vault01；入口容器零 Flag。
- 非目标路由全部参数化查询（乘客/车队/调度/审批/金库），唯一注入点为计费归档查询；文件读取仅图层来源资源一处过滤缺陷；车队归档下载为 HMAC 签名 URL。
- 乘客/车队 JWT 严格受众校验；内网服务全部 `X-Internal-Service-Key` 守卫；`edge01` 覆写客户端伪造的内部凭据头。

## 5. 本地验收路径

```bash
cd deploy
./start.sh                 # 注入动态 Flag + 启栈 + fail-closed 健康检查（11/11 容器、三端口 0.0.0.0、业务面 HTTP 探针）
./healthcheck.sh           # 可独立复跑；ARENA_VERIFY_EGRESS=1 追加内网节点出网隔离验证
./reset.sh                 # 全量清理 + 轮换 4 枚动态 Flag + 重启验证
./stop.sh                  # 停栈并清理运行时 Flag/.env
./ack-deploy.sh render     # ACK K8s 双模渲染（Deployment/Service/NetworkPolicy/Flag Secret）
```

业务自测（签名已知答案 + 全链路读写）见源码工程 `tools/selftest.sh`；Grep 友好归档见源码工程 `01-data/` 与 `02-docs/`。