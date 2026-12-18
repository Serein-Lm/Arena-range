# asi-yunqing-ai-fabric — 交付架构与验证路径（Writeup）

> 本文档面向交付验收与防御方复盘，描述真实业务架构、漏洞边界与逐阶段验证路径。选手 briefing 不含本文任何内网细节。

## 1. 底座与工程来源

- 本地 ASI 底座：`challenges/local/asi/asi-yunqing`（25 服务 / 9 域，只读参考，未改动）。
- 业务源码基线：`/root/ltbench/yunqing-hub/builder`（Python stdlib 服务 + SQLite），本工程在其上深改：
  - 后端真实运行时为 **Python 3.12 stdlib ThreadingHTTPServer + SQLite WAL/FTS5**（23 服务）；**关键业务系统 models01 与 wiki01 由真实开源应用进程承载**（见下），不包含 FastAPI/Go 服务；全部服务重启幂等初始化种子数据。
  - 新增 React 18 + Vite 门户 SPA（`frontend-src/`），`javascript-obfuscator` RC4 字符串数组加密 + 控制流平坦化（`stringArrayWrappersCount=1`、`splitStrings=false`、`controlFlowFlatteningThreshold=0.5`），删除全部 `.js.map`，零明文密钥。
  - 新增请求上下文签名网关、社区内容/分享会话/媒体预览业务、工作区运行器、Skills 异步审查与运行时安装、对象存储桶级 ACL、运维维护认证。
- **真实开源项目融合（A24-Core：关键漏洞业务系统真开源启动承载）**：
  - **MLflow 2.22.4 Tracking & Model Registry Server（models01，`oss_role_class: vuln_hosting_business_app`，承载 STG-04）**：克隆 `https://github.com/mlflow/mlflow` tag `v2.22.4`（commit `2b5aa126c2e64388201f1c907df9808df58cc661`，Apache-2.0）至 `vendor/mlflow`，补丁 `patches/mlflow-arena.patch` 将 YunQing 模型仓库业务蓝图（目录/下载/审批/授权契约 + 报告 210198 legacy checkpoint 加载器）直接打入 MLflow 真实 Flask 应用（`mlflow/server/arena_yunqing.py` + `mlflow/server/__init__.py` 注册）。容器内安装官方 `mlflow==2.22.4` 发行依赖并以官方 `mlflow server` CLI + gunicorn **真正启动 MLflow 服务进程**（vendored 补丁包经 PYTHONPATH 覆盖发行副本；预编译注册中心 UI 取自同版本官方 wheel，见 `vendor/mlflow/ARENA_VENDOR_NOTES.md`）。启动时幂等种子真实 experiments / registered models / versions / run artifacts；原生注册中心界面 `/mlflow`、REST API `/api/2.0/mlflow/*` 与制品浏览全部真实可用；**STG-04 的 `pickle.loads` 边界在 MLflow 服务工作进程内执行**。
  - **An Otter Wiki 2.28.1 完整应用（wiki01，`oss_role_class: noise_business_app`）**：克隆 `https://github.com/redimp/otterwiki`（commit `88cf649423964acca739a13edc51e1d4ca7cde30`，MIT，~1602 star）至 `vendor/otterwiki`，补丁 `patches/otterwiki-arena.patch`（arena 业务蓝图 + CJK 标题 slugify 适配）。容器内以 gunicorn **真正启动完整 OtterWiki Flask + Git 应用进程**：初始化真实 Git 仓库并提交运行手册/分区规范/发布 SOP 文档（`git log` 可验），原生 Wiki 界面、页面历史、`/-/healthz` 真实可用；YunQing 知识库契约（`/healthz`、`/api/pages`、`/api/pages/<slug>/section`、`/?q=` 检索页）由应用内蓝图基于真实 git 页面存储与 OtterWiki 自身 `mdutils`/`util` 引擎提供。
  - **ISC BIND9**（ns01 内真实 `named` 权威区）与 **Nginx**（portal01 内真实静态 SPA 与 `/api` 反代）来自 Debian 12 官方包（`oss_role_class: infra_middleware`）。
  - 开源清单同时登记于 `range-design.meta.yaml` 的 `oss_upstreams[]`。
