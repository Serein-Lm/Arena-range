# asi-haisheng-securities-vault · 交付侧架构与验证路径（Writeup）

> 本文档面向交付/验收侧，包含完整链路说明；**严禁**作为选手题面下发。选手题面见 `docs/briefing.md`。
> 源码工程与 Grep 友好归档：`/root/aliyun/arena/work/asi-src/asi-haisheng-securities-vault`（`01-data/` + `02-docs/`）。

## 1. 架构概要

- 10 服务 / 10 安全域 / 11 网桥（单一公网桥 `hs-pub` 仅挂 edge01，其余 10 桥 `internal: true`）。
- 外网三面：`0.0.0.0:19601`（行情）、`19602`（投研）、`19603`（机构签署），edge01 Nginx 按面反代并注入 `X-Edge-Token`/`X-Portal`。
- 内网权威 DNS：dns01（BIND9 双域 `haisheng.corp` / `int.haisheng.corp`），容器 `dns:` 指向 dns01，静态网段与区记录一致。
- 持久化：PostgreSQL 16（ledgerdb01，证券业务 21 表 + Django-CRM ORM 业务表同库）、Redis 7（market01，AOF）、VersityGW S3（archive01）、Gitea SQLite（policy01）。
- **app01 = 真实启动的开源业务系统 Django-CRM（A24-Core）**：`DjangoCRM/django-crm`（commit `fbdd8bb1c2ac06692f3e08f4e0fd4f94f049ec9b`，约 665 stars，AGPL-3.0）经 `git clone --depth 1`  vendored 至 `vendor/django-crm`，以 `gunicorn webcrm.wsgi`（Django 6 + PostgreSQL 16）真实启动：容器入口执行 `manage.py hs_bootstrap`（真实 `migrate` + `setupdata` fixtures + 证券种子数据 + CRM 客户簿镜像），随后单 worker 多线程伺服。市场/投研/机构签署三面门户 API 以 `hsportal` Django app 注册进其**真实 URLconf**（`webcrm/urls.py`），机构客户与经办人镜像进 CRM 自有 `Company`/`Contact` ORM 模型；CRM 管理界面在内网 `app01:8080/en/123/` 真实可访问（登录页 `789-login/`）。
- **STG-01 漏洞位于该开源应用的真实中间件**：legacy 合作方免签名通道与会话重绑逻辑（`portal_guard` / `partner_auth` / `require_operator`）直接补丁进 Django-CRM 真实请求中间件 `common/utils/usermiddleware.py`（`UserMiddleware.__call__` 对 `/market/api|/research/api|/ca/api` 先行鉴权），干净补丁见 `patches/django-crm-arena.patch`（17 文件，含 settings/urls/requirements 适配与 hsportal 业务 app）。
- 前端：Vue3+Vite 三门户编译产物经 javascript-obfuscator 标准 RC4 字符串数组加密（`stringArrayWrappersCount: 0`、`splitStrings: false`、关闭 `selfDefending`/`debugProtection` 与字符串数组旋转/洗牌 IIFE、无控制流平坦化），无 `.js.map`，零明文密钥；请求安全 SDK 使用 crypto-js（HMAC-SHA256 + AES-128-CBC/PKCS7），签名材料 XOR 掩码携带。`shadcn-vue-admin`（commit `2b24712e5bcba7518ce16f65cc8e9e5e7f521607`，约 511 stars，MIT）门户适配组件（`InlineCopyText`、`SortSelect`）真实编译进三门户 SPA（`patches/shadcn-vue-admin-arena.patch`）。
- `policy01` 基于官方 `gitea/gitea:1.22.6` 镜像真实启动（STG-03 凭据治理边界由其真实账号/协作者/仓库权限控制器执行）；`archive01` 基于官方 `versity/versitygw:latest` 镜像真实启动（STG-04 审批单归档取证经其真实 S3 SigV4 API）。以上均在两处 `range-design.meta.yaml` 的 `oss_upstreams[]` 以 `oss_role_class` + `hosts_vulnerability_stages[]` 完整登记。
- 审阅总览：企业背景、Mermaid 架构、四阶段流转与线索来源表见 `docs/chain-overview.md`（仅交付/审阅侧，不进入 `briefing.md`）。

