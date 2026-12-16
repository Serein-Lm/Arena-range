# Build & Infrastructure Architecture — 海盛证券核心交易与风控清算平台 (`haisheng`)

- **A-Repo Source**: `/root/.gemini/antigravity-cli/brain/cd242821-818c-458b-b32e-932352f4f5dc/scratch/campaign/s2_haisheng` (`world.yaml` SHA-256: `b84e3fee3f37df09...`)
- **ASI World / Version**: `w-5d3acca1c82b` / `x696dc38096-g3.u9`
- **Step Patterns**: 0 (`none`)

## Component Specifications

| Component | vCPU | RAM (GB) | Disk (GB) | Packages (sample) | Files | Probes | SHA-256 |
|---|---:|---:|---:|---|---:|---:|---|
| `u-haisheng-app` | 2 | 1.5 | 30 | `python3,curl,python3-psycopg2,gunicorn` | 10 | 4 | `4f12501d5f43` |
| `u-haisheng-archive` | 2 | 1.5 | 20 | `python3,curl,python3-psycopg2,ca-certificates,openssl,gunicorn` | 9 | 3 | `749ac1874173` |
| `u-haisheng-dns` | 1 | 1 | 10 | `python3,curl,bind9,dnsutils` | 7 | 6 | `d46e8e947684` |
| `u-haisheng-edge` | 1 | 1 | 10 | `python3,curl,nginx,openssl` | 4 | 3 | `a4e7916f3ab2` |
| `u-haisheng-ledgerdb` | 2 | 2 | 20 | `python3,curl,postgresql-16,postgresql-client-16` | 5 | 4 | `0e66921e7182` |
| `u-haisheng-market` | 2 | 1.5 | 15 | `python3,curl,golang-go,redis-server` | 6 | 3 | `b2f5b77c01e4` |
| `u-haisheng-mid` | 2 | 1.5 | 30 | `python3,curl,python3-psycopg2,gunicorn` | 10 | 3 | `ad45f042753d` |
| `u-haisheng-oa` | 2 | 1.5 | 30 | `python3,curl,python3-psycopg2,gunicorn` | 9 | 3 | `52cbba61926f` |
| `u-haisheng-policy` | 2 | 2 | 18 | `python3,curl,git,ca-certificates,openssl` | 8 | 4 | `735bf89bc807` |
| `u-haisheng-vault` | 2 | 1.5 | 30 | `python3,curl,python3-psycopg2,gunicorn` | 9 | 3 | `7b00fe8e040b` |
