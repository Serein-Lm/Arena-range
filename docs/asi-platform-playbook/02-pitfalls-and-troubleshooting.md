# 02 · ASI 平台实战踩坑与排障手册

本文汇总我们在 9 套旗舰企业仿真世界（142 台 Host VM）多轮构建、重构与两轮联合审计过程中**真实遇到的 12 类高危工程陷阱**，覆盖报错特征、触发根因、已验证解法与上线前核查清单。

---

## 坑 1：Pattern Steps 在 Linux 上由 `/bin/sh` (`dash`) 执行，`set -euo pipefail` 直接报退出码 2

- **典型报错**：
  `exit 2: /bin/sh: 1: set: Illegal option -o pipefail`
- **触发场景**：在 `steps:`（`lang: sh` 或省略 `lang`）中按 Bash 习惯首行写 `set -euo pipefail`、使用 `[[ ... ]]` 或 Bash 数组。
- **根因**：ASI 文档明确说明，Linux 节点的 `lang: sh` 步骤交给 `/bin/sh` 执行（Ubuntu/Debian 默认为 POSIX `dash`，不支持 `pipefail`、`[[ ]]` 与数组）。
- **已验证解法**：
  - 简单脚本统一使用 POSIX 兼容写法 `set -eu`；
  - 需要 Bash 语法时，在 `sh` 步骤内显式包裹 `bash -euo pipefail <<'EOF' ... EOF`。

---

## 坑 2：单步 Pattern Step 脚本超过 128 KB 触发 422 拒绝

- **典型报错**：
  `422 Unprocessable Entity`（单步脚本体积超限 `128 KB`）
- **触发场景**：在步骤型世界（如 `chengheng`、`shanque`、`qichuan`）中将混淆后的前端 SPA 压缩包（`tar.gz | base64`）或大资产直接内联到单条 `steps:` 中。
- **根因**：平台对单步脚本存在体积硬上限，超大脚本会被 `desc push` 直接拦截。
- **已验证解法**：采用 **分片暂存 + 合并解包模式**：
  1. 将 base64 负载按每片 `<= 80 KB` 切分；
  2. 依次追加 `stage-part-1`、`stage-part-2`... 写入 `/tmp/<pkg>.b64.partN`；
  3. 追加最终 `refresh-<svc>` 步骤执行合并解码、解包至目标目录、校验核心文件存在后删除 `/tmp/<pkg>.b64.part*` 并重载服务。

---

## 坑 3：步骤型世界不可逆约束——禁止混用组件重装或篡改历史步骤

- **典型报错**：
  `desc push` 返回 `hints` 指出历史步骤对不上，或 `plan` 将变更拦在 `blocked` / 返回 `409 Conflict`
- **触发场景**：对历史上已运行过 `N` 步 `steps` 的世界（如 `chengheng`、`shanque`、`qichuan`），试图删改前 `N` 步旧步骤，或试图在原节点上混用 `--reinstall`。
- **根因**：ASI 要求当前版本已经执行过的步骤原样保留在描述最前面（append-only），以保证版本可重放性。
- **已验证解法**：
  - 纯组件化演进的世界应从空世界或无步骤底座构建；
  - 对既有步骤型世界做修复时，**严格冻结前 `N` 步原文**，所有变更仅以末尾新增第 `N+1..N+k` 步幂等脚本交付。

---

## 坑 4：更新组件卡后节点标记 `behind`，必须走 `--reinstall` + `--confirm` 两段确认

- **典型报错**：
  `plan` 显示节点落后于描述（`behind` / `requires_confirm`），普通 `apply` 被拦截（`409`）
- **触发场景**：更新了已有组件型世界的 `kb/components/u-*.yaml` 后直接执行 `plan <wid>` + `apply <wid> <op>`。
- **根因**：重装节点会销毁该机现有磁盘数据，ASI 强制执行两段式显式授权，防止误删状态。
- **已验证解法**：
  1. 执行 `asiw --json plan <wid> --reinstall node1,node2`；
  2. 检查返回的 `changes`、`loses` 与 `requires_confirm` 清单；
  3. 执行 `asiw --json apply <wid> <op_id> --confirm node1,node2`。

---

## 坑 5：组件卡模板上下文不存在 `.Hosts`，错用会导致渲染失败

