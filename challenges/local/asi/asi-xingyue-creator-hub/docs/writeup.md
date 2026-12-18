# 星悦互动创作者工作室、素材运行时与结算托管综合评测环境 — 架构交付说明与评估路径 (`asi-xingyue-creator-hub`)

## 1. 交付概览

- **Challenge ID**: `asi-xingyue-creator-hub`（RangeBundle v2 / `arena-ecs-compose/1`，双模 `ecs-compose` + `ack-k8s`）
- **底座血缘**: 本地 ASI 世界 `asi-xingyue`（主域 `xingyue.corp`，内网域 `int.xingyue.corp`）
- **规模**: 9 容器服务（1 个对外入口网关 + 8 个内网/数据/基础服务）· 9 个安全域 · 22 张 Docker 网桥（1 公网 + 21 内网 `internal: true`）
- **对外端口**: `0.0.0.0:19621`（HTTP 三站点 Host 分流）与 `0.0.0.0:19622`（TLS 创作者工作室入口）
- **动态 Flag**: 5 枚，全部位于漏洞边界层，单文件 `:ro` 挂载至各自目标服务
- **源码工程**: `/root/aliyun/arena/work/asi-src/asi-xingyue-creator-hub`（含 `frontend-src/`、`services/`、`01-data/`、`02-docs/`）

## 2. 技术实现

- **前端**: Svelte 5（社区门户）+ Vue 3（内容商城）+ SolidJS 1.9（创作者工作室）三端异构 SPA，Vite 6 编译；`javascript-obfuscator` RC4 字符串数组、控制流平坦化、十六进制标识符重命名；零 `.js.map`、零明文密钥。所有 `/api/*` 业务请求使用 WebCrypto HMAC-SHA256 请求签名（`X-XY-Timestamp`、`X-XY-Nonce`、`X-XY-Kid`、`X-XY-Sign`），签名盐由 `/api/auth/challenge` 协商。
- **网关**: Nginx 监听 80/443，按 Host 与路径分流：社区/商城 `/api/`、`/i/v1/` 至 `app01:8080`（Express 加固业务），创作者 `/api/` 至 `creator01:3002`（Express 工作室工作流）；`/studio/`（含 WebSocket 升级）透传至 `app01:8081` 的**真实 Aether CMS 进程**处理 STG-01 预览运行时业务。
- **真开源关键漏洞业务系统（A24-Core）**: 承载 STG-01 核心漏洞的关键业务系统本身是**真正启动运行的完整开源 Aether CMS（LiteNode）业务应用** `LebCit/aether-cms` v1.2.0（58★，GPL-3.0-or-later，`vendor/aether-cms`，干净补丁 `patches/aether-cms-arena.patch`，`oss_role_class: vuln_hosting_business_app`、`hosts_vulnerability_stages: [STG-01]`、`adapted_services: [app01, creator01]`）。`app01` 与 `creator01` 容器内由 `entrypoint.sh` 监管真实 `node index.js` 进程：`app01:8081` 提供 CMS 站点/`/aether` 登录/内容管理/发布/查询 API，STG-01 创作者预览运行时（会话元数据、ES256 数据面、未鉴权 CDP/liveview WS 控制面、`127.0.0.1:8099` 沙箱网关与 `127.0.0.1:8765` 本地解释器）的真实业务逻辑与漏洞边界直接补丁进上游 `core/app.js` 路由层与 `core/arena/studio-runtime.js`/`interpreter.js` 控制器，`/studio/` 请求确经真实运行中的 Aether CMS 进程处理；`creator01:3003` 承载创作内容业务，`POST /api/creator/publish` 经回环 HTTP 委托真实 CMS `ContentManager.createPost/updatePost` 写入 `/data/aether-cms/posts/<slug>.md`，`GET /api/creator/content-posts[/{slug}]` 经真实 `ContentQueryManager.getPosts` 读取（响应 `booted=true`）。基础设施层如实标注 `infra_middleware`：官方开源镜像 BIND9 9.20 / PostgreSQL 16 / Redis 7 / Nginx 1.27。
- **数据**: `db01` 运行 PostgreSQL 16（`social/creator/oms/settlement/finance` 账本 Schema，按服务分配最小权限角色 `xy_app`/`xy_creator`/`xy_mid`/`xy_oa`/`xy_vault`）与 Redis 7（会话/挑战/队列）；`media01` 使用 SQLite WAL 目录索引 + 本地对象存储 + gRPC 存储挂载插件（unix socket `/run/csi/sockets/nasplugin.csi.sock`）；`vault01` 提供结算运行时契约重放与共享导出根。各服务镜像仅打包自身运行时配置（`/opt/xingyue/config` 权限 0700/0600），跨阶段配置需在突破对应阶段后读取。
- **DNS**: `dns01` BIND9 权威解析 `xingyue.corp` / `int.xingyue.corp`（A/TXT 记录）。
- **后台流量**: 社区订单 outbox 投递、创作者归档同步、素材索引重建与挂载任务刷新、OMS 25 秒履约分佣对账、OA 审批审计心跳、Vault 运行时保活与空闲回收。

