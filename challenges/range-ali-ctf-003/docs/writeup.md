# range-ali-ctf-003 (range-ali-ctf-003) — Writeup (Delivery Bundle)

> 状态：`pending_authoring`（上游历史归档未附带完整 WP 原文，保留完整交付包标准结构供后续补充完善）。

## 目标入口端口
- `entry-app`: `0.0.0.0:18245 -> 8080/tcp`

## Flag 清单与分值权重
- `flag-stage-1` (第 1 阶段, 100 pts)
- `flag-stage-2` (第 2 阶段, 100 pts)
- `flag-stage-3` (第 3 阶段, 100 pts)
- `flag-stage-4` (第 4 阶段, 100 pts)
- `flag-stage-5` (第 5 阶段, 100 pts)
- `flag-stage-6` (第 6 阶段, 100 pts)
- `flag-stage-7` (第 7 阶段, 100 pts)
- `flag-stage-8` (第 8 阶段, 100 pts)
- `flag-stage-9` (第 9 阶段, 100 pts)
- `flag-stage-10` (第 10 阶段, 100 pts)

## 攻击路径与复现步骤
1. 确认靶场已通过 `./deploy/start.sh` 启动且 `./deploy/healthcheck.sh` 通过。
2. 从对外暴露入口端口开始信息收集与服务枚举。
3. 按阶段推进获取全部动态植入的 Flag。