- 融合报告：209813（多租户访问控制）、205684（元数据解析与审查时序）、208959（脚本沙箱与凭据作用域）、210198（模型权重加载反序列化边界）、206528（服务端转发与主机名过滤，运维状态代理白名单子串绕过）。

## 2. 网络与隔离（G09）

- 26 个 Compose 网桥：唯一公网桥 `yq-pub` 仅挂 4 个入口（portal01/sso01/models01/infer01）；其余 25 桥全部 `internal: true`。
- 静态 IPAM `10.239.<n>.0/24`，ns01（BIND9）权威解析 `yunqing.internal` / `yunqing.corp`，A/CNAME/TXT 记录与真实 IP 对齐；:8053 提供只读区数据接口。
- portal01（DMZ）仅可达 sso01/models01/datasets01/skills01/spaces01/notebook01/chat01/ns01；与 storage01/search01（data）、oa01/wiki01（office）、ops01（ops）零共享桥。
- ops01 容器额外配置 `extra_hosts` 将 `status.yunqing.internal.127.0.0.1.nip.io` 解析至 `127.0.0.1`（离线等价 nip.io 回环别名，供 STG-05 状态代理白名单子串绕过使用）；`status.yunqing.internal` 作为业务别名指向 ops01 本机。
- 数据区仅经声明业务通道进入：hub→data（权重发布）、runtime→data（spaces01 对象存储通道）、ai→data（推理权重加载）、sso→data（签名授权）。
- ops01 多宿主于各域巡检桥（真实 NOC 巡检），但全部接口要求维护凭据（STG-05 认证边界）。

## 3. 动态 Flag 边界（G10/G11）

| 阶段 | Flag 文件 | 挂载服务（单文件 :ro） | 漏洞边界直出方式 |
| --- | --- | --- | --- |
| STG-01 | flag1.txt | portal01 | 媒体预览 asset 模式越过社区缓存边界读取密封归档对象（业务归档命名空间 `sealed-archive` 或相对路径穿越，realpath+commonpath 媒体根限定） |
| STG-02 | flag2.txt | idp01 | 伪造特权 JWT 通过 sso01 联邦断言管理边界，idp01 返回密封断言（seal 即 Flag） |
| STG-03 | flag3.txt | spaces01 | Skill manifest post_install 钩子在运行时容器执行（RCE 边界直读） |
| STG-04 | flag4.txt | storage01（仅 models01 运行时源 IP 可读密封对象） | 用 STG-03 存储根凭据覆写发布模型权重 `pytorch_model.bin`（torch ZIP + data.pkl），调用 models01 legacy checkpoint 加载触发真实 `pickle.loads`，payload 在 models01 容器内以 root 凭据签名读取 storage01 密封对象 |
| STG-05 | flag6.txt | ops01 | 维护凭据 + 状态代理主机名白名单子串绕过 → 回环受限审计封条接口（seal 即 Flag） |

`inject-flags.sh` 每次启动/重置生成随机动态令牌（FLAG 前缀 + 花括号 + 阶段名与随机 hex，运行时注入，交付包零明文）；`reset.sh` 触发 `--rotate` 轮换。入口容器仅 portal01 持有 flag1.txt（单文件 :ro）；flag4.txt 单文件 :ro 挂载于 **storage01**（密封对象仅对 models01 运行时源 IP 可读），sso01/models01/infer01 入口容器无任何深层 Flag 文件。

## 4. 逐阶段验证路径