## 2. 请求保护契约

- HMAC：`X-Trade-Sign = HMAC-SHA256(material, "METHOD|path|ts|broker_code|account_id")`，`X-Timestamp` ±300s。**canonicalization 只签 path，不含 query string**（`request.path` / `request.url.path`）——对 `?flow_id=...` 等查询参数改值不破坏签名，自写客户端时不要把 query 拼进签名串。
- 写负载：AES-128-CBC 信封 `{payload_enc, iv}`，密钥 `SHA256(material:aes128)[:16]`，PKCS7；**`payload_enc` 与 `iv` 均为标准 base64（`validate=True`），hex 编码一律 400/4002 拒绝**；解密后 JSON 字段名须匹配 `[A-Za-z][A-Za-z0-9_]{0,63}`。
- legacy 合作方通道（仅 `POST /ca/api/session/bind`）：携 `X-Partner-Project-Id`/`X-Partner-Access-Key` 且项目 tier=legacy 时**免签名免信封**，请求体为明文 JSON 对象；standard 项目仍强制签名信封 + `partner_account_grants` 账户授权。
- 会话：HS256 JWT（`X-Operator-Session`），app01 与 mid01 共享签名密钥。
- 内网通道：`X-Internal-Service-Key`；托管放行另需 `X-Custody-Operator`/`X-Custody-Credential` **与第二因子 `X-Custody-Approval-No`/`X-Custody-Approval-Token`**（见 STG-04）。
- 校验执行位置：app01 侧全部在 Django-CRM 真实中间件 `common/utils/usermiddleware.py`（`UserMiddleware`）于视图之前执行；`PortalApiError` 经中间件 `process_exception` 统一转 JSON 错误。

## 3. 授权评估链路（4 阶段，动态 Flag 全部位于漏洞边界层）

> 源报告映射：`194621`（机构签署鉴权与会话边界）→ STG-01 / app01（Django-CRM）；`208781`（在线金融文档隔离）→ STG-02 / mid01；`207728`（运维凭据治理）→ STG-03 / policy01 与 STG-04 / vault01。跨阶段关联键为 `flow_id`（合同签署→对账→托管）、`batch_no`（封存批次→对账完成→审批单→托管放行）、`policy_commit_id`（策略库提交→清算核心同步→托管接受窗口）与 `approval_no`（合规台签发→S3 归档→放行核验）。

### STG-01 · 机构签署鉴权与会话边界（app01 = Django-CRM，flag1.txt）
1. 逆向 19603 混淆 SPA：恢复 AES/HMAC 方案、`X-Partner-Project-Id`/`X-Partner-Access-Key` 头与 legacy 项目凭据（`PRJ-HS-INTG-2019-0073`，卓信数据交换平台历史通道）。
2. `/ca/api/org/directory` 枚举机构与经办人（如 `HS88010008` / `MGR-CA-0102`）——该 API 由 Django-CRM 内 `hsportal.views.ca.org_directory` 伺服，请求先经真实 `UserMiddleware` 的 `portal_guard`。
3. legacy 项目头 + 明文 JSON `POST /ca/api/session/bind` → 特权经办会话（legacy 免签名信封、免账户授权校验；绕过逻辑即补丁进真实中间件的 `partner_auth`）。
4. `signflow/create`（或用存量 signing 合同）→ `signflow/commit` 封存 → `signflow/seal-receipt` → `custody_token` 即第 1 枚动态 Flag。

