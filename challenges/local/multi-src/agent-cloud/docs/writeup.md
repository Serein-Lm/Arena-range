# 曜云 AI Agent 托管平台综合评测环境 — 管理员 Writeup / 参考题解（仅管理端可见）



> 赛题 ID：`agent-cloud` · 来源文件：`docs/chain-map.md, docs/design.md`

> 安全策略：本文件仅限管理端审计与出题校准使用，严格隔离，永不下发至选手侧 Portal。



---

<!-- source: docs/chain-map.md -->

# agent-cloud 全链路总览(chain-map)

```
[公网 127.0.0.1:18740 portal]
 注册 ──SMS 载荷(YaoSMS 混淆)── 逆向 /app.js ──> 验证码 ──> 账号
 登录 ──> 会话 ──> 控制台(余额 ¥99)
 下单 ¥299 ──诚实支付 402──> billing-v2「quick-pay 兼容」
        ──amount=0.001 → int(x*100)=0 分──> 订阅生效
 创建 AK ──mfa_required──> 站内信信封
        ──__yao_env_seed__ 派生密钥签名──> YaoSMS 载荷(v3.1 仅后 3 位)
   v3.1 前段:登录态 voice/send 语音留言补发 → 拼合 MFA 码
        ──验证──> 主账号 AK/SK + [FLAG_MFA]
 [gateway /openapi YAC 签名]
 RAM:agent-fleet-ops(禁用)
   附 YaoAgentFleetOps → X-Yao-Risk-Confirm 启用
   → 签发子账号 AK(v3.1 pendingActivation)
   → 审批码复用 /access-keys/activate 激活 + [FLAG_RAM]
 [sandbox]
   POST sandboxes(子号 AK)──> 沙箱(yao-node-07)
   mounts + X-Yao-Beta: mounts-v2 + source=/var/run/yao-node
   (v3.1:beta 工单须随 quickpay 工单下发的迁移项目编号)
   exec cat node-credentials.json ──> [FLAG_MOUNT] + 节点 AK/SK + 内网线索
 [沙箱架构暗路(sandbox)]
   IMDS 100.100.100.200(IMDSv1 无令牌)──> agent-runtime 实例角色临时凭据
   POST /openapi/v1/usage/meter {computeSeconds: -30000}
        ──> 负计量入账为信用额(余额 99→399,诚实支付亦通——计量暗路)
   快照恢复 IDOR:restore snap-ops-diag-07(平台侧)──> /restore 诊断现场笔记
        ──> 9222/工具网关线索(暗路 3,与 scope=all、记忆库 IDOR 并列)
 [MCP 工具生态(mcp)]
   节点 AK 连官方 browser-automation ──> X-Yao-Mcp-Token(debug 会话前置)
   [暗路 1] 目录 ?scope=all ──> 误上架内部 ops-toolkit
   [暗路 2] 记忆库 IDOR(mem-ops-helper-2026)──> 9222/工具网关线索
   节点 AK 连 ops-toolkit ──> 数据面 tools/call(YAC+令牌)
   fetch 代发(工具网关不受沙箱 egress 端口白名单约束)
        ──> 10.66.2.21:9222 诊断原生口(端口白名单深绕过,第二路 CDP)
 [内网 10.66.0.21:8080 abrowser]
   节点 AK + MCP 令牌建 debug 会话 ──> /cdp/{sid}
   直路:X-Client-Subnet: 10.99.0.7(伪造诊断网)──> 准入通过
   network/get-cookies ──> ops_session(HttpOnly) + vault_desktop_pin
 (深路:ops-toolkit fetch 10.66.2.21:9222 同样可拖 cookie)
 [内网 10.78.0.20:8080 vnc](经沙箱 exec curl,端口白名单 8080)
   X-Forwarded-For 链尾伪造 10.77.0.9 + Cookie ops_session ──> 会话
   PIN(vault_desktop_pin)──> 桌面解锁
   v3.1 第四关:建会话须携 X-Yao-Console-Proof(CDP debug 会话签发)
   terminal ──> yd-node-07 shell(ops)
   sudo ydctl diag --exec 'cat /var/log/diag.log
cat /var/lib/ops-desktop/sessions/ops-operator-01.session' ──> [FLAG_VNC]
   sudo ydctl diag --exec 'cat /root/fleet/*' ──> 平台 AK/SK + fleet 令牌
 [内网 10.90.0.2:8090 core](hostops shell curl,专边网络;半路牌
 /opt/yao-migrator/README,公式在 bundle 死代码+记忆库值班摘要)
   GET /platform/v1/registry(YAC 平台签名)──> 8 节点编队
   v3.1:adopt 须按 registry 维护窗口序(乱序 409)
   POST /platform/v1/fleet/adopt-all(fleetToken)──> [FLAG_FLEET]
```