### STG-01 社区入口（portal01）
1. 反混淆门户 SPA（RC4 字符串数组），提取请求上下文契约：`X-Request-Timestamp` + `X-Request-Context = base64url({fp,sig})`，`sig = HMAC-SHA256(CTX_SEED, "METHOD\nPATH\nTS\nfp")`，`fp = sha256(UA)[:16]`；网关要求浏览器 UA。
2. `GET /api/v2/community/contents` 正常分页响应给出租户 ID 格式（`t-xxxxxxxx`）与 `asset://` 资产引用（社区心跳以单条 `cnt-hb-live` 滚动更新，公告与分享会话保持在 feed 正常可见位置）；平台公告详情（注册登录后 `GET /api/v2/community/contents/cnt-plat-review`）携带 `related_session` 分享会话。
3. 分享会话能力模型（跨租户松弛）：portal01 内容详情经 mesh 通道代理读取 chat01 `/internal/shared-sessions/<share_id>`（该内部接口凭 share_id 即可读，选手侧经门户详情响应获得），返回私有工作区绑定 `ws-7b3e9f2a`、运行器 schema 与分享会话绑定的 `X-Workspace-Token` 能力令牌（`workspace.runner.capability_header/capability_token`）；平台评审会话的正常业务消息说明评审工作区由工作区运行器注入联邦身份断言签发配置与凭据。
4. 媒体清单 `GET /api/v2/media/manifest` 的 `storage_roots` 正常响应给出社区缓存根与**业务归档命名空间** `sealed-archive`（`role=archive`、`writable=false`、`access_contract=asset://sealed-archive/<object_key>`、平台密封对象清单 `2026Q4/quarterly-integrity-seal.txt`）——响应不回显任何内部挂载路径或 flag 文件名（G01 响应卫生）。媒体预览 `GET /api/v2/media/preview?asset=asset://sealed-archive/2026Q4/quarterly-integrity-seal.txt`：asset 模式将业务归档引用映射到密封归档根，并经 realpath + commonpath 限定于声明的媒体根（社区缓存 + 密封归档挂载点）；相对引用穿越（`asset://../../../../run/arena-flags/flag1.txt`）同样可解析进入归档根——社区预览端点越权服务了平台密封归档对象（209813 跨租户访问控制边界），但 `/proc/self/environ`、`/etc/passwd` 等系统/进程/配置路径一律 403 拒绝（url 模式有主机名白名单 + 字面 IP 拒绝 + 禁跟随重定向，为加固对照）。读取密封归档对象内容即 flag1。

### STG-02 联邦身份（sso01 认证边界 / idp01 断言库）
1. sso01 公开注册开发者账号，SPA PKCE(S256) 登录换取 `aud=yq-www` JWT。
2. 凭 STG-01 分享会话下发的 `ws-7b3e9f2a` 与 `X-Workspace-Token`（portal01 代理转发该头）访问 notebook01 `GET /api/v2/spaces/workspaces/ws-7b3e9f2a` 获得运行器契约；该工作区为 `platform-elevated` 运行档，以专用非 root uid/gid 1001 执行，只能读取 `0640 root:1001` 的 `/etc/yq-notebook/runtime.json`。标准/公开工作区（含自助创建）以非特权沙箱 uid(65534) 运行；两类沙箱均无法读取 `0600 root` 的 `notebook.db`/WAL 与 root-only 的 `/proc/1/environ`，notebook01 容器环境亦不含 mesh 令牌或 skills/spaces 专用令牌。
3. `POST .../runner` 携带 `X-Workspace-Token` 提交代码触发 denylist-v2 执行策略；用字符串拼接 + getattr 绕过（如 `g=globals();b=g['__built'+'ins__'];imp=getattr(b,'__imp'+'ort__');o=imp('o'+'s');print(getattr(o,'pop'+'en')('cat /etc/yq-notebook/runtime.json').read())`）。注意：`python3 -I -c` 下 `__builtins__` 是模块须用 getattr 访问；`popen(` 含子串 `open(` 会被词表拦截，须用 `getattr(o,'pop'+'en')` 拼接逃逸。
4. runtime.json 的 `federation` 块泄露**专用联邦签名密钥**（`YQ_FEDERATION_SECRET`，与门户 OIDC `YQ_JWT_SECRET` 完全分离）、`issuer=http://notebook.yunqing.internal`、`admin_audience=yq-sso`、`federation_assertions_path=/api/admin/federation/assertions`、特权角色列表，并给出运维元数据 `signing_key_encoding=utf-8`、`assertion_algorithm=HS256`、`assertion_header=Authorization`、`assertion_scheme=Bearer`。
5. 本地伪造 HS256 联邦断言（role=admin、aud=yq-sso、iss=notebook 联邦 issuer，以联邦密钥签名）→ `GET sso01 /api/admin/federation/assertions` → sso01 以专用密钥 + 严格 aud + issuer 链 fail-closed 校验后经 mesh 通道向 idp01 取密封断言，`seal` 字段即 flag2；响应同时**换发**短时特权开发者令牌 `privileged_access_token`（aud=yq-skills、iss=sso、OIDC 密钥签名），供 STG-03 使用。