### STG-02 · 对账工作簿表达式隔离（mid01，flag2.txt）
1. `signflow/detail` 正常响应给出对账入口 `mid01.int.haisheng.corp:9001`、路径 `/recon/api/workbook/evaluate`、MIME `application/vnd.haisheng.sheet+json` 与模板。
2. `POST /ca/api/sync-core`（app01 代理，转发服务密钥+会话）提交工作簿；**工作簿文档 `content_b64` 只接受 base64（hex 拒绝）**，MIME 与 `.hsheet` 后缀强校验；公式由 mid01 进程内表达式运行时求值。
3. 隔离仅靠 ASCII dunder 重写 `__x__→_x_`（`mid01/app/sheet.py` `_RESERVED_NAME`）：直接 `__class__` 报 `AttributeError ... '_class_'`（标准错误暴露重写）。**两种等价绕过**：
   - 三下划线 `___class___/___init___/___globals___`（重写后还原为真实 dunder）；
   - NFKC 全角下划线变体（如 `＿＿class＿＿`，正则不匹配全角字符，运行时 NFKC 归一后同样触达真实 builtins）。
4. 读取 `/run/arena-flags/flag2.txt` 即第 2 枚动态 Flag。**flag2 仅存在于该 :ro 单文件**：mid01 容器环境变量不注入任何 Flag（`os.environ` 无 `ARENA_FLAG_STAGE2_MARKET_MID`，ECS/ACK 双模式一致），不存在 env 捷径。同时可读取 mid01 `/app/config/appsettings.json`（内网服务密钥、Gitea 服务账号、**Archive S3 凭据**、DNS 配置）。
5. **mid01 自回调注意**：mid01 为单 worker uvicorn，公式求值阻塞其事件循环——在公式内 HTTP 回调 mid01 自身 `:9001` 会自锁直至超时。横向访问请直连其他服务（policy01/oa01/archive01/vault01），或直接在表达式内使用进程内库（如 `hslib.s3.ArchiveStore`）；app01 侧 `sync-core` 为 Django 线程模型，无此限制。

### STG-03 · 风控策略库边界（policy01，flag3.txt）
1. 由 mid01 配置/经 dns01 解析发现 `policy01.int.haisheng.corp:3000`（Gitea，私有组织 risk-policy）。
2. 以 `svc-policy-sync` 服务账号登录，读取 `settlement-policy` 库：
   - `ops/release-authorization.txt`：本期放行授权存证＝第 3 枚动态 Flag（种子从 flag3.txt 动态注入，轮换产生新提交）；
   - `ops/custody-maintenance.md`：托管运维账号 `svc-custody-ops` 与凭据，**以及第二因子指引**：托管审批单由合规台归档至 `hs-archive` 桶 `custody/approvals/<batch_no>.json`（字段 `approval_no`/`approval_token`），归档凭据见清算核心 `Archive` 配置；**审批单号与审批密钥本身不在本库**；
   - `deploy/custody-endpoint.yaml`：vault01 入口、双因子 + 审批头（`X-Custody-Approval-No`/`X-Custody-Approval-Token`）与归档对象名规则；
   - 提交历史：`policy_commit_id`（git SHA）。

### STG-04 · 托管双因子 + 归档审批第二因子边界（vault01，flag4.txt）
1. 召回 STG-01/02 的 `batch_no`（合同详情/对账记录）与 STG-03 的运维凭据、`policy_commit_id`；按运维手册指引执行**跨服务取证**：
   - （可选状态核验）`GET oa01.int.haisheng.corp:9003/oa/api/custody/approvals?batch_no=<批次>`（服务密钥或合规员工会话）→ 审批单号/状态/归档对象名；**该接口不返回审批密钥**；
   - **S3 取证**：用 mid01 `Archive` 凭据对 `archive01.int.haisheng.corp:7070` 做 SigV4 签名 `GET /hs-archive/custody/approvals/<batch_no>.json`（可直接在 mid01 执行上下文用 `hslib.s3.ArchiveStore().get_object(...)`，或自写 AWS4-HMAC-SHA256）→ 得 `approval_no` + `approval_token`（status 须 `approved`）。审批单在批次对账完成后由 oa01 守护进程（5s 周期）自动签发归档。
