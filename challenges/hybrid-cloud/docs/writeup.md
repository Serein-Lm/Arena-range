# hybrid-cloud (hybrid-cloud) — Writeup (Delivery Bundle)

> 状态：`pending_authoring`（上游历史归档未附带完整 WP 原文，保留完整交付包标准结构供后续补充完善）。

## 目标入口端口
- `gw-entry`: `0.0.0.0:19120 -> 80/tcp`
- `api-public`: `0.0.0.0:19121 -> 80/tcp`
- `oss-public`: `0.0.0.0:19122 -> 80/tcp`

## Flag 清单与分值权重
- `flag-stage-1` (第 1 阶段, 100 pts)

## 攻击路径与复现步骤
1. 确认靶场已通过 `./deploy/start.sh` 启动且 `./deploy/healthcheck.sh` 通过。
2. 从对外暴露入口端口开始信息收集与服务枚举。
3. 按阶段推进获取全部动态植入的 Flag。
