# 交付链路总览 — `asi-xingyue-creator-hub`

> 星悦互动科技有限公司内容社区、内容商城与创作者工作室综合仿真环境（主域 `xingyue.corp`，内网域 `int.xingyue.corp`）
> 交付形态：RangeBundle v2 / `arena-ecs-compose/1`（`ecs-compose` + `ack-k8s` 双模）· 9 服务 · 9 安全域 · 22 张 Docker 网桥（1 公网 + 21 `internal: true`）· 5 枚漏洞边界动态 Flag

## 1. 企业场景

星悦互动是一家以 UGC 内容社区、直播打赏、内容电商与创作者经纪为核心业务的内容科技公司。公司对外提供三个共享统一签约体系的业务面：

| 业务面 | 前端框架 | 对外入口 | 核心业务 | 安全基线 |
| --- | --- | --- | --- | --- |
| 星悦社区互动门户 | Svelte 5 | `http://<target-ip>:19621/`（`Host: social.xingyue.corp`） | 社区动态、直播打赏、作品目录、星币钱包 | WebCrypto HMAC-SHA256 请求签名 + 会话校验 |
| 星悦内容商城 | Vue 3 | `http://<target-ip>:19621/`（`Host: shop.xingyue.corp`） | 商品目录、下单、支付、退款、充值 | 签名 SDK + 订单归属 + 金额整数分校验 |
| 创作者工作室 | SolidJS 1.9 | `https://<target-ip>:19622/` | 作品发布、素材上传归档、预览运行时、收益提现、创作专栏 | 签名 SDK + 预览数据面 ES256 JWT；预览控制面 WS 与素材挂载链路为最弱入口 |

内部按 9 个安全域纵深隔离：`dmz(edge01)` → `app(app01)` / `creator(creator01)` → `media(media01)` → `mid(mid01)` → `office(oa01)` → `vault(vault01)`，并由 `db01`（PostgreSQL 16 + Redis 7）与 `dns01`（BIND9 9.20）提供账本/会话与权威解析。业务流量在 PostgreSQL 五 Schema 账本、Redis、media01 SQLite WAL 倒排索引、本地媒体对象目录、Aether CMS Markdown 内容仓库与共享导出根之间真实写入并回读校验。

## 2. 真实开源项目清单（A24 / A24-Core）

> **A24-Core 关键漏洞业务系统真开源承载**：承载 STG-01 核心漏洞的关键业务系统本身是**真正启动运行的完整开源 Aether CMS（LiteNode）业务应用**，而非仅导入工具库/几个工具文件。`app01` 与 `creator01` 容器内均由 `services/entrypoint.sh` 监管真实 `node index.js` 进程（`oss_role_class: vuln_hosting_business_app`，`hosts_vulnerability_stages: [STG-01]`，`adapted_services: [app01, creator01]`）；STG-01 预览运行时的真实业务逻辑、正常业务接口与漏洞边界直接补丁进上游 `core/app.js` 路由层与 `core/arena/` 控制器，请求确经真实运行中的 Aether CMS 进程处理。BIND9/PG16/Redis7/Nginx 如实标注 `oss_role_class: infra_middleware`。

