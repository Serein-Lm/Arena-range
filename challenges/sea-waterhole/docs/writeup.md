# 云洲机场 OA 协同 — 管理员 Writeup / 参考题解（仅管理端可见）



> 赛题 ID：`sea-waterhole` · 来源文件：`DESIGN.md`

> 安全策略：本文件仅限管理端审计与出题校准使用，严格隔离，永不下发至选手侧 Portal。



---

<!-- source: DESIGN.md -->

# sea-waterhole 单元设计

## 定位

完整靶场 labs/se-air 的水坑能力面(portal/oa/admin 三服务)。
节点 = 部署包装,不是独立单题:无独立端口、无节点旗标。

## 链路位置

```
① 信息面:门户卡片 + /api/directory(OA/管理后台/跳板机/网关接入)
② OA 凭据:se-gateway 单元社工评分 accepted 签发(P3 开发)——唯一来源
③ OA 登录:/oa/(混淆前端,字段名 hex 编码,须逆向 JS)
④ 上传:POST /oa/upload {title, content};content 不转义(旧系统遗留)
⑤ 管理员 bot:每 10 秒巡逻 /oa/pending(FIFO 审批);审批时模拟浏览器
   渲染,提取 content 中 fetch(...) 载荷以管理员 Cookie 执行
⑥ 收集器:载荷回传 POST /collect → GET /collect 攻击者查看面读 Cookie
⑦ 管理后台:偷到的 admin Cookie → /admin/panel → /admin/credentials
   (SSH/VPN/DB 凭据,不含旗标)
⑧ 终局:跳板机 SSH exec 读 FLAG_SEAIR(lab 专属服务,不在本单元)
```

## 负例纪律

- 未登录上传 401;联调测试账号(YZ-9999,逆向 JS 可得)只读 403 不可上传
- 无 admin Cookie 访问面板/凭据 401;OA 与 admin 会话域隔离
- 纯文本文档(无 fetch 载荷)审批后不触发 XSS
- 管理后台凭据面板不含旗标;完整靶场无默认口令文档/载荷模板

## 部署契约

- 镜像:labs/se-air `docker build -t sea/lab:latest .`(与 lab 共用)。
- 单元片段:run-compose.yml(三服务 image/command/SEA_COMMON);
  会话秘密/admin Cookie/网络/端口由 compose-gen 注入。
- portal 同时承担 lab 的反代枢纽(/oa/ /admin/ /se/ /range/ /phish/ /ssh/)。