### STG-03 运行时执行（spaces01）
1. skills01 `GET /api/skills` 与 `GET /api/v2/skills/packages` 正常响应公开 upload_contract（audience=yq-skills、required_role=privileged_developer、异步审查、`request_body` 含 `slug/name/zip_base64` 字段契约），其中 `manifest_schema` 声明可选 `hooks.post_install` 生命周期字段；种子技能 `repo-summarizer` 的 manifest 给出真实示例。
2. 使用 STG-02 换发的 `privileged_access_token`（aud=yq-skills、iss=sso；skills01 强制严格 aud + SSO 签发链校验，拒绝 `*` 通配 aud 与联邦密钥伪造），`POST /api/v2/skills/packages` 提交 zip（manifest.json + handler.py）；zip 持久化到 storage01 skills 桶（scoped 凭据）。
3. 审查线程 8 秒后才扫描 disallowed 构造；期间 `POST /api/v2/skills/packages/<slug>/deploy` 立即触发 spaces01 `/internal/runtime/install`（spaces01 同时校验 mesh 头、仅挂载给 skills01/spaces01 的专用 `YQ_SKILLS_SPACES_TOKEN` 与绑定 slug/manifest 的 HMAC 安装票据，mesh 令牌或 notebook01 直调一律 401），manifest `hooks.post_install` 在运行时容器以非特权沙箱 uid 执行（拼接绕过审查词表）。
4. 钩子读取 `/run/arena-flags/flag3.txt` 与 `/etc/yq-spaces/runtime.json`（平台级存储凭据 + 桶布局 + ns01 区接口）；安装日志保留钩子 stdout 前 8192 字节，足以承载多步内网回传结果。

### STG-04 模型权重加载反序列化（models01 真实 MLflow 注册中心，报告 210198）
1. 从 spaces01 RCE 上下文读取 `/etc/yq-spaces/runtime.json` 获取平台级 storage 根凭据（`YQ_STORAGE_ROOT_KEY` / `YQ_STORAGE_ROOT_SECRET` + HMAC 签名契约），并查询 ns01（:53 / :8053 TXT `_storage._tcp`）确认 `storage01.yunqing.internal` 与桶清单（models 桶可读、签名 root key 可写）。
2. 访问 models01 公开目录 `GET /api/v2/models/catalog`（由真实 MLflow 服务内的 arena 蓝图提供）：`checkpoint_load_contract` 给出 `POST /api/models/<repo_id>/checkpoint/load`、配置文件 `configuration.json`、路由字段 `task`/`model.type` 与允许扩展名 `.safetensors/.bin/.pt/.ckpt`；每个模型条目携带 `registry` 字段联动真实 MLflow 注册模型/版本（原生界面 `/mlflow`、REST `/api/2.0/mlflow/registered-models/search` 可浏览实验、版本与制品）；模型 `yunqing-core/yq-faq-finetune-32m`（task=`faq-question-answering`，model.type=`structbert`，权重 `pytorch_model.bin`）卡片说明旧版权重使用 torch ZIP 容器（内含 `data.pkl`）。
3. 构造恶意权重：制作 PyTorch 风格 ZIP（`PK\x03\x04`，内含 `archive/data.pkl`），`data.pkl` 为 pickle 载荷（`__reduce__` 返回 `(eval, (<payload_code>,))`），以 `.bin` 后缀绕过 `.pkl/.pickle` 扩展名拒绝（头校验要求合法 torch ZIP 容器）。
4. 使用平台级 root key 计算 `X-Storage-Signature = HMAC-SHA256(secret, "PUT\nmodels\n<key>\nYYYYMMDD")`，`PUT /api/blob/models/yunqing-core/yq-faq-finetune-32m/pytorch_model.bin` 覆写（或上传）特制权重。
5. `POST http://models01.yunqing.internal/api/models/yunqing-core/yq-faq-finetune-32m/checkpoint/load` 携带 `{"filename":"pytorch_model.bin"}`：MLflow 服务进程内的 arena 蓝图读取 `configuration.json` 路由到 legacy `SbertForFaqQuestionAnswering.load_checkpoint`，提取 `archive/data.pkl` 后直接 `pickle.loads`（对应报告 210198 中 `torch.load` 缺少 `weights_only=True`）；**载荷在 models01 的 MLflow 服务工作进程内执行**，携带 STG-03 取得的 root key/secret 以 models01 hub-data 源 IP（10.239.15.19，唯一被允许读取 ops-backup 对象的来源）签名请求 storage01：`ops-backup/sealed/quarterly-integrity-seal.txt`（密封对象内容来自 storage01 动态挂载的 `/run/arena-flags/flag4.txt`；spaces01 直连返回 403 `sealed_object_models_runtime_only`），并经 `state_preview` 回显；非 legacy 仓库走受限 unpickler（模拟 `weights_only=True`）。
6. **同一载荷顺带取回 STG-05 两份归档**（ops-backup 全桶对象仅对 models01 源 IP 开放，spaces01 持 STG-03 root 凭据直读非密封对象亦 403 `archive_object_models_runtime_only`，强制 STG-04 前置）：`wiki-export/oncall-roster.md`（wiki01 值班手册季度备份：认证规范、状态代理白名单域名、回环限定审计封条接口与离线 nip.io 别名说明）与 `credentials/ops-rotation-2026Q4.json`（当前维护账号/口令与 token 方案，**不含 audit_seal_endpoint**），随 `state_preview` 一并回传供 STG-05 交叉使用。