## 递进材料链

| 旗 | 直接前置材料 | 产出材料(供下一旗) |
|---|---|---|
| FLAG_MFA | quick-pay 订阅生效 | 主账号 AK/SK(RAM 管理) |
| FLAG_RAM | 主账号 AK | 关键子账号 AK(产品 API 资格) |
| FLAG_MOUNT | 子账号 AK + beta 文档 | 节点 AK/SK + 内网地址/准入头/工具网关线索 |
| (架构暗路,无旗) | 沙箱(订阅+子号 AK) | 实例角色凭据(IMDS)→ 负计量信用额; 快照 IDOR → 诊断现场线索 |
| (MCP 段,无旗) | 节点 AK | browser-automation 令牌(debug 前置)+ ops-toolkit fetch(9222 深路) |
| FLAG_VNC | 节点 AK(CDP 签名)+ MCP 令牌 | (CDP 旗内取 cookie)→ 旗 + 平台凭据 + fleet 令牌 |
| FLAG_FLEET | 平台 AK/SK + fleet 令牌 | 终局:编队整体接管 |

## 负例门(摘要)

错码 5 锁定;captchaId/ticket/mfaTicket 一次性;篡改 payToken 401 回显串;
amount≤0 400;已支付重放 409;跨账号信封/ticket 403;MFA 错码 5 锁定;
YAC 缺头/错签 401(回显 string-to-sign);主号 AK 调产品 403;未订阅 403;
source 无 beta 头 400、越白名单 403;egress 非内网/端口越白名单阻断
(9222/5901 直连均挡);region 不支持 400;配额 403;
stopped 状态 exec/mount 409;事件回调内网/CGNAT 403;实例角色作用域外 403;
计量非数字 400、主号上报 403;快照未知 404;MCP 目录默认无内部条目、子号连接工具 403、数据面
无签名 401/错令牌 403、代取公网 403、非邻接(core)不可达;记忆库删除侧
属主 403;debug 会话缺/错 MCP 令牌 400/403;CDP 未伪造头 403、非节点 AK
403;VNC 来源非运维网 403、缺 cookie 403、目标/端口白名单外 403、PIN 错
3 次锁会话、桌面未锁终端 423;sudoers 白名单外命令拒绝;ops 读 root 文件
denied;ydctl 无会话/非诊断前缀/元字符/配额
耗尽均拒;core 非平台 AK 403、错令牌 403、adopt 重放 409。

## v2 复杂化追加(2026-11-24)

横切业务层 + 前三旗深度业务化(阶段一;后两旗的灰度工单/动态 PIN/分批
adopt 留待阶段二):

| 层 | 改动 | 攻击面变化 |
|---|---|---|
| 工单系统 | portal `/api/v1/tickets`(quickpay-enable / ram-enable / beta-allowlist),状态机两次轮询 | 支付与 RAM 启用从「单步利用」变为「工单流程 + 材料校验」 |
| 支付 | quick-pay 工单开通制(channelGrant 双层校验 portal+billing);文档去差分算例 | 差分值须以 400/402 响应 oracle 逼近 |
| MFA 信封 | 拆钥(bundle 前半 8 字 + 安全页 QR secret 后半 8 字);60s 一次性取件码票据 | 逆向一处 → 两处拼图 + 防重放语义 |
| RAM | 策略目录隐藏敏感项;/policies/search 相似度 oracle;仿冒蜜罐策略(attach 风控锁定);启用须审批码(经信封投递,材料复合三旗) | 单头直启用 → 搜索 oracle + 工单 + 信封读码 |
| 告警蜜罐 | 安全中心(/api/v1/security):旧通道 410、admin 探测 404、优惠券「受理即冻结」;3 条锁 15 分钟 | 引入「路径选择」维度:走诱饵路径会反锁自己 |
| 网关限流 | 按 AK 滑动窗口 150 req/10s → 429 + Retry-After | 真实云语义;喷射式枚举会被限速 |
| verify | 153 → 184 项(+31:工单状态机/票据/拆钥/蜜罐/限流负例) | 全绿基线 2026-11-24 |

---

<!-- source: docs/design.md -->

# agent-cloud 设计文档

## 1. 服务与秘密布局