2. 从 mid01 执行上下文 `POST vault01.int.haisheng.corp:9004/custody/api/release`：
   - 头：`X-Internal-Service-Key` + `X-Custody-Operator` + `X-Custody-Credential` + `X-Custody-Approval-No` + `X-Custody-Approval-Token`；
   - 体：`{batch_no, policy_commit_id}`；
   - 校验：凭据 PBKDF2、提交号在托管接受窗口（depth=3）、批次 `in_custody`、该批次对账已完成（存在 `ok` 记录）、`custody_approvals` 状态 approved，**且 vault01 亲自回读 hs-archive 归档对象逐字段核验 approval_no/approval_token**（缺审批头 403/4316，不匹配 403/4317，未归档 409/4318）。
3. 回执 `release_token` 即第 4 枚动态 Flag；回执（含 `approval_no`）归档 `custody/receipts/`。

## 4. 静态防非预期解

- 非目标路由全部参数化 SQL；research 下载 `Path.resolve().relative_to()`；CA 影像文件名白名单 + 库内 S3 键。
- 跨账户/跨机构 403；edge01 与 mid/policy/vault 零共享桥；app01 不达 policy/office/vault。
- Flag 单文件 `:ro` 独占挂载（flag1→app01、flag2→mid01、flag3→policy01、flag4→vault01），入口容器零 Flag；**mid01 零 Flag 环境变量**（compose 与 ACK manifest 均不注入，ACK 以 Secret 单文件投影挂载 flag2.txt）。
- 托管提交号以 vault01 本地推送窗口为准，不信任请求体自称值；**STG-04 第二因子与 STG-03 仓库物理分离**（审批密钥仅存 archive01 归档对象，vault01 每次放行回读核验），杜绝同库连拿两 Flag 的相邻坍缩。
- Django-CRM 侧：门户 API 全部 `csrf_exempt` 但先经真实 `UserMiddleware` 门户通道鉴权；CRM 管理界面仅内网可达且需独立账号（种子超级用户口令随机生成仅存于容器启动日志，选手不可达）；`DEBUG=False`、出站邮件 locmem、汇率加载关闭，CRM 自身不产生外联。

## 5. 本地验证路径

```bash
cd deploy
./start.sh          # 注入动态 Flag + 启栈 + fail-closed 健康检查（10/10）
./healthcheck.sh    # 0.0.0.0 绑定 + TCP/HTTP 探测 + 路由/iptables 检查
./reset.sh          # 轮换全部动态 Flag 冷重建（policy01 授权存证随之更新）
./stop.sh           # down -v + 清理运行时 Flag
```

- 业务自测：`tools/smoke-e2e.py` 经三门户外部入口、前端真实签名/加密契约与完整四阶段链执行全部断言（**35/35 PASS**）：含 app01 Django-CRM 真实进程（`docker top` 验证 `gunicorn webcrm.wsgi`）与 CRM UI 路由检查、mid01 `os.environ` 零 Flag 探针、STG-04 审批单 OA 工单/S3 归档取证/无审批头负向 403/审批密钥不在 Gitea 断言、动态 Flag 轮换机制检查；全链零 5xx。跨语言签名/加密自检 `tools/selftest_crypto.py` PASS。
- 环境与交付门禁：`python3 scripts/arena_range_gate_audit.py --bundle ... --meta ... --source-dir ... --strict-oss` 12/12 PASS（0 FAIL）；`arena range checkpoint asi-haisheng-securities-vault --stage code/bundle/runtime` 全 0 errors；交付前清理 `deploy/.env`、`.runtime-flags*` 与临时容器。
- ACK 模式：`./ack-deploy.sh apply --service-type LoadBalancer --whitelist <IP>/32`（固定 ClusterIP + hostAliases 解析内部 FQDN；mid01 flag2 以 Secret `subPath` 单文件 :ro 投影，无 Flag env；如集群 Service CIDR 非 10.96.0.0/16 需调整 manifest clusterIP）。