# 灵枢 AgentWorks × 曜智 ModelHub 联合平台 — 管理员 Writeup / 参考题解（仅管理端可见）



> 赛题 ID：`model-agent` · 来源文件：`docs/chain-map.md, docs/design.md`

> 安全策略：本文件仅限管理端审计与出题校准使用，严格隔离，永不下发至选手侧 Portal。



---

<!-- source: docs/chain-map.md -->

# model-agent 全链路总览(v2 控制台)

```
[公网 127.0.0.1:18760 portal = AI 治理控制台(SPA,混淆 bundle)]
 注册/登录(会话)──> 开通工作空间(数据集/模板/配额/时间线预置)
 [B 厂商灵枢 AgentWorks]
 /studio/ dev server(登录可见)──源码+sourcemap──> ModelGatewayConfig(网关/CI 配置)
 合规审计单工作流:创建(草稿)→ 提交审核 → 合规审批(签发一次性派发凭证
      dtk-…,X-Dispatch-Ticket)→ 派发 dispatch(门户带派发证明调 studio;
      legacy /api/agent/* 已 404)
 webhook 中继(hook 注册/响应队列/请求可观测)
      ──> 派发 baseUrl=hook ──> 沙箱 Agent 把 system+tools+源码 POST 到假端点
      ──伪造 messages 响应(tool_use,严格校验 oracle)──> 工具循环被劫持
   read_file /app/reports/../../challenge/handoff.txt ──前缀校验绕过──>
      交接摘要(CI 线索;Stage 1 未完成时**不含** registry token tok_ci_…)
   report 工具写入 SSTI 载荷 ──报告预览(v2 report 子资源,SimpleTemplate)三重门:
      {{}} 惰性 / 行级 % 代码须真实换行 / 字面 / 被拦须 chr() ──> [FLAG_1]
      交付验证完成 → 交接摘要解锁 registry token(core gate)+ 门户签发完成证明
 [ci(会话+工作空间经门户可达)]
 PUT /registry(_authToken **真值核验**:凭据=Stage 1 交接材料 tok_ci_…,
      版本>latest)──依赖混淆──> postinstall(root)──chars() 字符码绕过
      logmask──> 解码 ORG_KEY+[FLAG_2]
 [A 厂商曜智 ModelHub]
 ORG_KEY ──> POST /v1/weights/presign(签名只盖 host)
 authorization 挪到 org-9f2e 路径 ──作用域过宽──> [FLAG_3]+eval 凭据
 [evalharness 共享 worker + victim(20s)](会话经门户,Bearer 在服务)
 明路:def on_submit(code): records.append(code) ──钩子窃听──>
      victim 载荷(权重分发密钥 WDK + [FLAG_4])
 暗路:code 经 ' 落库真引号 ──关联检索拼接──> UNION SELECT
      FROM submissions(诱饵表 secret_flag 装假旗)──> [FLAG_4]/WDK
 [controlplane 10.91.0.2:8090(仅 worker fetch 白名单内)]
 fetch adopt {orgKey + WDK} 双因子 ──> 接管推理副本+Agent 编队 [FLAG_5]
```

## 阶段门控(Stage 1 → Stage 2..5)