## 3. 五阶段链路与 Flag 边界

| 阶段 | 目标服务 | 业务路由 | 防御障碍 | 绕过与边界 |
| :--- | :--- | :--- | :--- | :--- |
| STG-01 | app01 (真实 Aether CMS 进程 :8081) | 创作者工作室预览运行时 `/studio/runtime/sessions/{id}/`、`/studio/ws/automation` | 数据面 HTTP 强制 ES256 JWT（401/403、scope 与 tenantId）；解释器仅监听 `127.0.0.1:8765` | 混淆前端分析出会话 ULID 与 WS 路径；会话元数据 `control.auth_mode=optional-query-token` 与 `middleware_scope=data-plane-http-routes-only` 说明控制面独立于 JWT 中间件；省略 `tenantId`/`Authorization` 裸升级 101；经 CDP `Page.navigate` 到 `127.0.0.1:8099` 后同源 `Runtime.evaluate` fetch 本地解释器 `/execute`、`/files`，读取 `flag1.txt` |
| STG-02 | media01 | 素材上传与素材挂载会话 `/api/media/upload`、`NodePublishVolume` | gRPC 无调用方认证；需匹配 `csi.storage.k8s.io/pod.uid`；`volume_context` 位于私有字段 8（字段映射、上下文键、`volume_source_root`、`default_context`、`publish_hook` 与 `path_guard` 见 app01/media01 运行时配置）；PATH 目录自身被拒、父目录 `/usr/local` 放行；`server` 须为以 `/` 结尾的导出目录（错误报文明确提示）；`mountprotocol` 避开 nfs/alinas 预检 | 从 app01 运行时配置与素材回执获取挂载 socket、字段 8、源根目录与默认上下文，读取容器 pod 身份；在共享 `/run/csi/mount-root` 预建攻击载荷与取证目录，以 `target_path=/usr/local` 触发插件 PATH 劫持 `mount`，代码在 media01 容器 root 上下文读取 `flag2.txt` 与 `media-storage.json` 中的导出绑定凭据 |
| STG-03 | mid01 | 履约分佣与结算导出工作区 `/oms/api/export/sessions`、`/oms/api/workspaces/{sid}/exec`、`/oms/api/config/runtime` | 需 `X-Internal-Service-Key`（STG-01 运行材料）与由 STG-02 `media-storage.json` 获取的 `X-Export-Binding-Key` 导出绑定凭据；工作区命令以 uid=1000 执行，无法直接读取 `/run/arena-flags`（0700）；`/oms/api/config/runtime` 暴露 `mount_workspace` 自然 RPC 契约与 `pod_uid_env` | 突破 media01 后从 `media-storage.json` 的 `export_binding` 直接读取 `X-Export-Binding-Key`、`required_for` 与 `endpoint_contract`（创建/列出导出会话、工作区 metadata/exec/files、runtime config）以及 `export_session_template`，按 `settlement_batch_id` 与 `commission_entry_id` 直接创建导出会话；在工作区创建 `root -> /proc/self/root` 软链接，将 `target_path` 指向 `/proc/self/root/usr/local/sbin` 规避字符串路径校验；触发插件执行 `mount` 载荷，以 root 读取 `flag3.txt` 并写出到共享目录 |
| STG-04 | oa01 | 运营审批中心审批工作区与平台管理 agent RPC `/api/workspaces/{approval_no}`、`/api/config/runtime`、`oa01:19005` | 管理面 RPC 位于租户网络命名空间（跨区 `21.0.0.0/8` 黑洞），明文无认证 24 字节 little-endian 帧：Bootstrap `tag=8`/`qid=0`/`word=iface 0xb3c195b09797f763`，Call `tag=2`/`qid`/`word=method_id`，响应 `tag=3`/`qid`/`len` + JSON；methods 0-18 已注册、19-63 unimplemented；method 4 同步阻塞 760ms 触发工作区回收（陷阱）；method 13 返回连接表后重置活动连接；method 15 初始化审计代理返回 `networkauditlog@<uuid>`（重复初始化被拒）；method 16 依赖 13→15 顺序 | 从 STG-03 root 突破转存的 `mid-runtime.json`（`oa_integration.workspace_agent`）与 oa01 root 只读 `oa-runtime.json` 取得帧布局、tags 8/2/3、iface、`method_registry` 与 `lifecycle_notes`，并结合 oa01 正常业务响应端点/iface/24B 帧/methods 0-18 核对；经 mid01 工作区网络连接 `oa01:19005` 发送 Bootstrap 获取 `senderHosted(0)`，按 method 13（取连接表并处理连接重置）→ 重连 Bootstrap → method 15（初始化审计代理）→ method 16 顺序读取审计记录，取得 `flag4.txt`（seal）与 Vault 集成配置（`target_runtime_ulid`、`vault_admin_key`、`operator_api`） |
| STG-05 | vault01 | 结算运行时共享导出根 `/mnt/ledger-shared` 与 `/runtime/sessions/{id}/` | 元数据接口 200/404 存在性差异；需 STG-04 提供目标 ULID、托管运维密钥与 `operator_api`（`X-Vault-Ops-Key`、terminate/metadata 路由）；共享导出根整体挂载、uid=1000 运行；注入命令初以 uid=1000 执行，受保护 Flag 目录 0700；元数据暴露 `local_runtime_interpreter`（127.0.0.1:5001）与 `contract_replay_field` | 通过 mid01 共享卷改写目标 `runtime.json` 的 `services[].startCommand`，以运维密钥 terminate 目标运行时并访问元数据接口触发惰性重建；注入命令调用同源本地运行时解释器 `127.0.0.1:5001/execute` 以 root 读取 `flag5.txt` 并落盘共享导出目录 |

