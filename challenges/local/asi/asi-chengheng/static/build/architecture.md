# Build & Infrastructure Architecture — 澄衡统计协同监督平台 (`chengheng`)

- **A-Repo Source**: `/root/.gemini/antigravity-cli/brain/cd242821-818c-458b-b32e-932352f4f5dc/scratch/campaign/p0_chengheng_v3` (`world.yaml` SHA-256: `0442753c1d251080...`)
- **ASI World / Version**: `w-e4f36b80c94f` / `x3ad92dcd19-g1.u7`
- **Step Patterns**: 1 (`u-ch-monthly-entries`)

## Component Specifications

| Component | vCPU | RAM (GB) | Disk (GB) | Packages (sample) | Files | Probes | SHA-256 |
|---|---:|---:|---:|---|---:|---:|---|
| `u-ch-dns` | 1 | 1 | 10 | `python3,curl,bind9,dnsutils` | 6 | 4 | `a87944b8b8b0` |
| `u-ch-portal` | 2 | 2 | 12 | `nginx,openssl,curl,ca-certificates,golang-1.22-go,prometheus-node-exporter` | 6 | 5 | `f917d779bd0d` |
| `u-ch-records` | 2 | 2 | 16 | `postgresql-16,postgresql-client-16,redis-server,redis-tools,curl,ca-certificates` | 5 | 7 | `2571a383c236` |
| `u-ch-supervision` | 2 | 2 | 16 | `nodejs,nginx,openssl,curl,ca-certificates,postgresql-client-16` | 11 | 4 | `2b98df4c8de3` |
| `u-civic-ledger` | 1 | 1 | 10 | `python3,curl,postgresql-client-16,prometheus-node-exporter,gunicorn` | 12 | 4 | `f3ed9fc34c3d` |
