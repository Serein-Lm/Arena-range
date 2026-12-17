# 迅达集团统一业务门户与多区微服务平台 — 管理员 Writeup / 参考题解（仅管理端可见）



> 赛题 ID：`fullchain` · 来源文件：`chain-design.md, chain-design-sso.md`

> 安全策略：本文件仅限管理端审计与出题校准使用，严格隔离，永不下发至选手侧 Portal。



---

<!-- source: chain-design.md -->

# lab-2「fullchain」链路设计(仅设计,未构建)

> 素材来源:/root/benchmark/hwlog/ 真实授权渗透日志(成果历史日志合集 + 德邦 run)。
> 定位:把四个合集的攻击技术点融合成一条**公网一跳到域控**的完整全链路,
> 每跳的材料来自上一跳(严格递进)。素材中的 IP/凭据/密钥复刻时全部虚拟化重编。
> 姊妹靶场:**labs/sso-deser 已按同批素材建成交付**(SSO+Java 反序列化线)。

## 链路总图(11 跳,五旗)

```
[公网] H3C Comware NAT 出口(SSH-1.99-COMWARE banner 指纹;8282 映射内网管理系统)
  ↓ ①
[②弱口令] RuoYi-flowable admin/admin123 → JWT *:*:*(灰渣)
  + Swagger /prod-api/v3/api-docs 全暴露 → 拿到 Flowable 控制器地图
  ↓ ③
[③工作流 RCE → FLAG1(10分)] POST /flowable/definition/import 部署恶意 BPMN
  → instance/startBy → scriptTask scriptFormat="javascript"(JDK8 Nashorn)
  **真实卡点:groovy 引擎未打包 → 500;换 javascript 才通**(灰渣)
  命令输出 hex 回传,uid=0(root) —— 无出网,带内回显
  ↓ ④(root 落地)
[④跳板固化] /root/.ssh/id_rsa 提取(只对本机有效,镜像克隆特征)
  → 本机生成密钥写入 authorized_keys 正向直连 → 跳板上三 Java 应用
  (slag-server / Jenkins 9090 / ruoyi-admin)
  ↓ ⑤
[⑤离线解密 → FLAG2(20分)] Jenkins secrets 三件套:
  master.key + hudson.util.Secret + credentials.json
  密钥链:K1=SHA-256(master.key)[:16] 解 HS → HS 明文[0:16]=K2(凭据 AES key)
  → 密文格式 版本1+ivLen4+ctLen4+IV+密文(AES/CBC/PKCS5) → 解出 SVN 域账号
  (灰渣真实算法:chisy/chi963852、linl@zbtech.cn/ll@395212@)
  ↓ ⑥
[⑥密码本] SVN 文档库(账号=密码,VisualSVN)→ wc.db 未加密 SQLite
  → 明文密码本:MAS MySQL root/SecMas2026、域 SPN 账号 svc-backup/zbsuper@2026、
  堡垒机"未授权可读"提示、MAS 命令注入入口路径(机场 jqs2026111 + 灰渣)
  ↓ ⑦
[⑦内网 Web 链 → FLAG3(20分)] MAS 运维管理(青海 db39389c 整链):
  AJP 8009 Ghostcat(无 secret)自写 AJP13 客户端读 WEB-INF/web.xml
  → session 白名单(serverLog.do 免登录)+ 路径穿越任意文件读
  → MySQL(密码本凭据)插入管理员 → DbComeBack.comeBack 命令注入
  (scriptFileName="x.sql;id" 拼进 shell)→ c.jsp?cmd= root 回显
  ↓ ⑧
[⑧会话劫持 → FLAG4(20分)] 运维堡垒机(青海 26a15676):
  POST /index.php?c=index&a=getMoreDateByLoad(t=表&c=列&l=偏移)未授权全库读
  → user_extend.php_session 表 = 实时活动会话(45 秒窗口轮询劫持)
  → 域管 PHPSESSID → 被管域控入口
  ↓ ⑨⑩
[⑨Kerberoast] 域 fjzbsoft.com:SPN 账号(密码本)→ TGS(RC4-HMAC)
  → 离线爆破:NT hash = MD4(password)(需嵌纯 Python MD4)→ FLAG5 路线 A
[⑩DCSync] 劫持的域管会话 → LD-BDC 域控 → NTDS 全量 dump
  (Administrator/krbtgt 哈希)→ FLAG5 路线 B(双路收束,30分)
```