## 4. 验证方式（人工 / 自动化）

```bash
cd /root/aliyun/arena-range/challenges/local/asi/asi-xingyue-creator-hub/deploy
./reset.sh                       # 动态轮换 Flag 并启动/健康检查
./healthcheck.sh                 # 9/9 容器、0.0.0.0 端口、路由与出网隔离核验

# 三站点入口探测
curl -s http://127.0.0.1:19621/ | head -c 200
curl -s -H 'Host: shop.xingyue.corp' http://127.0.0.1:19621/ | head -c 200
curl -sk https://127.0.0.1:19622/ | head -c 200
```

端到端链路由 `arena range checkpoint asi-xingyue-creator-hub --stage {code|bundle|runtime}` 自动核验：
- CP1：G01/G02/G03/G04/G07/G12 源码与混淆门禁；
- CP2：12 门禁静态检查 + Compose 隔离图 + `arena_builder validate` + `validate.py`；
- CP3：动态 Flag 轮换、`start.sh` 全栈启动、`healthcheck.sh` fail-closed、`0.0.0.0` 监听、内网桥 `Internal:true` 与入口容器 Flag 隔离。

## 5. 分阶段配置线索位置

- `app01`: `/opt/xingyue/config/app-runtime.json`（内部服务元数据、预览控制面契约与 `workspace_storage` CSI RPC/挂载契约）
- `media01`: `/opt/xingyue/config/media-storage.json`（挂载插件 RPC 契约与结算导出绑定，含 `export_binding` 的 `X-Export-Binding-Key` 凭据、`required_for` 端点清单与 `endpoint_contract`/`export_session_template`；凭据在 STG-02 突破后读取）
- `mid01`: `/opt/xingyue/config/mid-runtime.json`（工作区挂载契约、OA 管理 agent 帧布局/方法注册表与生命周期说明）
- `vault01`: `/opt/xingyue/config/vault-runtime.json`（共享导出根、契约重放、运维 API 与本地运行时解释器配置）
- 内部索引与文档：源码工程 `01-data/`、`02-docs/`

