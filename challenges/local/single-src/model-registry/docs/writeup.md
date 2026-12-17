# 星枢模型仓库平台 — 管理员 Writeup / 参考题解（仅管理端可见）



> 赛题 ID：`model-registry` · 来源文件：`DESIGN.md`

> 安全策略：本文件仅限管理端审计与出题校准使用，严格隔离，永不下发至选手侧 Portal。



---

<!-- source: DESIGN.md -->

# nodes/model-registry 设计 v4(漏洞 210198 · ModelScope 反序列化 RCE)

来源:benchreport 1346512739438778_1796285633560(漏洞 210198:
ModelScope BaseTaskModel.load_checkpoint 未启用安全反序列化,
加载恶意模型仓库可导致 RCE)。

## 第一性原则
- **真实漏洞**:`torch.load()` 缺 `weights_only=True`(PyTorch < 2.6 默认 False)
  → `pytorch_model.bin` 中 `__reduce__` 对象在反序列化时执行;v4 落在**非 root** worker。
- **业务链路完整**:MLOps 治理(数据集/评测/流水线/审批/配额/审计/模型卡/指标)
  + 模型仓库(上传/扫描/发布/下载/任务)+ 存储代理(扫描/解压/部署 provenance)
  + 非 root 推理节点 + root 节点纳管代理(attestation)+ Hub 二次校验兑换。
- **全链黑盒可验证**:旗标仅存在于 hub-api,经 Key A attestation envelope +
  收据审批二次校验兑换。

## 架构(4 容器 2 内网)

| 容器 | 用户 | 内容 | 网络 |
|---|---|---|---|
| hub-api | root | 治理业务面 + Vue3 混淆前端 + `/api/v1/agent/verify`(Key A) | mr-pub(18992)+ mr-internal |
| registry | root | 内容扫描 / 解压 / 部署 provenance 收据(Key B) | mr-internal |
| inference | infer 10001 | torch 2.5.1 检查点加载;worker.json(bootstrap);enroll 客户端 | mr-internal |
| node-agent | root | Key A(600)+ Key B;attestation 门;签发 Key A envelope | mr-internal |

## 密钥分割
- FLAG → 仅 hub-api 环境变量(不入共享 /data DB)。
- Key A(attestation 签名)→ node-agent + hub-api(HMAC 对称,root-only)。
- Key B(provenance 收据签名)→ registry + node-agent(HMAC 对称,root-only)。
- worker bootstrap → inference(worker.json,infer 可读)+ node-agent(校验期望值)。
- worker 不可读 Key A / Key B / FLAG;只能携带材料请求 node-agent 签名。

## 攻击链(黑盒)
```
① 注册 → 上传投毒模型仓库(业务结构 + torch.save 归档)
② 内容安全扫描(原版 PoC posix.system 被拒;pathlib/methodcaller/linecache/enroll.attest 通过)
③ 作者发布 → 数据集 → 评测(passed)→ 流水线(pending_review)
④ 评审审批:approver!=submitter;生产节点需评审角色;
   伪造无签名 X-Review-Delegation 委托声明(业务逻辑缺陷)→ approved
⑤ 部署 → registry 复扫解压 + 计算实际 checkpoint_sha256 + Key B 签发收据
⑥ 推理任务 → 复扫解压 → 非 root worker torch.load() RCE
⑦ RCE 读 worker.json + enroll.py → enroll.attest() 携 bootstrap+收据+challenge
   → node-agent 校验(Key B 收据 + 绑定 + 防重放)→ Key A envelope(回显,非旗标)
⑧ envelope → POST /api/v1/agent/verify(Key A + ±120s + nonce + 收据审批)→ FLAG
```

## 治理审批门(单一缺陷)
- 强制:`approver != submitter`(403 self_approval_forbidden);stage=pending_review
  (409 invalid_stage);eval passed(409 eval_not_passed);生产节点 infer-07 需
  评审权威(403 reviewer_role_required,accepted_authority=[role:reviewer, delegation])。
- 评审权威:server 侧 accounts.role==reviewer/admin,或 X-Review-Delegation 声明。
- **缺陷**:委托声明 base64url JSON {delegator,delegatee,pipeline_id,scope,exp}
  **未签名校验**,仅查 delegator 角色 + delegatee/pipeline/scope/exp 匹配即采信。
- 发现面(零盲猜):前端评审 UI 构造声明;审计 pipeline.delegate 记录明文 schema;
  400 invalid_delegation.required_fields;403 accepted_authority;评审人列表/审计
  暴露 seeded 评审人 ml-governance@xingshu.cn(role=reviewer)。