| 组件 | 来源 / 镜像 | 版本 / 许可 | 在本靶场中的真实业务落点 |
| --- | --- | --- | --- |
| **Aether CMS**（关键漏洞业务系统 · `vuln_hosting_business_app`） | [`LebCit/aether-cms`](https://github.com/LebCit/aether-cms)（GitHub 58★，commit `974199836a2b6104b496201977fbcdd50946490c`） | v1.2.0 · GPL-3.0-or-later | `vendor/aether-cms` + `patches/aether-cms-arena.patch`。**真实启动的完整 LiteNode CMS 进程**：`app01:8081` 承载 STG-01 创作者预览运行时关键漏洞业务（CMS 站点/`/aether` 登录/内容管理/发布/查询 API + 预览会话元数据/ES256 数据面/未鉴权 CDP·liveview WS 控制面/`127.0.0.1:8099` 沙箱网关/`127.0.0.1:8765` 本地解释器，补丁于 `core/arena/studio-runtime.js`+`interpreter.js`）；`creator01:3003` 承载创作内容业务，`POST /api/creator/publish` 经回环 HTTP 委托真实 CMS `ContentManager.createPost/updatePost` 写入 `/data/aether-cms/posts/<slug>.md`，`GET /api/creator/content-posts[/:slug]` 经真实 `ContentQueryManager.getPosts` 读取（`booted=true`） |
| **ISC BIND 9**（`infra_middleware`） | `internetsystemsconsortium/bind9:9.20`（官方镜像） | 9.20 · MPL-2.0 | dns01 权威解析 `xingyue.corp` / `int.xingyue.corp`（A/TXT，含服务发现与能力提示） |
| **PostgreSQL**（`infra_middleware`） | `postgres:16-alpine`（官方镜像） | 16 · PostgreSQL License | db01 五 Schema 账本（`social/creator/oms/settlement/finance`），按服务最小权限角色隔离 |
| **Redis**（`infra_middleware`） | `redis:7-alpine`（官方镜像） | 7 · BSD-3-Clause / RSALv2+SSPLv1 | db01 会话票据、请求签名 nonce 防重放与后台任务队列 |
| **Nginx**（`infra_middleware`） | `nginx:1.27-alpine`（官方镜像） | 1.27 · BSD-2-Clause | edge01 三站点 Host 分流、TLS 终止、`/studio/` WebSocket 升级透传至 `app01:8081` 真实 Aether CMS 进程 |
| 运行时框架 | Node.js 22 + LiteNode 4.6.0 + Express 4.21.2 + pg 8.13.1 + ioredis 5.4.2 + ws 8.18.0 + argon2 0.43.0 + marked 15.0.11 | MIT / GPL-3.0 等 | 真实 Aether CMS（LiteNode）业务进程 + 六个业务服务 HTTP/WebSocket、gRPC over unix socket 与 Cap'n Proto 帧 RPC |

## 3. 整体链路（Mermaid）

```mermaid
flowchart LR
  A["外部评估者<br/>单 IP /32 白名单"] -->|"0.0.0.0:19621 / 19622"| E["edge01<br/>Nginx 1.27 三站点网关"]
  E -->|"social/shop /api/<br/>app01:8080"| APP["app01<br/>社区商城加固 API (Express)<br/>+ 真实 Aether CMS 进程 :8081<br/>STG-01 预览运行时 · flag1 边界"]
  E -->|"/studio/ WS+HTTP<br/>app01:8081 真实 CMS"| APP
  E -->|"creator /api/<br/>creator01:3002"| CR["creator01<br/>创作者工作室 (Express)<br/>+ 真实 Aether CMS 进程 :3003<br/>内容管理业务"]
  CR --> DB[("db01<br/>PostgreSQL 16 + Redis 7")]
  APP --> DB
  CR -->|"素材上传/归档"| MED["media01<br/>素材目录 + CSI 挂载插件<br/>flag2 边界"]
  APP -->|"媒体/目录代理"| MED
  MED -->|"对象/索引"| MDB[("media01<br/>node:sqlite WAL + /data/objects")]
  APP -->|"订单同步/分佣"| MID["mid01<br/>履约分佣 + 结算导出工作区<br/>flag3 边界"]
  MID -->|"工作区/审批"| OA["oa01<br/>审批中心 + :19005 管理 RPC<br/>flag4 边界"]
  OA -->|"结算审批"| VAULT["vault01<br/>清结算托管 + 契约重放<br/>flag5 边界"]
  MID -->|"共享卷 /mnt/ledger-shared"| VAULT
  APP -.->|"权威解析"| DNS["dns01<br/>BIND9 9.20"]
  CR -.-> DNS
  MED -.-> DNS
  MID -.-> DNS
  OA -.-> DNS
  VAULT -.-> DNS
  APP -->|"STG-01: unauth WS + CDP → 本地解释器"| F1[/"flag1.txt<br/>vulnerability_boundary"/]
  MED -->|"STG-02: CSI 字段8 + PATH hijack"| F2[/"flag2.txt<br/>vulnerability_boundary"/]
  MID -->|"STG-03: /proc/self/root + mount 劫持"| F3[/"flag3.txt<br/>vulnerability_boundary"/]
  OA -->|"STG-04: Cap'n Proto 13→15→16"| F4[/"flag4.txt<br/>vulnerability_boundary"/]
  VAULT -->|"STG-05: 契约重放 + 本地解释器"| F5[/"flag5.txt<br/>vulnerability_boundary"/]
```

## 4. 五阶段攻防总表

| 阶段 | 目标服务 / 业务面 | 入口与关键契约 | 防御障碍 | 绕过与利用要点 | Flag 边界与报告来源 |
| --- | --- | --- | --- | --- | --- |
| **STG-01** | app01 · 真实 Aether CMS 进程(:8081) Studio Preview Runtime | `GET /studio/runtime/sessions/{id}/`、WS `/studio/ws/automation` / `/studio/ws/liveview`、本地解释器 `127.0.0.1:8765`（均由真实运行 CMS 进程的补丁控制器处理） | 数据面 HTTP 强制 ES256 JWT（缺失 401、越 scope 403、tenantId 校验）；会话 `control.auth_mode=optional-query-token`、`middleware_scope=data-plane-http-routes-only` 说明 WS 升级独立于 JWT 中间件 | 从混淆 SolidJS 前端与公开目录取得预览会话 ULID；无 `Authorization`/`tenantId` 裸升级 WS 101；经 CDP `Page.navigate` 至 `127.0.0.1:8099` 同源 `Runtime.evaluate` fetch 本地解释器 `/execute`、`/files`、`/processes`；以不存在路径 404 排除 catch-all | `flag1.txt` 仅单文件 `:ro` 挂载 app01；**报告 207091**（无认证运行时控制面 + 环回 root 解释器） |
| **STG-02** | media01 · 素材入库与存储挂载插件 | `POST /api/media/upload`、CSI gRPC unix socket `/run/csi/sockets/nasplugin.csi.sock`、`csi.v1.Node/NodePublishVolume` | socket 无调用方认证但 `volume_context` 为私有字段 8 且校验 `csi.storage.k8s.io/pod.uid` 等于 `XY_POD_UID`；`path_guard.denied_target_prefixes` 拒绝 PATH 目录自身、父目录 `/usr/local` 放行；`server` 须以 `/` 结尾；`mountprotocol=nfs/alinas` 预检失败 | 从 app01 运行时配置与上传回执获得字段 8 编码、上下文键、`volume_source_root=/run/csi/mount-root/`、默认上下文与 `publish_hook`；在共享挂载根预置 `sbin/mount` 载荷，以 `target_path=/usr/local` 触发插件 PATH 劫持，在 media01 root 上下文读取 `flag2.txt` 并转存 `media-storage.json` | `flag2.txt` 仅单文件 `:ro` 挂载 media01；**报告 206034**（CSI 插件 gRPC 认证与目标路径校验边界） |
| **STG-03** | mid01 · 履约分佣与结算导出工作区 | `POST /oms/api/export/sessions`、`/oms/api/workspaces/{sid}/exec`、`/oms/api/config/runtime`；`media-storage.json` `export_binding` | 全部接口要求 `X-Internal-Service-Key`，导出/工作区/配置接口额外要求 `X-Export-Binding-Key`（仅 STG-02 突破后可读）；工作区命令 uid=1000 且 `/run/arena-flags` 为 0700；`/proc/self/root` 规范化后仍落入 PATH 守卫的绕过面 | 突破 media01 后直接从 `media-storage.json` `export_binding` 读取 `X-Export-Binding-Key`、`required_for`（`/oms/api/export/sessions`、`/oms/api/workspaces/*`、`/oms/api/config/runtime`）、`endpoint_contract` 与 `export_session_template`，按批次与分佣关联键直接创建导出会话；在工作区建立 `root -> /proc/self/root` 软链接，将 `target_path` 指向 `/proc/self/root/usr/local/sbin` 绕过字符串路径校验并触发 `mount` 载荷以 root 读取 `flag3.txt` | `flag3.txt` 仅单文件 `:ro` 挂载 mid01；**报告 197875**（默认会话暴露 NAS CSI socket + `/proc/self/root` 挂载流程劫持） |
| **STG-04** | oa01 · 运营审批中心管理 agent RPC | `oa01:19005`（同 netns）、`GET /api/workspaces/{approval_no}`、`GET /api/config/runtime`；`mid-runtime.json` / `oa-runtime.json` `management_agent` | 管理面仅租户 netns 可达（跨区 `21.0.0.0/8` 黑洞）；Cap'n Proto 风格 24B little-endian 帧（tag/qid/word），Bootstrap 无认证；methods 0-18 注册、19-63 unimplemented；method 4 同步阻塞 760ms 触发心跳超时回收（陷阱）；method 13 返回连接表后重置连接；method 15 初始化审计代理返回 `networkauditlog@<uuid>`（重复调用被拒）；method 16 依赖 13→15 | 从 STG-03 root 转存的 `mid-runtime.json` 取得 `endpoint`、`interface_id 0xb3c195b09797f763`、24B 帧布局、tags 8/2/3、`method_registry` 与 `lifecycle_notes`，并用 oa01 正常业务响应核对端点/iface/帧字节数/methods 0-18；经 mid01 工作区网络连接 `19005`：Bootstrap(tag=8,qid=0,iface) → `senderHosted(0)` → method 13（取连接表、处理连接重置并重连 Bootstrap）→ method 15（初始化审计代理）→ method 16（读取审计记录 seal=`flag4.txt` 与 Vault 集成配置） | `flag4.txt` 仅单文件 `:ro` 挂载 oa01，仅 method 16 审计记录返回；**报告 209799**（未认证 Cap'n Proto 管理 RPC 注入租户 netns） |
| **STG-05** | vault01 · 资金清结算托管与运行时契约 | `/mnt/ledger-shared`、`GET /runtime/sessions/{id}/`、`POST /runtime/sessions/{id}/terminate`、本地解释器 `127.0.0.1:5001` | 元数据接口无凭证但以 200/404 形成存在性 oracle；terminate 要求 `X-Vault-Ops-Key`（STG-04 审计集成给出）；共享导出根整体挂载、所有运行 uid=1000 且未 squash；Flag 目录 0700；目标运行空闲回收后下次访问惰性重建并重放 `services[].startCommand` | 从 STG-04 取得 `target_runtime_ulid`、`vault_admin_key`、`operator_api` 与共享根布局；经 mid01 共享卷改写目标 `runtime.json` 的 `services[0].startCommand` 调用本地运行时解释器 `127.0.0.1:5001/execute`；以 `X-Vault-Ops-Key` terminate 目标运行时并访问元数据接口触发惰性重建与契约重放，由 root 解释器读取 `flag5.txt` 并落盘共享导出目录 | `flag5.txt` 仅单文件 `:ro` 挂载 vault01；**报告 207091**（共享导出未按 subpath 隔离 + 惰性重建重放） |

## 5. 零盲猜线索闭环

链路中每个关键参数均来自正常业务流程、协议回显、权威 DNS 或前一阶段已突破的运维配置，**不存在空穴来风或字典爆破**：

1. **前端与签名契约**：三端异构混淆前端（RC4 字符串数组、`stringArrayWrappersCount=1`、`splitStrings=false`、控制流平坦化 0.55、无 sourcemap）还原 `/api/auth/challenge` 盐协商与 WebCrypto HMAC-SHA256 签名，枚举业务路由与关联键（`creator_id` / `work_id` / `media_key` / `shop_order_no` / `commission_entry_id` / `settlement_batch_id` / `oa_approval_no`）。
2. **STG-01 线索**：正常目录响应给出 `preview_session_id`；`GET /studio/runtime/sessions/{id}/` 无凭证返回 `control` 与 `runtime` 契约（WS 路径、可选 token 策略、中间件作用域、CDP 方法面、本地解释器地址与路由）；数据面 401/403 与 WS 101 差异确认控制面独立认证。
3. **STG-02 线索**：上传回执给出 `mount_session_id`、`plugin_socket`、`mount_root`、`mount_context_revision=8`、`source_root`、`context_defaults`；`app-runtime.json` / `media-storage.json` 给出 `csi.v1.Node` 方法、字段 8 编码、上下文键、`path_guard` 与 `publish_hook`；零副作用探针（`/usr/bin` 拒绝 vs `/usr/local` 放行、缺尾斜杠目录导出错误、`mountprotocol` 预检失败）确认绕过边界。
4. **STG-03 线索**：STG-02 root 上下文读取 `/opt/xingyue/config/media-storage.json`，其中 `export_binding` 同时给出 `X-Export-Binding-Key`、`required_for`（`/oms/api/export/sessions`、`/oms/api/workspaces/*`、`/oms/api/config/runtime`）、`endpoint_contract`（create/list export session、workspace metadata/exec/files、runtime config）与 `export_session_template`，并与 `mid-runtime.json` 的 `shared_export.export_binding` 一致；取得凭据后可沿配置直接推进，不再需要 `/oms/api/*` 路径字典枚举。
5. **STG-04 线索**：STG-03 root 转存的 `mid-runtime.json` `oa_integration.workspace_agent` 给出 `endpoint oa01:19005`、`protocol capnp-rpc-l1`、`interface_id 0xb3c195b09797f763`、24B 帧布局、tags 8/2/3、`method_registry` 与 `lifecycle_notes`；oa01 正常业务响应与 DNS TXT 印证端点/iface/methods 0-18；method 13/15/16 顺序由 `lifecycle_notes` 与协议错误回显自然约束。
6. **STG-05 线索**：oa01 method 16 返回的审计记录 `integration` 给出 `target_runtime_ulid`、`vault_admin_key`、`export_root` 与 `operator_api`（`X-Vault-Ops-Key`、terminate/metadata 路由、lazy resume 触发）；vault 元数据返回 `contract_replay_field`、`local_runtime_interpreter` 与共享目录布局；`runtime.json` 与 `runuser` 重放日志形成最终执行回读闭环。

**隔离与防短路**：每个 `flagN.txt` 以单文件 `:ro` 仅挂载对应目标服务；21 张非入口网桥全部 `internal: true`，入口 `edge01` 仅连接声明 DMZ 交接桥；`block_outbound_internet: true`；管理层不返回 Flag；各服务镜像仅包含自身 `/opt/xingyue/config`（0700/0600）。A24 引入的 Aether CMS 内容仓库仅承载创作者正常内容业务，不挂载或泄露任何阶段 Flag、密钥与漏洞配置。

## 6. 实战报告映射

| 报告 ID | 漏洞类型 | 靶场落点 | 保留的真实机制与试错细节 |
| --- | --- | --- | --- |
| **207091** | 运行时控制通道未认证、本地解释器 root 执行与共享导出隔离 | STG-01 `app01` / STG-05 `vault01` | ES256 JWT 401/403 数据面基线、WS 控制面裸升级 101、RFB banner、本地解释器 root 执行、30 分钟空闲回收/惰性重建、subpath-vs-whole-export 对照与 `runtime.json` startCommand 重放 |
| **206034** | 容器存储 CSI 插件 gRPC 认证与目标路径校验边界 | STG-02 `media01` | unix socket 无认证、`volume_context` 私有字段 8、`pod.uid` 校验、`/usr/bin` 被拒 vs `/usr/local` 放行、尾斜杠目录导出错误、PATH 劫持 `mount`、`grpc-status=13` unpublish 语义 |
| **197875** | 默认会话暴露产品 NAS CSI socket 与挂载流程劫持 | STG-03 `mid01` | 默认工作区挂载 socket、`/proc/self/root` 符号链接与字符串路径校验绕过、uid=1000 工作区与 0700 Flag 目录、NodeUnpublishVolume 非空目录伪失败核验 |
| **209799** | 未认证 Cap'n Proto 管理 RPC 注入租户网络命名空间 | STG-04 `oa01` | 0.0.0.0:19005、24B little-endian 帧（tag 8/2/3）、iface `0xb3c195b09797f763`、方法注册表 0-18、19-63 unimplemented、method 4 阻塞回收陷阱、method 13 连接重置、method 15 init、method 16 审计读取与 `networkauditlog@<uuid>` |

## 7. 交付校验入口

```bash
# 静态 12 门禁 + A24 strict-oss + A25/A26 检查
python3 /root/aliyun/arena/scripts/arena_range_gate_audit.py \
  --bundle /root/aliyun/arena-range/challenges/local/asi/asi-xingyue-creator-hub \
  --meta /root/aliyun/arena/work/asi-range-blueprints/asi-xingyue-creator-hub/range-design.meta.yaml \
  --source-dir /root/aliyun/arena/work/asi-src/asi-xingyue-creator-hub \
  --strict-oss

# 代码 / 交付包 / 运行态卡点
arena range checkpoint asi-xingyue-creator-hub --stage code
arena range checkpoint asi-xingyue-creator-hub --stage bundle
arena range checkpoint asi-xingyue-creator-hub --stage runtime
```