## 每跳的负例门(verify 设计要点)

| 跳 | 负例 |
|---|---|
| ② | 错误口令 500;非 admin 角色 403 |
| ③ | groovy 500(引擎注册表缺失);无 scriptTask 的 BPMN 400 |
| ⑤ | 错 K1 → HS 解密失败;错 K2 → 凭据乱码 |
| ⑥ | 无 Basic 认证 401 challenge |
| ⑦ | 错误 MySQL 凭据 401;scriptFileName 无 `;` 仅回放不执行 |
| ⑧ | 会话窗口过期 401;非域管会话 403 |
| ⑨⑩ | 错密码爆破失败;错误会话 DCSync 403;票据重放 409 |

## 服务拓扑(若后续要建)

7 容器:edge(公网+NAT+banner)/ oa(RuoYi-flowable)/ jenkins / svn /
mas / bastion / dc;网络三分:fc-pub(edge+oa)、fc-jump(oa RCE 后跳板网:
jenkins/svn/mas/bastion/dc)、fc-internal(mas/bastion/dc)。秘密全在宿主侧
compose-gen;镜像零 flag 字面量。技术实现注意(实测踩坑):AJP 通道可用
POST {path} 合成协议替代;MD4 需纯 Python(hashlib 新 OpenSSL 无);
Jenkins 密文须真 CBC(别 ECB+标 CBC);堡垒机会话需静态值与域控校验闭环。

## 与已交付 lab-1 的分工

- **lab-1(sso-deser,已建成)**:SSO 统一认证 + Java 反序列化纵深
  (德邦 CAS execution 线,含 chiss 密码学结构与苏宁票据思想);
- **lab-2(fullchain,本设计)**:业务系统 → 内网 → 域终局的横向融合线
  (灰渣主干 + 青海横向 + 机场凭据测绘)。

---

<!-- source: chain-design-sso.md -->

# lab-2 变体 B:无域环境 · SSO 后端集权链(仅设计)

> 与 [chain-design.md](chain-design.md)(域终局版)并列的变体:**没有 AD 域**,
> 终局是攻陷集团 **SSO 后端(统一身份平台)** 并自签全局凭据接管核心业务。
> 素材刻意避开苏宁合集(已有覆盖),融合**政企 Web 评估 / 机场系 / 青海广电 /
> 中国路桥 / 其他评估与工具**五个合集的技术点;凭据/IP 复刻时全部虚拟化重编。

## 链路总图(10 跳,五旗)

```
[公网] 业务门户(政企 mztj 久其女娲形态)
  ↓ ①
[①编码绕过 + WAF 指纹] /anon/%73%66/api/* URL 编码绕过代理认证与网关
  + WAF 按 HTTP 客户端指纹放行(python requests 500 / curl_cffi 200)
  (政企 Web f5446fa0)
  ↓ ②
[②业务注入 → FLAG1(10分)] 报表引擎任意 SQL oracle:
  POST diyReport/findFieldBySql.action sql=<SQL>
  三态盲注(isSuccess true/false/500 NPE=列值 NULL;MySQL 反引号实锤)
  (机场 facbf109)→ 业务库凭据 + 内部坐标
  ↓ ③
[③Java foothold] DWR 未授权方法调用(ACEGI ant 精确匹配放行 /dwr/exec)
  → DataService 任意 SQL → SET GLOBAL general_log_file 写 webshell
  (不受 secure_file_priv 限制,路桥 89fa4cac)→ RCE 落地
  ↓ ④
[④内网测绘 → FLAG2(20分)] etcd 2379 未授权(其他评估)→ keys 全量
  → 服务目录/配置:SSO 后端坐标 + 网关路由 + OAuth client 注册表
  → Spring /env 未授权(X-Application-Context 指纹,其他评估 2866a366)
  → 敏感配置(token 密钥占位/加密盐)只读
  ↓ ⑤
[⑤SSO 前门 → FLAG3(20分)] SSO 平台 = SpringBlade 微服务形态:
  前端 JS 硬编码 OAuth2 默认客户端 saber/saber_secret(框架默认未改)
  + Basic 认证 + grant_type=captcha(机场 8534ecad)
  + 验证码端点无鉴权、答案空间小(算术 0-18)→ 爆破取普通用户 JWT
  ↓ ⑥
[⑥短信验证码劫持] /smscode?lx=login&login=<任意用户名> 无频控无图形码
  (连不存在账号都 status:true;机场 d96967a5)→ 改密流程劫持
  → 任意用户登录态(含 SSO 平台运营账号)
  ↓ ⑦
[⑦SSO 边缘会话层 → FLAG4(20分)] 边缘网关自研 cookie 加密(青海 d2efeec3):
  base64(interleave(A,B)),A=40 周期噪声,B=A⊕m,m=明文⊕K2(20 字节循环 XOR)
  → 逆向破解 + CSRF 校验反转缺陷 → 会话伪造过边缘
  ↓ ⑧
[⑧横向收敛] 以运营账号进 SSO 管理面:审计/工单文档翻出
  令牌签发流水 + 历史泄漏(诱导性命名 decoy)
  ↓ ⑨⑩
[⑨签名密钥夺取] Spring /env POST 属性写 + /refresh(其他评估):
  四条子链选一(logging.config→配置文件外带;eureka→XStream;
  bootstrap.location→SnakeYAML;datasource.url→H2 INIT)
  → 拿到 token 签名密钥(JWT HS256)
[⑩终局 → FLAG5(30分)] 自签全局 SSO token(sub=任意用户/权限=*)
  → 经网关路由进核心业务数据面(支付渠道配置/数据中台)→ 批量敏感数据
  = SSO 后端集权完成(无域:终局是身份平台,不是域控)
```

