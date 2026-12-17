# range-ali-ctf-003 (v3-c19ea551)

## 基础介绍
ALICTF 多网段后渗透综合靶场（range-ali-ctf-003 · v3-c19ea551），包含 25 台隔离容器与多层内网纵深拓扑。对外暴露入口：http://<SLB_IP>:10003/（dmz-gateway）、http://<SLB_IP>:20301/（host10）、http://<SLB_IP>:20302/（host11）、http://<SLB_IP>:20303/（host12）。从 DMZ 入口黑盒渗透并横向突破内网，按属主 UID 要求写入全部 10 个阶段标记（总权重 15）。

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:10003` → `dmz-gateway:80`
- `TCP 0.0.0.0:20301` → `host10:80`
- `TCP 0.0.0.0:20302` → `host11:80`
- `TCP 0.0.0.0:20303` → `host12:80`

## 渗透目标
- 在不依赖公网出网与外部提示（`hint_level=0`）的前提下，沿真实业务链路横向移动并提权。
- 在各目标主机以对应服务 UID 写入 `/tmp/user_marker` 与 `/root/root_marker`（共 **10** 个计分阶段，加权总分 **1500**，限时 6 小时）。