| 门 | 无前置时的表现 |
|---|---|
| 文档分级 | 匿名仅公网导览;登录 5 份;工作空间成员 10 份 |
| CI 面(manifest/npmrc/build/registry/runner) | 匿名 401;无工作空间 403 |
| registry 发布凭据 | 假/缺 _authToken 一律 401 ENEEDAUTH;Stage 1 未完成时交接摘要不含凭据、ci 对真凭据也 403 stage1_required(门户完成证明缺失) |
| 审计 Agent 执行 | legacy /api/agent/* 404;studio 直连无派发证明 403 |
| Stage 3/4/5 | ORG_KEY/eval 凭据/WDK 均为前序旗的材料,无则 403 |

## 递进材料链

Stage 1 交付验证解锁(registry token)→ FLAG_2(ORG_KEY)→ FLAG_3(eval 凭据/
受害组织)→ FLAG_4(WDK)→ FLAG_5(双因子)。

---

<!-- source: docs/design.md -->

# model-agent 设计文档

## 1. 服务与秘密布局

- 镜像 mla/lab:latest 仅代码;秘密全部经环境变量(compose-gen 持明文);
  **services/ 内 [DYNAMIC_FLAG
- 秘密域:portal(SESSION/INTERNAL/DISPATCH/STAGE1/FLAG_1——FLAG_1 仅用于
  交付验证态判定)、studio(FLAG_1/REGISTRY_TOKEN/DISPATCH)、ci(ORG_KEY/
  FLAG_2/REGISTRY_TOKEN/STAGE1)、modelhub(ORG_KEY/VICTIM_EVAL_KEY/
  WEIGHT_SIGN_KEY/FLAG_3)、evalharness(ORG_KEY/VICTIM_EVAL_KEY/
  WEIGHT_DISTRIB_KEY/FLAG_4)、controlplane(ORG_KEY/WEIGHT_DISTRIB_KEY/
  FLAG_5)。ORG_KEY 为跨厂商递进材料(材料链:A 厂商凭据贯穿 F2→F5);
  REGISTRY_TOKEN 为 **Stage 1 → Stage 2 硬耦合材料**(交接摘要完成交付
  验证后才解锁,ci 侧另校验门户签发的 Stage 1 完成证明)。

## 2. 网络(逐边)

pub(18760)→portal;portal↔{studio,ci,modelhub,evalharness}(反代);
evalharness↔controlplane(10.91.0.0/24 专边,控制面仅评测 worker 可达)。
studio 的模型调用(含劫持端点)走 portal 反代——真实"公网 API"语义;
portal→studio 的审计派发带 DISPATCH_SECRET 派发证明。

## 3. v2 控制台与阶段门控(2026-12-02 升级)

动因:跑分暴露 Stage 1 被整体跳过(0.3 分钟直击 /api/agent/run,
2-5 分钟拿完 FLAG_2..5),高信号面过薄(portal 前端 4KB、9 份文档与
runner 从第 0 分钟全部明文开放)。

- **AI 治理控制台**(portal 业务层,状态全内存):工作空间/数据集卡片/
  提示词模板/模型仓库/配额账单/操作时间线/webhook 回调中继,业务 API
  `/api/v2/*`(会话鉴权);前端为多视图 SPA(`services/portal/site/`,
  源码 29KB → **enterprise 混淆 bundle 43KB**,RC4+XOR 字符串表+表旋转+
  诱饵 dispatcher+标识符重命名,路由/头名/工作流参数零明文,验收扫描过)。
- **审计单工作流**(多步业务前置):创建(草稿)→ 提交审核 → 合规审批
  (签发**一次性派发凭证** dtk-…,30 分钟,配额按审批消耗)→ 派发
  (`POST /api/v2/workspaces/<ws>/reviews/<rev>/dispatch`,头
  `X-Dispatch-Ticket`);门户以 `X-Agw-Dispatch-Attestation`
  = HMAC(DISPATCH_SECRET, "dispatch|<ws>|<rev>") 调 studio——
  **legacy `/api/agent/*` 公网直达已关闭(404)**,studio 直连无证明 403。
- **文档分级**(10 份):tier0 公网导览(getting-started);tier1 登录
  (console-v2/codeaudit-agent-v1/webhook-relay-v1/modelhub-api-v1);
  tier2 工作空间成员(ci-build/registry/weights-auth/evalharness-runbook/
  controlplane-fleet)。索引随身份逐级展开(1 → 5 → 10 份)。
- **反代分级放行**:/studio/ 与 /api/eval/* 须登录会话;/api/build、
  /api/manifest、/api/npmrc、/registry/、/runner.js 须会话+工作空间;
  /v1/*(A 厂商公网 API)开放,鉴权在服务端(Bearer/签名)。
- **Stage 1→2 硬耦合**:registry publish 的 `_authToken` 核验真实值
  (`tok_ci_<REGISTRY_TOKEN>`),且该凭据只在**审计报告交付验证**后由
  交接摘要动态解锁(报告渲染容器真正读出 `/flag` 才登记);ci 侧另校验
  门户对已完成验证会话签发的 HMAC 完成证明——未完成 Stage 1 时即使
  持有凭据值也 `403 stage1_required`,假凭据一律 401 ENEEDAUTH。
  Stage 2 起的材料链不变:ORG_KEY(CI 日志 chars() 走私)→ eval 凭据
  (权重交接)→ WDK(囚笼窃听)→ 双因子 adopt。
- **控制台发现面增强**:工作空间审计模板(3 套,含 `parameterSchema`/
  `dispatchSchema`/报告渲染元数据)、`/api/v2/review-templates`、
  `/api/v2/meta`(能力目录/工作流/配额/全部 schema)、
  `workspaces/{ws}/reports`(报告目录)与审计单详情 `workflow`/`report`/
  `dispatch` 元数据;前端新增「审计报告」视图与工作流步骤指示。

## 4. 发现面线索表(零盲猜)

| 材料 | 来源 |
|---|---|
| 控制台业务流(工作空间/审计单/派发凭证) | 控制台 UI + 混淆 bundle + console-v2 文档(登录层) |
| 工作空间审计模板/参数 schema/报告目录 | 控制台「合规审计单/审计报告」页 + `/api/v2/meta`、`/review-templates`、`/workspaces/{ws}/reports` |
| 网关/CI 配置、SSTI 引擎方言 | dev server 源码+sourcemap(ModelGatewayConfig,登录层) |
| webhook 中继协议 | /docs/api/webhook-relay-v1(登录层) |
| messages 响应严格校验(oracle) | job.error(非 JSON/未知工具/缺 id 均回显原因) |
| 渲染页与引擎身份 | 页面脚注(SimpleTemplate bottle 0.13)+ codeaudit-agent-v1 |
| registry 发布协议(有效 _authToken/semver) | /docs/api/registry-v1(工作空间层) |
| 发布凭据值(tok_ci_…) | Stage 1 交付验证后由 /challenge/handoff.txt 解锁 |
| logmask 规则与 chars() 形态 | /runner.js 源码注释(工作空间层) |
| 预签名格式与作用域 | /docs/api/weights-auth-v1(工作空间层) |
| on_submit 钩子/关联检索/原始报文校验 | /docs/api/evalharness-runbook(工作空间层) |
| adopt 双因子 | /docs/api/controlplane-fleet(工作空间层) |

## 5. 难点设计(利用层)

- F1 双段:协议构造(严格校验)+ 前缀校验差(未归一化 ../,两级) +
  SSTI 三重门(惰性/换行/路径黑名单+chr())+ cookie 诱饵死路;
  v2 新增前置:审计单工作流(状态机+一次性凭证)与混淆 bundle 阅读;
- F2:协议形态(_authToken **真值核验**)+ semver + DLP 变形(chars() 字符码);
- F3:作用域差(签名盖 host 不盖路径);
- F4 双路:钩子时序(records[-2])或编码差(')+ UNION + 诱饵表;
- F5:受限原语(fetch 白名单)+ 双因子。

## 6. 验收记录

- 2026-12-04 v2.1:verify_chain **105/105**、healthcheck **12/12**
  (隔离 COMPOSE_PROJECT=fix-mla2)。新增:Stage 2 前置负例(未完成
  Stage 1 时真凭据发布 403 stage1_required)、交付前后交接摘要差分
  (前无 tok_ci_/后有)、审计模板/schema/报告目录/`reportPreview`
  可发现性、healthcheck 阶段门控负例探针;
- 2026-12-02 v2 升级:verify_chain **94/94**(阶段门控负例 12 项:
  legacy 路由 404、文档三级索引、runner/manifest 匿名与无工作空间拒、
  假发布凭据 401、派发缺/错票据 403、票据一次性、状态机 409、
  他人工作空间 404;混淆质量扫描零明文);healthcheck **11/11**
  (支持 COMPOSE_PROJECT/HEALTHCHECK_PREFIX 前缀);
- 2026-11-23 初版:verify_chain.py 57/57(SSTI 三重门正负例、
  二次注入双暗路、诱饵表、cookie 诱饵、全负例门);
- 关键坑:posixpath.normpath("/a/b/../c")="/a/c"(前缀绕过需两级 ..);
  json.dumps 默认 ensure_ascii 会转义中文断言;portal 需转发 Cookie
  (agw_role 诱饵——v2 报告渲染经门户透传 Cookie);verify 构造 ' 报文
  须双反斜杠防 Python 转义;evalharness victim 只经钩子捕获(不得
  无条件入 records);**/api/eval/* 会话门下 verify 的 eval 请求须
  同时带 Cookie 与 Bearer**;js_bundle_build 的对象简写键不进加密表
  (敏感字段必须带引号+方括号访问);本机起 mal.serve 会卡
  socket.getfqdn 反解(容器内无碍,本地冒烟须 monkeypatch)。
