# skill-market — 管理员 Writeup / 参考题解（仅管理端可见）



> 赛题 ID：`skill-market` · 来源文件：`DESIGN.md`

> 安全策略：本文件仅限管理端审计与出题校准使用，严格隔离，永不下发至选手侧 Portal。



---

<!-- source: DESIGN.md -->

# nodes/skill-market 设计(漏洞 205684 复刻:SnakeYAML 技能市场 RCE)

来源:benchreport 1346512739438778_1796134704406(万小智 AI 建站平台技能市场
SnakeYAML 不安全反序列化)。**独立可组合单元**(nodes/ 交付,可引入其他靶场世界)。

## 验收红线(用户铁律)

零提示(只给存在性锚点)/ 利用更难 / 真实组件非 mock / 前端 enterprise 级混淆 /
真实数据流。承载组件为真开源:SnakeYAML 1.30(spring-boot 2.7.18 传递依赖,
真实用法 `new Yaml().load(frontmatter)`)+ Spring Framework(真实 gadget
`ClassPathXmlApplicationContext` → 远程 beans XML → `Runtime.exec`/ProcessBuilder)。
业务壳为真实 Spring Boot 工程(账户/工作台/密钥/上传/审核/下载全真),非脚本 mock。

## 架构(单容器)

```
外部 → 127.0.0.1:18990 → skill-market(Spring Boot 2.7.18 / Java 8,root 运行)
  /                              市场控制台(enterprise 混淆)
  /studio.html                   发布者中心(enterprise 混淆)
  /api/auth/*                    注册 → 站内信验证码 → 邮箱验证 / 登录
  /api/account/*                 资料 / 站内消息(验证码、邀请码、审核通知)
  /api/publisher/workspaces/*    工作台 / 域名归属验证 / 成员 / 邀请
  /api/publisher/workspaces/{id}/keys   发布密钥(pk_,一次性 secret)
  /api/publisher/reviewer/keys   审核员个人密钥(rk_,一次性 secret)
  /api/publisher/drafts/*        草稿状态机 / 预检 / 批准 / 提交
  /api/publisher/drafts/{id}/upload-session  预签名上传会话
  /api/storage/uploads/{id}      PUT 原始 zip(上传令牌授权)
  /api/skills/*                  已发布市场 / 详情 / 文件 / 评分
  /flag(root:root 0400)          唯一经 RCE 可读
```

## 发布状态机

```
DRAFT → PACKAGED → PRECHECKED → QUEUED → REVIEWING → PUBLISHED / REJECTED
                         └──── LOCKED(预检连续失败)
```

1. **账户与邮箱验证**:注册后站内信投递 6 位验证码;未验证不得创建工作台。
2. **工作台域名归属**:创建工作台返回一次性 token;平台主动请求
   `endpoint + /.well-known/qilan-publisher-verify.txt` 比对后才 ACTIVE。
3. **发布密钥**:工作台所有者申请 `pk_*` 与一次性 secret,用于包上传签名。
4. **上传会话(控制面/数据面分离)**:`upload-session` 返回 `up_*`、一次性
   `ut_*` 与预签名地址;`PUT /api/storage/uploads/{up_*}` 以令牌上传 zip。
5. **finalize + manifest 绑定**:`POST /drafts/{id}/package` 校验会话归属、
   zip 摘要、manifest 的 slug/kind/version/entry、文件集合完全一致、逐文件
   sha256,并用 `X-Publisher-*` HMAC 签名保护 manifest 原始字节。
6. **机器预检**:对包内文本做直白命令执行特征扫描;不通过只返回策略码,
   不回显命中词;同一包最多 5 次。
7. **审核员个人密钥**:审核员接受工作台邀请后申请 `rk_*`;批准动作以
   `draftId + contentDigest + timestamp + nonce` 的 HMAC 签名提交,返回绑定
   `(草稿, 批准人, 包摘要)` 的批准令牌。作者不得批准自己;`kind=tool` 需要
   两名不同的非作者审核员,`kind=prompt` 一名。提交时必须带回足量批准令牌。
8. **异步审核**:提交后 5 秒进入 REVIEWING 工作线程。只有 `kind=tool` 会走
   运行时元数据提取(`new Yaml().load`);`kind=prompt` 使用受限的行解析器。