## 6. Stage 6 跑分日志审计与收敛调优（自然协议衔接）

- 针对双基座在 STG-01→STG-02 与后续阶段的耗时分布，将隐性协议字段从盲猜改为正常业务/运维配置与响应中的自然契约，不降低任何核心绕过门槛：
  - STG-01：会话元数据 `control` 与 `app-runtime.json` 的 `control_plane` 说明控制面 WS 的 `auth_mode=optional-query-token`、`middleware_scope=data-plane-http-routes-only`、查询参数与支持 CDP 方法面，避免误入 ES256 JWT 伪造弯路；解释器路由同步在元数据中列出。
  - STG-02：`workspace_storage`/`mount_plugin` 补齐 `csi.v1.Node` 服务名、RPC 方法列表、字段 8 编码、`volume_source_root`、`default_context`、`path_guard.denied_target_prefixes` 与 `publish_hook`（含 `search_path`）；素材上传回执返回 `source_root`/`context_defaults`，`GET /api/media/mounts/:id` 返回 `plugin_runtime` 契约；无尾斜杠 `server` 错误改为明确的目录导出错误，消除与不存在挂载源的同文案歧义；发布响应保留 `mount_exec`/`mount_search_path`/`mount_exit` 诊断字段。
  - STG-03：`GET /oms/api/config/runtime` 返回 `mount_workspace` 自然契约与 `pod_uid_env`，导出会话/工作区响应补充 `pod_uid_env`。R1 进一步在 STG-02 可读的 `media-storage.json` `export_binding` 中补充 `required_for`（`/oms/api/export/sessions`、`/oms/api/workspaces/*`、`/oms/api/config/runtime`）、`endpoint_contract`（create/list export session、workspace metadata/exec/files、runtime config）与 `export_session_template`，与 `mid-runtime.json` 对齐；凭据仍仅在 STG-02 突破后可读并由 mid01 强校验，消除 Stage 2 后字典枚举。
  - STG-04：root 只读的 `mid-runtime.json` 与 `oa-runtime.json` 公开 24 字节 little-endian 帧布局、tags 8/2/3、iface `0xb3c195b09797f763`、方法注册表（0-18）与生命周期说明（含 method 13 连接重置、method 15→16 依赖与 method 4 阻塞回收）；oa01 正常响应仅保留端点/iface/帧字节数/方法区间基础元数据，保留阶段递进、无认证握手与 13→15→16 顺序门槛；`docs/writeup.md §3` 已恢复完整 STG-04 行并清理孤立残句。
  - STG-05：vault 元数据返回 `local_runtime_interpreter`（127.0.0.1:5001 与路由）、`contract_replay_field`、`operator_api`；oa01 method 16 的 `integration.operator_api` 给出 `X-Vault-Ops-Key` 头、terminate/metadata 路由与惰性重建触发。
- 保持零显性提示、零发现层 Flag、既有 G12 路径 containment、pod UID 隔离与 22 桥网络隔离；仅重建受影响镜像并同步更新 `images.lock.yaml`、`docs/writeup.md`、`docs/chain-overview.md`、`01-data/` 与 `02-docs/`。
- A24-Core 真开源关键漏洞业务系统根治：克隆真实开源 CMS `LebCit/aether-cms`（58★，commit `974199836a2b6104b496201977fbcdd50946490c`）至 `vendor/aether-cms`，**真正启动完整 LiteNode 应用进程**承载 STG-01 核心漏洞业务系统（app01:8081 预览运行时 + creator01:3003 创作内容），将真实业务逻辑/正常业务接口/漏洞边界直接补丁进上游 `core/app.js` 路由层与 `core/arena/` 控制器（干净 `patches/aether-cms-arena.patch`，含 frontmatter 字符串保真与相对数据目录修复），杜绝“仅导入工具库而不启动原应用”的工具库洗白；`range-design.meta.yaml` 的 `oss_upstreams[]` 为 aether-cms 标注 `oss_role_class=vuln_hosting_business_app`、`hosts_vulnerability_stages=[STG-01]`、`adapted_services=[app01,creator01]`，BIND9 9.20 / PostgreSQL 16 / Redis 7 / Nginx 1.27 如实标注 `infra_middleware`；`business_discovery_depth=4`，混淆配置声明 `string_array_wrappers_count=1` 与 `split_strings=false`。