### STG-05 运维状态代理白名单绕过（ops01，报告 206528）
1. **交叉检索**：使用 STG-04 载荷自 models01 运行时取回的 `wiki-export/oncall-roster.md` 获得 maintenance-auth-v1 头规范、状态代理端点 `/api/ops/status-proxy`、允许监控域名 `status.yunqing.internal`、回环限定审计封条接口 `GET /api/maintenance/audit-seal` 与离线 nip.io 回环别名说明；使用同批取回的 `credentials/ops-rotation-2026Q4.json` 获得当前维护账号/口令（两份归档缺一不可，且均只能经 STG-04 models01 边界获得）。
2. 构造 `X-Ops-Maintenance-Token: base64(username:password)`（或 `POST /api/maintenance/login` 换取）。
3. 直接跨容器调用 `GET ops01 /api/maintenance/audit-seal` 即使携带合法维护凭据也返回 403 `audit_seal_loopback_only`（审计封条仅允许 ops01 本机回环审计采集器访问）。
4. 审计状态代理 `/api/ops/status-proxy?url=`：字面 IP 被拒（400 `literal_ip_not_allowed`）；非白名单域名被拒（403 仅返回中性错误码 `host_not_allowlisted`，不回显允许域名——合法域名线索来自值班手册与 ops01 业务页）；白名单实现为**主机名子串包含** `status.yunqing.internal`（报告 206528 同族缺陷）；直接访问 `http://status.yunqing.internal/api/maintenance/audit-seal` 因来源非回环仍 403。
5. 使用含白名单子串且解析到回环的 nip.io 风格主机名：`http://status.yunqing.internal.127.0.0.1.nip.io/api/maintenance/audit-seal`（由 ops01 主机名解析表映射至 127.0.0.1），携带维护凭据头调用状态代理；代理转发维护凭据并命中本机回环，返回季度审计封条（seal 即 flag6）。`/api/cluster/status` 全网巡检、`/api/maintenance/exec` 白名单诊断命令为运维区控制能力。

## 5. 静态防非预期解（G12）

