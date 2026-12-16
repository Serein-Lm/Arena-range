# Build & Infrastructure Architecture — 星悦互动内容电商与创作者平台 (`xingyue`)

- **A-Repo Source**: `/root/.gemini/antigravity-cli/brain/cd242821-818c-458b-b32e-932352f4f5dc/scratch/campaign/s2_xingyue` (`world.yaml` SHA-256: `029a9c7ed67f97f5...`)
- **ASI World / Version**: `w-78960a9c2c00` / `x9bca724cf5-g1.u8`
- **Step Patterns**: 0 (`none`)

## Component Specifications

| Component | vCPU | RAM (GB) | Disk (GB) | Packages (sample) | Files | Probes | SHA-256 |
|---|---:|---:|---:|---|---:|---:|---|
| `u-xingyue-app` | 2 | 1.5 | 30 | `nodejs,node-pg,curl,redis-tools` | 13 | 2 | `9c4da513c095` |
| `u-xingyue-creator` | 2 | 1.5 | 15 | `nodejs,node-pg,curl,redis-tools` | 12 | 2 | `bf26878b2868` |
| `u-xingyue-db` | 2 | 2 | 20 | `postgresql,postgresql-16,redis-server,redis-tools` | 3 | 3 | `f8fd7aee3696` |
| `u-xingyue-dns` | 1 | 1 | 10 | `bind9,bind9-utils,dnsutils,python3,curl` | 4 | 4 | `ca82b45ad728` |
| `u-xingyue-edge` | 1 | 1 | 10 | `nginx,openssl,curl` | 5 | 6 | `7ec064da9dfe` |
| `u-xingyue-media` | 2 | 2 | 20 | `curl,ca-certificates,openssl,nodejs,python3,tar` | 7 | 5 | `82621b4a4e0d` |
| `u-xingyue-mid` | 2 | 1.5 | 30 | `nodejs,node-pg,curl` | 6 | 2 | `a6d56270dc15` |
| `u-xingyue-oa` | 2 | 1.5 | 30 | `nodejs,node-pg,curl` | 6 | 2 | `9d7e44f1a89c` |
| `u-xingyue-vault` | 2 | 1.5 | 30 | `nodejs,node-pg,curl` | 6 | 2 | `3be622a38cd4` |
