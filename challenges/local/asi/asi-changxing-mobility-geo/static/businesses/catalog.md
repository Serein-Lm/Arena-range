# 业务目录（asi-changxing-mobility-geo）

| 业务面 | 入口 | 框架 | 鉴权 | 定位 |
| :--- | :--- | :--- | :--- | :--- |
| 乘客出行预约门户 | 0.0.0.0:19611 /passenger | Vue 3 | JWT aud=passenger | 已加固 |
| 司机实时调度台 | 0.0.0.0:19612 /driver | Preact 10 | HMAC-SHA256 请求签名 | 最弱突破口 |
| 企业车队中心 | 0.0.0.0:19613 /fleet | React 18 | JWT aud=fleet + 签名下载 URL | 已加固 |

内网配套：调度中台（样式渲染/派单/复核/计费同步）、企业计费（MySQL 账务/归档/结算签发）、合规审批（授信）、回款核销金库、Redis GEO 运力、PG16 行程事实、VersityGW 证照档案、BIND9 权威解析、运行监控。

API 明细见 `static/data-layer/apis.jsonl`（90 条业务 API）；表结构见 `static/data-layer/tables.jsonl`。
