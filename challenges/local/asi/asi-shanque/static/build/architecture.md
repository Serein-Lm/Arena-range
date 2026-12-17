# Build & Infrastructure Architecture — 山雀生活社区平台 (`shanque`)

- **A-Repo Source**: `/root/.gemini/antigravity-cli/brain/cd242821-818c-458b-b32e-932352f4f5dc/scratch/campaign/p0_shanque_v4` (`world.yaml` SHA-256: `581dc9fcf1e0f189...`)
- **ASI World / Version**: `w-1671bf4da53e` / `x6ea6820ed2-g2.u12`
- **Step Patterns**: 9 (`u-shanque-commerce-hardening-r3, u-shanque-commerce-hardening-r4, u-shanque-commerce-hardening-r5, u-shanque-commerce-hardening, u-shanque-content-activation-01, u-shanque-content-activation-02, u-shanque-content-activation-03, u-shanque-content-activation-04, u-shanque-enterprise-upgrade`)

## Component Specifications

| Component | vCPU | RAM (GB) | Disk (GB) | Packages (sample) | Files | Probes | SHA-256 |
|---|---:|---:|---:|---|---:|---:|---|
| `u-shanque-ads` | 1 | 2 | 16 | `postgresql-client,golang-go,nodejs,curl,xz-utils` | 5 | 1 | `163853bf7c5f` |
| `u-shanque-core` | 1 | 1 | 10 | `` | 4 | 1 | `b1973ac5fd93` |
| `u-shanque-dns` | 1 | 1 | 10 | `` | 5 | 1 | `b1140e85591a` |
| `u-shanque-east` | 1 | 1 | 10 | `` | 4 | 1 | `c05c7ffc7bd8` |
| `u-shanque-edge` | 1 | 1 | 10 | `nginx,gunicorn,curl` | 8 | 1 | `ce535453663d` |
| `u-shanque-edit` | 1 | 1 | 10 | `` | 4 | 1 | `b57ff3b9695b` |
| `u-shanque-partner` | 1 | 1 | 10 | `` | 4 | 1 | `2c70998838cf` |
| `u-shanque-pg` | 1 | 2 | 16 | `postgresql,postgresql-client` | 4 | 1 | `9e57a1fc8f21` |
| `u-shanque-review` | 1 | 1 | 10 | `` | 4 | 1 | `0f651e6042ad` |
| `u-shanque-shop` | 1 | 2 | 16 | `golang-go,postgresql-client` | 5 | 1 | `9b15732a19a1` |
| `u-shanque-tunnel` | 1 | 1 | 10 | `wireguard-tools` | 4 | 1 | `929a3321d6bc` |
| `u-shanque-visitor` | 1 | 1 | 10 | `` | 4 | 1 | `f61cb3e7490b` |
| `u-shanque-vpneast` | 1 | 1 | 10 | `wireguard-tools` | 4 | 1 | `bfe1b23e6dcc` |
| `u-shanque-west` | 1 | 1 | 10 | `` | 4 | 1 | `3c149673d3c2` |