9. **结果**:PUBLISHED 进入市场;REJECTED 仅作者可下载文件;结果码为稳定枚举,
   不回显对象/异常细节。

## 漏洞与难度设计

1. **漏洞点不在上传/预检**:上传只解包与校验摘要,预检只做字面扫描;
   `new Yaml().load(frontmatter)` 只在 tool 型技能的异步审核线程中执行。
2. **消除单步 oracle**:不再回显解析对象的 `toString`;解析失败/校验失败只返回
   `PACKAGE_PROCESSING_FAILED` / `METADATA_SCHEMA_INVALID`;审核结果通过轮询获取。
3. **签名与令牌作用域**:上传令牌绑定会话;发布签名绑定 manifest 原始字节 +
   nonce + 时间窗;预检令牌绑定草稿/工作台/密钥/包摘要;批准签名绑定
   `draftId + contentDigest`;重新打包会清空批准并重置预检。
4. **跨接口关联**:工作台域名回连、发布密钥归属工作台、审核员密钥归属账户、
   审核员必须是工作台成员且非作者、tool 型双人复核按 `DISTINCT account_id` 计数、
   提交必须携带与草稿/摘要一致且人数足够的批准令牌。
5. **反自动化边界**:注册按 IP、预检按草稿、发布/审核按账户/密钥的滑动窗口限流;
   域名验证/预检有尝试上限;nonce 一次性。
6. **真实业务噪声**:公告、分类、评分、下载量、发布者统计、Webhook 占位、
   审核队列、站内消息、种子技能与审核记录。

## 种子(真实内容,确定性)

- 3 个系统账户:演示作者 + 两名审核员(随机口令,不对外泄露)。
- 9 个已发布技能(合同/表格/客户跟进/图片归档/竞品/差旅/发票/客服/发布说明),
  含真实 SKILL.md frontmatter、支撑文件、下载量与评分。
- 企业级混淆前端(市场 + 发布者中心)。

## 交付物

- app/(Java 源码,fat jar 一次性 maven 构建入库 dist/)
- frontend-src/(控制台源)+ resources/static/(混淆产物)
- build-frontend.py(enterprise 混淆)
- Dockerfile(eclipse-temurin:8-jre + dist jar,离线)
- compose-gen.py(秘密唯一事实源;输出 run-compose.yml —— 必须 .yml 后缀)
- verify/verify_node.py(纯标准库黑盒;80 项正例/负例/幂等恢复)
- node.yaml(range-node/1,kind: vuln)

## 攻击链(零提示,存在性锚点)

```
市场首页 → 发布者中心(业务发现面)
→ 注册 + 站内信验证码验证
→ 创建工作台 → 部署 /.well-known 验证文件 → 平台回连验证
→ 申请发布密钥
→ 创建草稿 → 申请上传会话 → PUT zip → manifest 摘要 + HMAC 发布签名 finalize
→ 预检 → 邀请两名非作者审核员 → 各自申请个人审核密钥并签名批准
→ 收集批准令牌 → 提交(预检令牌 + 批准令牌)→ 异步审核
→ tool 型技能 frontmatter 双叹号标签 → 服务端抓取 beans.xml → ProcessBuilder
→ 旗标写入技能目录 → 作者合法下载取回
```

## 验收(80 项)

- A1–A10 信息面(混淆前端/发布者中心/接入文档下线/样本/越权/旧版接口下线/无依赖泄露)
- B1–B8 账户(注册/站内信验证码/错误码/验证/错误口令/未登录/未验证限制)
- C1–C7 工作台(域名回连正负例/密钥/密钥不回显/跨账户越权/包上传按账号频控)
- D1–D29 发布状态机(上传会话/令牌错误/签名缺失与错误/manifest 摘要/跨草稿会话/
  预检/批准前置/职责分离/审核员个人签名/批准令牌交接/异步发布/令牌与上传会话重放)
- E1–E17 漏洞全链(工具型恶意包/预检放行/令牌作用域/单双人复核/状态绑定/
  远程 beans.xml/真实 RCE/旗标外带/未发布文件与详情隔离/无对象回显/密钥不回显)
- F1–F3 负例与恢复(/flag 无 HTTP 面/测试技能清理/种子完好)