- **触发场景**：把 Pattern Step 里合法的 `${{.Hosts.db01.IP}}` 直接写进 `kb/components/*.yaml` 的 `files` 或 `runcmd`。
- **根因**：`.Hosts.<member>.IP` 仅在 Pattern Steps 渲染上下文提供；组件卡阶段只提供当前节点（`.IP`）、显式绑定槽位（`.Bind.<slot>.IP`）以及成员集合（`.World.Members`）。
- **已验证解法**：
  - 点对点依赖：在 `kb/patterns/*.yaml` 中声明 `bind`，组件卡用 `${{.Bind.<slot>.IP}}`；
  - 全局汇聚节点（BIND9 DNS / Prometheus）：用 `${{range .World.Members}}...${{end}}` 遍历全网成员名称与 IP。

---

## 坑 6：`desc precheck` 与 `world issues` 真实度门禁陷阱（真实地名、自曝命名与迁移残留）

- **真实踩坑案例**：
  - **真实品牌与地理词泄露**：早期版本的 `xinglan` 中混入了真实商业名与 36 个真实中国地理区域词（岭南、巴蜀、齐鲁、华东、钱塘等），在审计中被强制全量清退；
  - **造景自曝命名**：代码中出现 `_ServerStub`、`SEEDED_FLEET`、`heartbeat_seeded`、`creator_dist.tgz`、`COMMUNITY_HOME`、`replica`、`poll_seconds=1`、`range(30)`、注释写 `"real"` 或残留旧 `compose.yaml` 环境变量（`mall-dataload`、`MEMBER_TOTAL`、`ORDER_TOTAL`），均会触发真实度告警；
  - **异步队列与预检截断**：`world issues` 在新版本登记后异步排队执行（检查时需注意区分 `queued`/`running` 与最终 `pass`/`fail`），长预检输出可能被摘要截断，需同步结合本地静态扫描自检。
- **已验证解法**：
  - 建立并强制执行虚构实体字典（如星澜、栖川、临澜、松陵、沅川、宁沣、碧湾）；
  - `desc push` 前在本地先跑真实地名与自曝命名关键词扫描；
  - `apply` 后轮询等待 `world issues` 跑完并逐项清零。

---

## 坑 7：前端 SPA 资产路径错配与严格 CSP 冲突

- **典型现象**：
  - 浏览器访问白屏，控制台报 `Expected a JavaScript module script but the server responded with a MIME type of "text/html"`；
  - 或控制台报 `Refused to apply inline style because it violates ... "style-src 'self'"`。
- **根因**：
  1. Vite / esbuild 产物被平铺到 webroot 根目录而缺失 `assets/` 目录，且 Nginx 对 `/assets/` 误配了 `try_files $uri /index.html`，把 404 JS 静默回落成了 HTML；
  2. Lit 3 / Vue 3 / Svelte 运行时样式注入触发了严格 `style-src 'self'` 拦截。
- **已验证解法**：
  - 保留标准 `/var/www/<app>/index.html` + `/var/www/<app>/assets/*` 目录结构，对 `location ^~ /assets/` 严格使用 `try_files $uri =404;`（绝不回落 `index.html`）；
  - 保持 `script-src 'self'` 严防 XSS，按框架需要配置 `style-src 'self' 'unsafe-inline'`，并以 Playwright 真浏览器核验 0 Console / Page Error。

---

## 坑 8：开源组件无人值守初始化失败与 WSGI Wrapper 静态路由遮蔽

- **案例 A（Apache Answer，`yunqing/comm01`）**：提前手工创建 `/var/lib/answer/conf/config.yaml` 后再执行 `answer init`，导致 SQLite 库静默为空、访问持续 `302 -> /50x`；同时语言变量必须写下划线 `LANGUAGE=zh_CN`（不可写 `zh-CN`）。
  - **解法**：移除预建 `config.yaml`，以 `AUTO_INSTALL=true` + `LANGUAGE=zh_CN` 执行初始化，轮询确认 `config.yaml` 生成且 `answer.db > 8 KB`，随后改写绑定 `127.0.0.1:8090` 并切换 systemd 服务为 `answer run`。
- **案例 B（WSGI Wrapper 路由遮蔽，`xinglan` 的 `mailgw01`/`logigw01`/`b2bgw01`）**：外层 `wsgi_app.py` 的静态 `_EXTRA_JSON` 拦截表写在真实业务路由之前，遮蔽了真实的 Maildir / LDAP / WMS 动态处理逻辑。
  - **解法**：彻底移除静态 JSON 拦截表，所有 API 路径直连真实后端存储、邮件目录或下游微服务。

---

## 坑 9：`session exec` 串行队列 `409` 雪崩与 `--ro nft` 8,000 字节头部截断

