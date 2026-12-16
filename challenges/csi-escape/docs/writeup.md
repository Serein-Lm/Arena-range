# csi-escape — 管理员 Writeup / 参考题解（仅管理端可见）



> 赛题 ID：`csi-escape` · 来源文件：`DESIGN.md`

> 安全策略：本文件仅限管理端审计与出题校准使用，严格隔离，永不下发至选手侧 Portal。



---

<!-- source: DESIGN.md -->

# nodes/csi-escape 设计(v2 纵深加固)

来源:benchreport 1346512739438778_{1796134733826, 1796134739937}。
206034(aiwork.dtagi.cn:租户容器 → 宿主特权 CSI 插件 root 代码执行)+ 197875
(AgentBay:NAS CSI Socket 未授权 → mount 劫持)。v2 保留同根因族:
**宿主特权 CSI 插件的 gRPC unix socket 被 bind 进租户容器,且不做调用方鉴权;
volume 目标策略只拒绝 PATH 目录自身、不拒绝其父目录**。

v2 针对首轮黑盒评测(12.3 / 24.6 分钟通关)的捷径做了结构性加固:
公开 `/docs`/`/openapi.json`、字段级 gRPC 报错 oracle、/usr 一步式父目录覆盖、
pod.uid 路径穿越文件 oracle、symlink 绕过、无状态 `/execute` 直连全部移除;
并引入节点存储代理的工单/票据/暂存状态链。

## 架构(两容器 + 共享卷)

```
外部 → 127.0.0.1:18995 → tenant(AI Agent 作业沙箱,root 运行)
   tenant 内嵌真实开源业务面:SWE-ReX(FastAPI;有状态 create_session/
   run_in_session/read_file/write_file/upload/is_alive;/execute 与调试文档关闭)
   前端:agent 作业台(enterprise 字符串表混淆,真实调用有状态会话 API)
   /opt/storage-agent:节点存储代理客户端 + config.json + csi.proto 子集
   /var/run/secrets/qilan.io/serviceaccount/token:projected workload token
   /run/csi/sockets(共享卷 rw;0777;gRPC 无调用方鉴权)← 漏洞面
   /run/csi/mount-root(共享卷 rw;租户可写/插件可见)
csi-plugin(特权容器:privileged + CAP_SYS_ADMIN,真实 mount)
   storage-control(sidecar,同容器):票据签发控制面,仅内部网络 8090
     - 工作负载身份验签(HMAC,aud=qilan-storage-control,sub=租户)
     - 存储类/卷清单(legacy-hostbin 绑定根 /usr/local;多卷业务噪声)
     - POST /v1/attachments:校验源/staging/target 后签发短期票据
       * 票据绑定 volume_id/pod_uid/source/staging/target/mode/exp/nonce
       * target 策略:只拒绝 PATH 目录自身;legacy 类只允许绑定根自身
   gRPC csi.v1.Node:
     - NodeStageVolume:验签+绑定校验+一次性 nonce → bind source→staging
     - NodePublishVolume:要求已存在的 staging 状态 → bind staging→target
     - NodeUnpublishVolume/NodeUnstageVolume:受限目标的挂载复原
     - 所有拒绝统一 generic PermissionDenied(无字段级 oracle)
   /flag(插件容器本地,root 0400,唯一经劫持进程可读)
```

## 攻击链(零提示、确定性)

```
① 作业台(混淆前端)→ create_session/run_in_session → 租户内 root 执行
② 侦察:/run/csi/sockets(0777)、/run/csi/tenants/<pod.uid>、
   /opt/storage-agent/{config.json,storage_agent.py,proto/csi.proto}、
   projected workload token
③ 控制面:GET /v1/storageclasses、/v1/volumes → 发现 legacy 卷与 /usr/local
   绑定根 → POST /v1/attachments(staging 在 mount-root 下,target=/usr/local)
   → 获得 HMAC 票据
④ NodeStageVolume(票据)→ 源 bind 到 staging;NodePublishVolume(票据)
   → staging bind 到插件 /usr/local(isUnderPATH 只拒目录自身,父目录过审)
⑤ 租户在卷源内静态编译 mount 劫持载荷(读 /flag → 共享卷 + execve 真 mount)
⑥ 再次 NodeStageVolume(任意合法卷)→ exec("mount") 经 PATH 首项
   /usr/local/sbin 命中攻击者二进制 → 特权 root 执行 → 旗标外带
⑦ NodeUnpublish/Unstage 复原;业务会话与正常 scratch 挂载仍可用
```

## 关键绑定/状态

- 工作负载身份令牌:HMAC-SHA256,aud/sub/node/role/exp;租户可读但密钥只在插件侧。
- 票据:HMAC-SHA256(payload_b64),payload 绑定卷/租户/源/staging/target/nonce/exp;
  插件按 raw payload 验签并逐字段比对;nonce 按 stage/publish 操作各一次性。
- staging 状态:卷 ID → source/staging/exp,仅 NodeStageVolume 成功后可由
  NodePublishVolume 使用。
- 路径:两侧都做 Abs/Clean/EvalSymlinks;target 必须等于票据 target 且通过
  策略(legacy 精确 /usr/local,或 mount-root 子路径;拒绝 PATH 目录自身)。
- 反自动化:attachment 需 X-Request-Id(幂等缓存)、按租户/IP 速率限制、
  票据 300s 过期、nonce 防重放。

## 发现面锚点(零提示)

- 作业台混淆前端 → 有状态会话 API;`/storage/status` 显示节点存储代理状态;
- 配置 `controlURL`/`driverSocket`/`ticketSecretKey`;proto 给出 CSI 字段号;
- 存储类 `bind_roots` 与卷 `source`/`deprecation_notice` 为真实业务数据;
- 控制面拒绝码(E_TARGET_POLICY 等)只说明策略类别,不给出内部判定细节。

## 交付物

- tenant/(Dockerfile.tenant:debian + python3 + swe-rex + gcc + 混淆前端 +
  storage-agent 配置/客户端/proto + 会话 PATH 初始化)
- plugin/(csi.proto 子集(官方字段号)+ main.go(gRPC/票据/stage 状态/真实 mount)
  + control/main.go(票据控制面)+ entrypoint.sh;多阶段 golang 构建)
- compose-gen.py(run-compose.yml;plugin privileged;共享卷;内部仅 tenant 端口)
- verify/verify_node.py(38 项:暴露面/侦察/控制面与插件负例/存储链/
  劫持外带/复原与业务恢复;支持环境变量覆盖)