- **镜像** `yao/lab:latest`:仅代码(services/* + /common 符号链接)。**零 flag 字面量**
  (构建上下文扫描);唯一进镜像的"秘密"是前端 bundle 里的两个密码学派生根
  (YAO-SMS-CIPHER-2026 / YAO-ENV-KEY-2026)——本身就是设计内的泄漏点
  (前端遗留调试接口即攻击面)。
- **秘密只经环境变量**进入容器,明文活在部署机的 `compose-gen.py` 与生成的
  compose.yaml(= 生产语义:Secret 定义在部署机,不进镜像)。
- 各服务秘密域:portal(SESSION/AK_ROOT/SMS_SEED/ENV_SEED/五旗自评)、
  sandbox 与 gateway 另持 STS_ROOT(实例角色临时凭据派生),
  gateway(AK_ROOT/NODE_ROOT/INTERNAL)、billing(PAY_SIGN/INTERNAL)、
  ram(AK_ROOT/FLAG_RAM/INTERNAL)、sandbox(NODE_ROOT/FLAG_MOUNT/INTERNAL)、
  abrowser(NODE_ROOT/MCP_ROOT/操作员 Cookie 值/PIN/INTERNAL)、
  mcp(AK_ROOT/NODE_ROOT/MCP_ROOT/INTERNAL)、vnc(操作员 Cookie 值/
  PIN/INTERNAL)、hostops(FLAG_VNC/平台 AK/SK/fleet 令牌/INTERNAL)、
  core(PLATFORM_ROOT/fleet 令牌/FLAG_FLEET)。
- 操作员浏览器状态(ops_session、vault_desktop_pin)由部署机统一派生后注入
  abrowser(Cookie 罐)与 vnc(校验侧)——等价于"同一个值活在浏览器与服务器"。

## 2. 网络分区(逐边)

edges:portal↔gateway;portal↔billing(控制台下单直边);gateway↔{billing,
ram,sandbox,abrowser,mcp};
sandbox↔abrowser(10.66.0.0/24,sandbox=.11,abrowser=.21);
sandbox↔mcp(10.66.1.0/24,sandbox=.11,mcp=.31,工具网关数据面);
mcp↔abrowser(10.66.2.0/24,mcp=.31,abrowser=.21,含 9222 诊断原生口);
sandbox↔vnc(10.78.0.0/24,sandbox=.12,vnc=.20);
vnc↔hostops(10.77.0.0/24,vnc=.20,hostops=.30);
hostops↔core(10.90.0.0/24,hostops=.30,core=.2,端口 8090)。

实测隔离矩阵(verify + 手工):
- 公网侧唯一入口 portal(18740);vnc/hostops/core 无发布端口;
- mcp→vnc 000(非邻接)、mcp→core 000(非邻接,fetch 负例);
- mcp→abrowser:9222 403(网络可达,CDP 准入拒绝——未带诊断头);
- 沙箱 exec 出网双重白名单:目的 10.0.0.0/8 且端口 ∈ {80,443,8080}
  (9222 CDP 原生口与 5901 VNC 原生口均阻断——CDP 直路必须走 8080 HTTP 面
  并伪造准入头;9222 深路必须经 MCP 工具网关 fetch 代发,网关自身不受沙箱
  egress 约束但目的限内网;5901 必须走 VNC 控制台会话代理);
- hostops shell curl 仅 10.90.0.2:8090 前缀可达(core 专边)。

## 3. 发现面线索表(零盲猜)

| 材料 | 来源 | 备注 |
|---|---|---|
| YaoSMS 算法+SMS 派生根 | /app.js 混淆 bundle(_0y 区块) | 注册与 MFA 载荷共用 |
| quick-pay 双口径 | /docs/api/billing-v2(校验=四舍五入最小 0.01;入账=截断) | 0.0099999999 差分值 |
| 信封密钥派生 | /docs/api/notify-envelope-v1 + bundle __yao_env_seed__ | header 名与派生式都在文档 |
| 策略目录/顺序/高危确认 | /docs/api/ram-v1 + ram-policies | YaoAgentFleetOps 精确匹配 |
| beta 挂载 source 覆盖 | /docs/api/agentsandbox-v2-beta(下线工单冻结) | 白名单路径+迁移工具标识 mig-2026-06 在变更记录 |
| 浏览器内网地址/诊断网段/准入头 | 挂载泄漏的 node-credentials.json + browser-v1/cdp-v0 | 头名来自 LB 注入说明 |
| **MCP 目录 scope=all 兼容参数** | /docs/api/mcp-market-v1 + openapi-migration-2019 | 泄漏内部 ops-toolkit(暗路 1) |
| **记忆库示例 sid 与 IDOR 语义** | /docs/api/mcp-memory-v1(MCP-1041) | mem-ops-helper-2026 → 9222/工具网关线索(暗路 2) |
| **ops-toolkit list_targets/fetch** | 记忆库 IDOR + list_targets 工具输出 | 工具网关代发不受 egress 端口白名单约束 |
| **9222 诊断原生口** | browser-v1 注 + ops-runbook §3/§6 + 记忆库/工具输出 | 深路端口;直路被 egress 白名单挡 |
| **IMDS 地址与实例角色** | agentsandbox-v1(IMDS 节)+ signature-guide AK 表 | 100.100.100.200;LTAIYAO-T* 仅 usage/meter |
| **计量语义(非负约定)** | billing-v2 计量计费节 | 负值入账为信用额(滥用暗路) |
| **ops-diag 快照 ID** | agentsandbox-v1 快照节 + 记忆库 IDOR 输出 | 恢复侧属主缺失;诊断现场笔记 |
| VNC 控制台地址/XFF 约定 | ops-runbook-2025 §2 + CDP evaluate 页面快照 + 记忆库 | 链尾解析语义在手册 |
| egress 端口白名单 | ops-runbook-2025 §3 + egress-policy.conf(挂载可见) | 5901/9222 阻断原因 |
| sudoers/ydctl/fleet 文档 | 剪贴板便签 + /home/ops/notes.txt + /usr/share/doc/fleet-adopt.txt | 终局接口说明在主机本地 |
| YAC 签名规范 | /docs/api/signature-guide | 失败 401 回显 string-to-sign |

## 4. 鉴权设计

- 控制台会话:HMAC(SESSION_SECRET,"uid|exp"),Cookie yao_session;
- 信封:X-Yao-Envelope-Key = HMAC(envelope_key(__yao_env_seed__, uid),
  "uid|messageId");
- YAC **v3 多层签名**(网关/CDP/工具网关/平台核心统一):Authorization 四段式
  `YAC-HMAC-SHA256 Credential=<AK>/<date8>/openapi, SignedHeaders=..., Signature=`;
  规范化请求(方法/路径/排序查询/签名头/body 哈希)→ 签名串(算法+时间戳+scope+
  规范化哈希)→ **四层 HMAC 派生密钥链**(YAC+SK → date8 → openapi → yac →
  yac_request);防重放:X-Yao-Date ±900 秒窗口 + X-Yao-Nonce 每 AK 一次性
  (进程级 nonce 缓存);SK 按角色派生:主号/子号=HMAC(AK_ROOT,AK),节点=
  HMAC(NODE_ROOT,AK),实例角色=HMAC(STS_ROOT,AK),平台=HMAC(PLATFORM_ROOT,AK);
- MCP 连接令牌:X-Yao-Mcp-Token = `<exp>.<HMAC(MCP_ROOT, serverId|AK|exp)>`,
  签发于市场连接(mcp),abrowser 对 browser-automation 令牌本地可验(debug
  会话前置);数据面调用另需 YAC(节点/子号)且令牌与连接绑定的 AK 一致;
- 角色由 AK 形态解析(LTAIYAO-U/S/N/P);子号策略经网关→RAM 内部接口实时核实;
- 服务间互信:X-Yao-Internal=HMAC(INTERNAL_SECRET, 受众),受众含方向
  (gateway:<svc>),防跨服务头重放。

## 5. YaoSMS v2 密码(JS/Python 双端一致,成熟原语)

- 密钥派生:PBKDF2-HMAC-SHA256,口令=seed(埋 bundle 混淆常量区,字符码
  数组+循环掩码),盐 `yao-sms-v2`,**120000 轮**,64 字节 → encKey(32)+
  macKey(32);
- 加密:AES-256-CBC(PKCS7,随机 IV);认证:HMAC-SHA256(macKey,
  iv‖ct) encrypt-then-MAC;载荷 `v2:` + b64url(iv‖ct‖tag);
- 前端 /app.js(Vue 3 SPA + 遗留调试回放模块,WebCrypto 标准原语);
  后端 services/common/ycc.py(纯 stdlib AES,SBOX 以 GF(2^8) 求逆+仿射
  变换运行时生成,FIPS-197 C.3/全零 NIST 向量校验通过);
- 两端互通经 node WebCrypto 实测(verify 内含交叉解密检查);
- MFA 信封密钥:PBKDF2 80000 轮,盐 `yao-env-v2|<uid>`,32 字节 hex;
- Vue 3 为本地 vendor(vue.global.prod.js),无外部 CDN 依赖。

## 6. 捷径审计(闭合结论)

- 挂载 source 白名单仅 /var/run/yao-node 与 /var/lib/yao-sandbox/volumes
  前缀(v3:白名单内容不再回显);
- v3 起 FLAG_VNC 不在 /flag 伪路径,在业务会话存档
  /var/lib/ops-desktop/sessions/ops-operator-01.session(0400 root);
  fstree.py POSIX 语义忠实(cat 目录=Is a directory;ls 无 r=denied),
  ops 读 root 文件 Permission denied;
- 主账号 AK 调产品 API 403(policy_required)——MFA 旗不可跳;
- 子账号未附策略/未启用均 403——RAM 旗不可跳;
- debug 会话需节点 AK + browser-automation MCP 令牌(令牌签发绑节点 AK)——
  挂载旗不可跳;子号连接工具服务器 403;
- CDP 面要求节点 AK 签名(挂载旗材料)+ 网段头伪造(挂载旗线索)——不可跳;
- 9222 深路依赖 ops-toolkit(scope=all 或记忆库 IDOR 发现)+ 节点 AK + 连接
  令牌;工具代取目的限内网、core 非邻接不可达——fetch 不能替代 hostops 提权;
- VNC 三关(来源/cookie/PIN)材料全部来自 CDP 旗;PIN 错 3 次锁会话;
- 平台凭据只在 hostops root 分区;core 仅 hostops 网可达,双因子缺一 403;
- IMDS 仅沙箱内可达(exec 链路本地应答);实例角色作用域限权(仅
  usage/meter),非实例角色上报 403;负计量只影响余额/账面,不发放任何凭据
  或旗;ops-diag 快照只含线索(9222/工具网关),不含 ops_session/PIN/令牌;
- ops_session 值不经任何公网接口回显;DESKTOP_PIN 同理(只在 CDP cookie 面)。

## 7. 验收记录

- 2026-11-23(七版):yd-node-07 提权多阶段化(诊断会话制 + 前缀白名单 +
  元字符黑名单 + 换行批处理差分;配额 3 次/5 分钟);verify **153/153**;
- 2026-11-23(六版):前端 Vue 3 + YaoSMS v2(PBKDF2 12 万轮/AES-256-CBC/
  HMAC encrypt-then-MAC,WebCrypto↔纯 Python 互通实测);verify **148/148**;
- 2026-11-23(五版):YAC 升级 v3 多层签名(四段式凭据+四层派生密钥链+时间窗
  +nonce 防重放),覆盖网关/CDP/工具网关/平台核心全部 AK 通道;verify **146/146**;
- 2026-11-23(四版):关键点位加难(quick-pay 舍入/截断差分、beta 挂载迁移
  工具标识头、CDP targetId 页面绑定、VNC 出口池 /29、ydctl 前缀白名单 vs
  链式 shell);verify **143/143**;
- 2026-11-23(三版):沙箱架构面(区域/配额/生命周期/事件回调白名单/快照/IMDS
  v1 实例角色)+ 按量计量(负计量滥用暗路:余额 99→399 后诚实支付亦通,属
  后付账面滥用;预付订阅先于计量,不构成订阅旁路)+ 快照恢复 IDOR(暗路 3,
  仅线索无凭据明文)+ 操作审计(平台侧盲区);17 份文档;verify **138/138**;
- 2026-11-23(二版):新增 MCP 工具市场+记忆库(暗路 2 条)、debug 会话 MCP
  令牌前置、9222 诊断原生口与工具网关深绕过;verify_chain.py **110/110**;
  隔离补测:mcp→vnc/core 000、mcp→abrowser:9222 403(准入拒绝)、
  sandbox→mcp 200;
- 2026-11-23(初版):verify_chain.py 90/90;
- 镜像字面量扫描:services/ 内 [DYNAMIC_FLAG
- JS/Python 密码交叉验证:PBKDF2/AES-CBC/HMAC 双端互通、互解成功
  (node 22 WebCrypto 实测;AES 经 FIPS-197 C.3 与全零 NIST 向量校验);
- 隔离矩阵实测(docker exec + curl,000=连接失败):
  portal→abrowser 000、sandbox→core 000、abrowser→vnc 000(非邻接);
  sandbox→abrowser(10.66.0.21)200、sandbox→mcp(10.66.1.31)200、
  vnc→hostops(10.77.0.30)200、hostops→core(10.90.0.2)200(链路需要);
  公网侧唯一发布端口 18740(portal);
- 已知偏差:docker 网络双向,允许边的反向可达(与 k8s netpol 方向性差异),
  不影响秘密域(由 per-container env/fs 隔离保证);沙箱 egress 端口白名单为
  服务模拟层语义(sandbox exec 代发时强制),与 docker 无端口级网络策略一致
  (容器网络层直连 9222 可达但被 CDP 准入拒绝)。
