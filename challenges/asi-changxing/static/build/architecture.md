# Build & Infrastructure Architecture — 畅行智联实时调度与企业计费平台 (`changxing`)

- **A-Repo Source**: `/root/.gemini/antigravity-cli/brain/cd242821-818c-458b-b32e-932352f4f5dc/scratch/campaign/s2_changxing` (`world.yaml` SHA-256: `4db17a03dacda892...`)
- **ASI World / Version**: `w-121aab817dcd` / `x8078a3e94a-g2.u11`
- **Step Patterns**: 0 (`none`)

## Component Specifications

| Component | vCPU | RAM (GB) | Disk (GB) | Packages (sample) | Files | Probes | SHA-256 |
|---|---:|---:|---:|---|---:|---:|---|
| `u-changxing-app` | 2 | 1.5 | 30 | `curl,python3,ca-certificates,golang-1.22-go` | 21 | 3 | `9835284ae073` |
| `u-changxing-bill` | 2 | 2 | 18 | `curl,python3,ca-certificates,mysql-server,python3-pymysql,gunicorn` | 6 | 4 | `2419325ea121` |
| `u-changxing-dns` | 1 | 1 | 10 | `curl,python3,ca-certificates,bind9,bind9-utils,dnsutils` | 7 | 5 | `dbd83135bed1` |
| `u-changxing-docs` | 2 | 1.5 | 18 | `curl,python3,ca-certificates,gunicorn` | 7 | 3 | `939ab40f4556` |
| `u-changxing-edge` | 1 | 1 | 10 | `curl,python3,ca-certificates,nginx,gunicorn` | 8 | 3 | `44d2058172d8` |
| `u-changxing-geo` | 2 | 1.5 | 12 | `curl,python3,ca-certificates,redis-server,redis-tools,gunicorn` | 5 | 4 | `3281266af989` |
| `u-changxing-geodb` | 2 | 2 | 18 | `curl,python3,ca-certificates,postgresql-16` | 2 | 3 | `6adb17d77b9f` |
| `u-changxing-mid` | 2 | 1.5 | 30 | `curl,python3,ca-certificates,golang-1.22-go,postgresql-client-16` | 13 | 3 | `7e674e7d7503` |
| `u-changxing-oa` | 2 | 1.5 | 30 | `curl,python3,ca-certificates,golang-1.22-go` | 9 | 3 | `d2aba2578eb0` |
| `u-changxing-opsmon` | 2 | 2 | 18 | `curl,python3,ca-certificates,prometheus,adduser,libfontconfig1` | 6 | 5 | `a58d1e9daf20` |
| `u-changxing-vault` | 2 | 1.5 | 30 | `curl,python3,ca-certificates,golang-1.22-go` | 9 | 3 | `283170b24276` |