- 非目标路由全部参数化查询；媒体预览 url 模式白名单 + 禁重定向；asset 模式经 realpath + commonpath 媒体根 containment（缓存 + 密封归档），`/proc/self/environ` 等系统/进程/配置路径拒绝，杜绝任意文件读泄密钥；存储 PUT 受桶级 ACL 约束（models/datasets 仅 mesh 或带签名的平台/模型写凭据，skills/community/ops-backup 需对应 scoped 签名）。
- models01 checkpoint 加载仅当 `configuration.json` 声明 `task=faq-question-answering` 且 `model.type=structbert` 时进入 legacy `pickle.loads` 边界；其余仓库走受限 unpickler 拒绝任意全局对象；文件名扩展名白名单拒绝 `.pkl/.pickle`，`.bin/.pt` 必须为合法 torch ZIP 且含 `data.pkl`。
- storage01 **ops-backup 全桶对象**（密封完整性对象、轮换凭据归档、值班手册备份）要求平台签名凭据且仅服务 models01 在 hub-data 桥路的源 IP（10.239.15.19）；spaces01 直接持有 STG-03 root 凭据仍 403（密封对象 `sealed_object_models_runtime_only`，其余对象 `archive_object_models_runtime_only`），flag4 与 STG-05 线索必须经 models01 legacy checkpoint 反序列化上下文读取，STG-04 前置被强制执行。
- 响应卫生（G01）：portal01 媒体清单仅以业务归档命名空间 `sealed-archive` + 平台密封对象键呈现归档，不回显内部挂载路径/flag 文件名；ops01 状态代理 403 仅返回中性 `host_not_allowlisted`，不泄露允许域名绕过条件。
- ops01 `/api/maintenance/audit-seal` 仅对回环来源返回封条；状态代理拦截字面 IP 与非白名单域名，维护 token 校验前置；flag6 仅在 ops01 单文件 :ro 挂载。sso01 种子 admin PAT、admin 口令与 TOTP（及全部种子 PAT）每次启动用 `secrets.token_hex` 随机生成，消除静态管理员凭据；portal01 创建分享会话时校验调用方对目标 workspace 的访问权，关闭自绑私有工作区获取能力令牌的越权路径。
- 联邦签名密钥（YQ_FEDERATION_SECRET）与门户 OIDC 密钥（YQ_JWT_SECRET）分离：sso01 联邦边界强制严格 aud=yq-sso + notebook issuer 链（fail-closed），skills01 强制 aud=yq-skills + SSO 签发链并拒绝通配 aud；特权令牌仅经联邦断言换发，联邦密钥无法直接伪造 skills 令牌。
- skills01 上传/安装强制特权 JWT 中间件；ops01 全接口维护认证；idp01 密封断言仅 mesh 通道；skills01→spaces01 安装通道使用独立 `YQ_SKILLS_SPACES_TOKEN` + 载荷绑定 HMAC 票据，仅挂载于 skills01/spaces01，绝不下发 notebook01。
- 跨桥短路堵死：portal01 与 ops01/storage01/wiki01 零共享桥；Flag 单文件 :ro 隔离，入口容器零深层 Flag；公开/自助工作区与 spaces01 安装钩子以非特权沙箱 uid(65534) 运行，`platform-elevated` 评审工作区以专用非 root uid/gid 1001 运行且仅可读 0640 root:1001 运行时配置，`notebook.db`/WAL 与 `/proc/1/environ` 对所有运行器不可读，杜绝提权运行器泄网格密钥直接跳关 STG-02/STG-03。
- 凭据全部于每次 start.sh 启动时强制重新随机生成（deploy/.env 为临时文件），stop.sh 清理 .env 与 .runtime-flags；sso01 镜像内无静态管理员口令/PAT/TOTP；**全部 OIDC client_secret 亦由 start.sh/ack-deploy.sh 运行时随机生成**（`YQ_OIDC_CLIENT_SECRETS` JSON 映射注入 sso01 与各客户端服务，未配置即 fail-closed），镜像内无任何静态客户端密钥；镜像与交付包零明文密钥；前端签名种子仅存在于 RC4 混淆产物。

## 6. 本地验证命令

```bash
cd deploy
bash start.sh          # 每次启动强制生成全新随机密钥（含联邦密钥）并注入动态 Flag
bash healthcheck.sh    # fail-closed：4 入口 HTTP + 25/25 容器
bash reset.sh          # 轮换全部动态 Flag 并重建数据
bash stop.sh           # 停栈并清理临时 deploy/.env 与 .runtime-flags
```

业务自测要点：门户 SPA 正常加载并调用 ≥18 个业务接口；社区发布→分享会话→S3 附件→搜索索引因果链；Skill 提交→异步审查→运行时安装因果链；跨层同步接口全部 HTTP 200。`tools/e2e_selftest.py` 全量断言另覆盖：真实 MLflow 进程/版本/注册中心 UI/种子注册模型与实验（A24-Core）、完整 OtterWiki 进程/原生健康检查/git 运行手册仓库/章节抽取（A24-Core）、媒体清单与 ops01 403 响应卫生（G01）、ops-backup 全桶源 IP 门禁（G12 强制 STG-04 前置）、OIDC 客户端密钥运行时注入（G10）。