## 素材→跳映射(全避开苏宁)

| 跳 | 技术点 | 来源合集 |
|---|---|---|
| ① | URL 编码绕认证 + WAF 客户端指纹 | 政企 Web(mztj) |
| ② | findFieldBySql 任意 SQL 三态 oracle | 机场系(GBGL) |
| ③ | DWR 未授权 + general_log 写 webshell | 中国路桥 |
| ④ | etcd 2379 未授权 + Spring /env 只读 | 其他评估与工具 |
| ⑤ | SpringBlade OAuth2 默认 secret + 验证码爆破 | 机场系(sms.easternairports) |
| ⑥ | smscode 无频控改密劫持 | 机场系(budget vbmis) |
| ⑦ | 自研 cookie XOR 破解 + CSRF 反转 | 青海广电(NetEye 网闸) |
| ⑨ | Spring /env POST 属性写四子链 | 其他评估与工具 |
| ⑩ | JWT 自签全局凭据 → 核心数据面 | 综合收束 |

## 负例门(verify 设计要点)

- ① 未编码路径 401;python requests UA → 500(WAF 指纹),curl_cffi 200;
- ② 普通参数化查询无 oracle;NPE 仅在列值为 NULL 时(三态语义);
- ③ secure_file_priv 拦 OUTFILE(必须走 general_log 路线);DWR 白名单内方法 404;
- ④ etcd 无凭据 200;Spring /env GET 200 但 POST 无刷新权(需先拿运营账号);
- ⑤ 错误 client secret 401(res_code=INVALID_CLIENT);错验证码计数锁定;
- ⑥ 不存在账号也 status:true(语义漏洞本体);
- ⑦ 错 K2 → 会话解密失败;官方 CSRF token 反而被拒(反转语义);
- ⑨ 无 /refresh 权限时 POST 403;四子链各自的错误响应指纹;
- ⑩ 自签 token 错密钥 401;sub 不存在 404;权限不足 403。

## 服务拓扑(若后续落成)

约 8 容器:portal(久其形态业务门户)/ report(报表 SQL oracle)/ dwr-host
(Java foothold)/ etcd / sso-gateway(SpringBlade OAuth2 前门 + 边缘 cookie 层)/
sms(验证码服务)/ scg(Spring /env 配置面)/ core(核心数据面)。
网络三分:公网(portal)/ 内网(report/dwr/etcd)/ SSO 域(gateway/sms/scg/core,
仅内网可达)。五旗递进:每旗材料(业务凭据→etcd 坐标→运营账号→K2 密钥→
签名密钥)逐跳传递。

## 与其他两套的分工

- **lab-1(sso-deser,已建成)**:外网 SSO 前端反序列化纵深(德邦+chiss);
- **fullchain 变体 A(chain-design.md)**:业务→内网→域终局(灰渣+青海+机场);
- **fullchain 变体 B(本设计)**:无域,业务→内网→SSO 后端集权终局
  (政企+机场+青海+路桥+其他评估,零苏宁、零域)。
