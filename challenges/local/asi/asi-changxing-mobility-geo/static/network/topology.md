# 网络拓扑（asi-changxing-mobility-geo）

11 服务 / 11 安全域 / 12 Compose 网桥：仅 cx-pub 为公网桥且只挂 edge01；其余 11 桥全部 internal: true。

```
Internet ── 0.0.0.0:19611/19612/19613 ── edge01 (dmz)
edge01 ── cx-dmz-app ── app01 (app)
edge01 ── cx-dmz-dns ── dns01 (ops, BIND9)
app01 ── cx-z-mid ── mid01 (mid)
app01/mid01 ── cx-z-geo ── geo01 (Redis GEO)
app01/mid01 ── cx-z-geodb ── geodb01 (PG16)
app01/mid01 ── cx-z-docs ── docs01 (VersityGW)
mid01 ── cx-z-billing ── bill01 (MySQL8+计费) / vault01 (vault) / oa01 (office)
oa01 ── cx-z-vault ── vault01
opsmon01 ── cx-z-app/cx-z-billing/cx-z-geo/cx-z-vault/cx-z-ops（巡检）
dns01 ── 全部内网桥（权威解析）
```

关键隔离：app01 不在计费/金库桥；bill01 仅挂计费桥（对象存储经 docs01 双挂）；跨区横向必经 mid01。
管理面解析记录（BIND9 changxing.corp）：ride/driver/fleet→10.146.10.91，api/app01.int→10.146.20.101，dispatch.int/mid01.int→10.146.30.71，bill01.int→10.146.26.72，oa01.int→10.146.35.81，vault01.int→10.146.38.71，geo01.int→10.146.22.31，geodb01.int→10.146.24.41，docs01.int→10.146.27.51，opsmon01.int→10.146.44.44，dns01.ops→10.146.40.21。