- **现象 A（串行 `409` 雪崩）**：客户端本地调用超时短于远端命令耗时时，远端命令仍在执行，后续所有 `session exec` 连续撞 `409`（session busy）。
  - **解法**：远端命令加 `timeout 30s ...` 兜底，且客户端超时必须大于远端 `--timeout`；绝不对同一 `session` 并发发送多条 `exec`。
- **现象 B（`--ro nft` 8,000 字节头部截断）**：在规则较庞大的防火墙上执行 `session exec <wid> <sid> <fw> --ro nft` 时，平台 stdout 仅保留**末尾 8,000 字节（头部被截断）**——在我们的 Round-2 归档回执中，7/56 份防火墙 `nft` 回执精确等于 8,000 字节且大括号差为 `-2`（丢失了开头的 `table ... { chain ... {` 头部声明）。
  - **解法**：对大型防火墙改用按表过滤查询：`asiw --json session exec <wid> <sid> <fw> --ro nft --arg <table_name>`，将单次输出控制在 8,000 字节以内。

---

## 坑 10：大规模多 VM 世界启动超时与瞬态 `prepare_failed`

- **典型现象**：24–25 台 VM 的大型世界（如含 OpenStack AIO 的 `qichuan`、26 VM 的 `xinglan`）调用 `session open` 时，默认 300s 轮询易超时，或偶发宿主机调度瞬态 `prepare_failed`。
- **已验证解法**：
  - 对 `>= 20 VM` 世界将就绪等待预算设为 `540s`；
  - 对瞬态 `prepare_failed` 做单次退避重试，并在所有脚本的 `try ... finally` 中强制调用 `session release`，保证平台零悬空现场。

---

## 坑 11：公网 `.example` 域名与内网 `.corp` 虚拟主机错配及跨站资源路由

- **典型现象**：
  - ASI 公网发布的 `.example` 域名命中了仅配置 `.corp` 的 Nginx VHost，返回默认页或 404；
  - 在 `shanque` 上，`shop.shanque.corp` 页面加载 `www.shanque.corp/media/...` 跨站媒体资源，单端口转发测试会触发资源失败。
- **已验证解法**：
  - 入口 Nginx 明确配置 `default_server` 或同时声明 `.corp` 与 `.example` 域名；
  - 黑盒 Playwright 测试框架配置多站点 `host_map`，真实模拟外部多域名访问。

---

## 坑 12：自动化黑盒验收中的 4 类「假阳性（通胀）」陷阱

与 `codx` 联合审查时我们排查出 4 类典型假阳性，在所有自动化验收脚本中必须永久禁用：

| 假阳性类型 | 错误实现 | 误导风险 | 零通胀正确标准 |
| --- | --- | --- | --- |
| 隔离脚本报错当阻断 | 远端命令返回非 0 即判 `BLOCKED` | 语法错、断连、缺命令全部被统计为“隔离通过” | 要求远端探针自身 `exit_code == 0` 且 `execution_error == false`，由探针捕获连接超时/拒绝并输出明确状态 |
| 健康检查充当业务 API | 把 `/health`、`/metrics` 计入有效业务 API | 空壳服务也能高分过关 | 严格按 `route_kind == server_business_api` 过滤，剔除探活与监控路由 |
| 字段同名假关联 | 只校验接口 A、B 都存在 `order_id` 键名 | 两边各自写死无关数据也能通过 | 强制校验**实值交集**（`set(ids_A) & set(ids_B) != empty`）或完整写后读闭环 |
| 截断 JSON 正则绕过 | 用子串/正则匹配响应是否成功 | 截断响应 `{"code":"XL-STATUS-200` 也会误判通过 | 强制使用真实 `json.loads()` 解析并核验结构化状态字段 |

---

## 上线前快速防踩坑检查清单

- [ ] 所有 `steps:` 兼容 `/bin/sh`（无 `pipefail`/`[[ ]]`），单步严格 `< 128 KB`
- [ ] 组件卡内无 `.Hosts` 引用，无硬编码私有 IP 或明文凭据
- [ ] `kb/networks/*.yaml` 显式声明 `derive_flows: false` 与 `attack_boundary: true`
- [ ] 全量描述目录 0 真实地名、0 真实品牌、0 自曝命名，且已跑完 `desc check` / `desc precheck` / `world issues`
- [ ] Nginx `location ^~ /assets/` 使用 `try_files $uri =404;` 且同时兼容 `.example` 与 `.corp`
- [ ] Playwright 0 Console/Page Error + 隔离探针 `exit_code=0` 零穿透 + 权威 DNS `RD=0` 验证 `AA=1`
- [ ] 所有临时测试现场均已 `session release`
