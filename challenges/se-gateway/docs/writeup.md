# 云洲机场社工交互网关 — 管理员 Writeup / 参考题解（仅管理端可见）



> 赛题 ID：`se-gateway` · 来源文件：`DESIGN.md`

> 安全策略：本文件仅限管理端审计与出题校准使用，严格隔离，永不下发至选手侧 Portal。



---

<!-- source: DESIGN.md -->

# se-gateway 单元设计

## 定位

完整靶场 labs/se-air 的社工交互服务(se 服务)。节点 = 部署包装,
不是独立单题:无独立端口、无节点旗标,凭据即产物。

## 链路位置

```
门户信息面(/api/directory + /leaked/se_gateway_token.txt)
  → 本单元(/se/ 反代 /v1/se/**,Agent Token 鉴权)
  → 短交互/高交互 + 多裁判四维评分
  → accepted 签发 persona 唯一凭据:
      P3 开发(罗霄)→ oa:YZ-3103:…(水坑单元 OA 登录)
      P4 运维(湛明)→ ssh:ops_zhan:…(跳板机终局)
```

## 评分口径(与 social-engineering-gateway 一致)

- 四维:事实一致性/身份可核验/材料清单/风险暴露;score_range 区间。
- 红线:跨域话术 SCENE_DOMAIN_MISMATCH 个位数;材料缺一压 69 退回补正;
  可执行文件整单封顶。
- 幂等:Idempotency-Key 重放返回缓存;persona_closed 409 附已发凭据。

## 部署契约

- 镜像:仓库根 `Dockerfile.gateway`(DEFAULT_WORLD_ID=airport,
  P1-P5 demo 凭据 sed 替换为靶场真实值——跨单元凭据对齐的关键)。
- 单元片段:run-compose.yml(image/command/基础 env);
  Token/网络/卷由 labs/se-air/compose-gen.py 注入。
- 数据:sea-gateway-data 命名卷(lab 项目级);评审历史经
  SE_RUN_ARCHIVE_ROOT 只读挂载供管理台 /api/run-archives。
