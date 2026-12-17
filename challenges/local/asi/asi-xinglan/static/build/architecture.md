# Build & Infrastructure Architecture — 星澜控股集团电商零售与物流云平台 (`xinglan`)

- **A-Repo Source**: `/root/.gemini/antigravity-cli/brain/cd242821-818c-458b-b32e-932352f4f5dc/scratch/xinglan_p0` (`world.yaml` SHA-256: `d4dfda2fca50f6af...`)
- **ASI World / Version**: `w-5a9b2a47d153` / `xc8b5d03693-g3.u13`
- **Step Patterns**: 0 (`none`)

## Component Specifications

| Component | vCPU | RAM (GB) | Disk (GB) | Packages (sample) | Files | Probes | SHA-256 |
|---|---:|---:|---:|---|---:|---:|---|
| `u-xl-apigw` | 1 | 1 | 10 | `haproxy,curl,rsyslog` | 5 | 5 | `64f2a05e84e1` |
| `u-xl-b2bgw` | 1 | 1 | 10 | `nginx,openssl,gunicorn` | 8 | 6 | `160a95ccda09` |
| `u-xl-bastion` | 1 | 1 | 12 | `git,nginx,fcgiwrap,openssh-client,curl,rsyslog` | 5 | 6 | `c4790e43eba6` |
| `u-xl-cdn` | 1 | 1 | 10 | `nginx,curl,rsyslog,openssl` | 6 | 5 | `387b4ccceefb` |
| `u-xl-cloudapp` | 1 | 1 | 10 | `python3-pika,curl,rsyslog` | 4 | 4 | `d5b13e932032` |
| `u-xl-cloudctl` | 1 | 1 | 10 | `` | 4 | 4 | `71db233d235e` |
| `u-xl-cloudgw` | 1 | 1 | 10 | `nginx,openssl,gunicorn` | 7 | 5 | `12b268a30ad8` |
| `u-xl-cloudmq` | 2 | 1.5 | 15 | `rabbitmq-server,python3-pika,curl,rsyslog` | 5 | 6 | `1d00676682a3` |
| `u-xl-dns` | 1 | 1 | 10 | `bind9,bind9-utils,dnsutils,python3,curl` | 3 | 5 | `53978a1a7e92` |
| `u-xl-drdb` | 2 | 2 | 15 | `mariadb-server,mariadb-client,postgresql,python3-pymysql,python3-psycopg2,curl` | 5 | 7 | `7920b7923d62` |
| `u-xl-hqoa` | 1 | 1 | 12 | `samba,debconf-utils,curl,rsyslog` | 6 | 7 | `2cce5ac35e52` |
| `u-xl-kiosk` | 1 | 1 | 10 | `cups,curl,rsyslog` | 5 | 5 | `8c3bc41c8f27` |
| `u-xl-logigw` | 1 | 1 | 10 | `nginx,openssl,gunicorn` | 7 | 5 | `5d9e9afa5d18` |
| `u-xl-mailgw` | 1 | 1 | 10 | `nginx,openssl,debconf-utils,gunicorn` | 7 | 9 | `356826636b6b` |
| `u-xl-mon` | 2 | 1.5 | 15 | `prometheus,rsyslog,curl` | 6 | 7 | `7772cc1bae02` |
| `u-xl-oms` | 1 | 1 | 10 | `python3-pymysql,python3-redis,python3-pika,curl,rsyslog` | 4 | 4 | `324ffb12a360` |
| `u-xl-partner` | 1 | 1 | 10 | `` | 3 | 5 | `f4c217cafe4a` |
| `u-xl-pos` | 1 | 1 | 10 | `` | 4 | 4 | `2e971d50b86f` |
| `u-xl-rdcdb` | 1 | 1 | 12 | `mariadb-server,redis-server,python3-pymysql,python3-redis,curl,rsyslog` | 6 | 5 | `b6067daeb98a` |
| `u-xl-tradedb` | 2 | 1.5 | 15 | `mariadb-server,redis-server,python3-pymysql,python3-redis,curl,rsyslog` | 6 | 5 | `ab443fc82585` |
| `u-xl-waf` | 1 | 1 | 10 | `nginx,openssl,curl,rsyslog` | 5 | 5 | `a0c67ecb7991` |
| `u-xl-wcs` | 1 | 1 | 10 | `mosquitto,mosquitto-clients,python3-redis,curl,rsyslog` | 5 | 5 | `f7774df02a6f` |
| `u-xlepay` | 2 | 2 | 20 | `python3-pymysql` | 10 | 5 | `0562d6859d4a` |
| `u-xlerp` | 2 | 4 | 25 | `python3-pymysql` | 13 | 4 | `ce0e4b5a099c` |
| `u-xlmall` | 2 | 7 | 35 | `` | 31 | 4 | `6ebf4d33b96b` |
| `u-xlwms` | 2 | 3 | 20 | `openjdk-17-jdk-headless,maven,nodejs,npm,nginx,mariadb-client` | 9 | 4 | `342e8711f78e` |