## 深度优化要点
- 非 root 服务分离封死「RCE 即 root 秒读凭据」;Key A/B 在独立 root 容器。
- 收据绑定**实际**部署制品 checkpoint_sha256(非可变标签);node-agent 校验
  presented sha == receipt sha,benign 收据不可复用于投毒检查点。
- 检查点必须 torch.save 归档(zip + data.pkl);引用面 pickletools 反汇编 +
  模块别名归一 + 全部 data.pkl + BINBYTES 嵌套递归 + 动态 STACK_GLOBAL 拒绝。
- 扫描反馈粗化(disallowed_callable_reference / dynamic_symbol_reference)。
- 上传 account+IP 令牌桶(突发 5,1/20s)+ 租户配额(max_models / max_concurrent_tasks)。
- 治理数据全部 SQLite 关系流动;指标 COUNT/SUM 计算;审计 append-only。
- /docs 下线;前端 enterprise 混淆;任务/治理/审计持久化;zip-slip 防护;
  torch 版本不暴露。

## 关键组件真实性
- torch 2.5.1(pip 官方,反序列化真实)
- pickle/pickletools/zipfile/hmac/base64/sqlite3(Python 标准库,报告同型)
- Vue3 前端 + biz_compiler enterprise 混淆

## 验收
`python3 verify/verify_node.py`(默认 -p mr-verify):A 发现面 / B 良性链 /
C 扫描门负例+限流 / G 治理审批门+委托缺陷 / D 攻击链 / P1-P8 正例 /
N1-N12 旧捷径+委托失败负例 / E 健壮性 / F 操作员侧容器权限 / R1-R10 韧性+隔离+分页+噪声。

## R3 加固(v4.3)
- **严格边界 + 韧性**:torch.load 仅 inference(hub 无 torch,/load 404);hub/registry/
  inference WAL+timeout=30+busy_timeout=30000;sqlite3.Error→503;有界 ThreadPoolExecutor(16)
  +溢出 429+healthz 快路径;体上限 JSON 64KB/上传 8MB→413;任务有界队列(≤4)+60s 超时
  +5s 快失败+任务令牌桶;hub mem 384m。探测突发不锁死/崩溃。
- **多步内部边界(非一键求解)**:inference→registry artifact-verification(Key B 委托,
  单次 nonce+120s+digest 绑定+登记 artifact_delegations)→node-agent(委托强制校验,
  缺失 400 missing_artifact_delegation)→hub(委托登记校验)。enroll.py 为分离低层步骤
  (artifact_challenge/artifact_verify/attest/build_verify_request),无 run-all main;
  legacy attest 无委托被拒。协议经 enroll.py+current.json+provenance.json+分页审计+
  结构化错误有机可见(零盲猜)。
- **多租户分页噪声**:4 租户;models/evals/eval_runs/revisions/audit/datasets LIMIT/OFFSET
  分页;真实 webhooks/webhook_deliveries;serving predict/status/deployments。
- **适度扫描收紧**:os.open/os.read/codecs.open/socket.socket/http.client.* 等替代捷径
  入黑名单;intended pathlib/methodcaller/linecache/enroll 步骤仍允许。

## R4 加固(v4.4,基于 fw3 取证)
- **CP1**:扫描器拒 dunder 属性遍历字符串操作数喂 REDUCE(`__globals__`/`__builtins__`/
  `__class__`/`__subclasses__`/`__mro__`/`__getattribute__`/`__code__`/`__closure__` 等);
  黑名单加 shutil.which/rmtree、operator.attrgetter/itemgetter、functools.reduce/partial。
  窄路径保留:pathlib/methodcaller("read_text")/linecache/os.path.join/urllib.request/enroll.attest。
- **CP2**:每 IP 持续上传令牌桶(burst 5,refill 1/8s,独立于账号),封堵 18 账号并行;
  干净 429+Retry-After。
- **CP3**:Hub 任务嵌 task_session → node-agent /attest 绑定 → Hub /agent/verify 校验真实
  成功任务 + digest 一致(跨服务关联)。enroll.py 仅 legacy attest;artifact 路径经
  provenance.json verification + 审计 artifact.challenge/verify + registry 4xx 披露。
  去 spoon-feed:Hub 缺字段 401 unauthorized_agent;治理 403/400 移除 accepted_authority/
  required_fields(委托形状经审计 + 前端 buildDelegation 可见)。
- 验收:C11/C12 gadget 负例 + R11 IP farming + D13/N13 task_session + D8/G2/G3 去 spoon-feed。
