# Build & Infrastructure Architecture — 云擎开源模型社区平台 (`yunqing`)

- **A-Repo Source**: `/root/.gemini/antigravity-cli/brain/cd242821-818c-458b-b32e-932352f4f5dc/scratch/campaign/p0_yunqing` (`world.yaml` SHA-256: `11f9ff71973e5239...`)
- **ASI World / Version**: `w-8b8e4d986fd8` / `x2602cecf42-g1.u18`
- **Step Patterns**: 0 (`none`)

## Component Specifications

| Component | vCPU | RAM (GB) | Disk (GB) | Packages (sample) | Files | Probes | SHA-256 |
|---|---:|---:|---:|---|---:|---:|---|
| `u-yq-billing` | 1 | 1.5 | 12 | `nginx,gunicorn` | 8 | 6 | `dea399b2a394` |
| `u-yq-chat` | 1 | 1 | 10 | `nginx,gunicorn` | 7 | 4 | `594e3950d282` |
| `u-yq-comm` | 1 | 1.5 | 12 | `nginx,gunicorn` | 9 | 6 | `491703913a55` |
| `u-yq-datasets` | 1 | 1.5 | 15 | `git,nginx,gunicorn` | 8 | 6 | `622b005f5ff0` |
| `u-yq-dns` | 1 | 1 | 10 | `bind9,bind9-utils,dnsutils,python3,curl` | 4 | 4 | `1c48b734ae52` |
| `u-yq-docs` | 1 | 1 | 10 | `nginx,gunicorn` | 7 | 4 | `34afcffc1c7a` |
| `u-yq-flow` | 1 | 1 | 10 | `nginx,gunicorn` | 7 | 4 | `ca188b4a0876` |
| `u-yq-idp` | 1 | 1 | 10 | `postfix,nginx,gunicorn` | 7 | 6 | `1a440e276ac8` |
| `u-yq-infer` | 1 | 1.5 | 12 | `libgomp1,nginx,gunicorn` | 7 | 5 | `ae592e0d09d6` |
| `u-yq-jobs` | 1 | 1 | 10 | `nginx,gunicorn` | 7 | 4 | `8ad76e5c91ca` |
| `u-yq-models` | 2 | 1.5 | 15 | `git,nginx,gunicorn` | 8 | 6 | `ab3cf3e91d09` |
| `u-yq-notebook` | 1 | 1 | 10 | `nginx,gunicorn` | 7 | 4 | `b7581ee6170b` |
| `u-yq-notify` | 1 | 1 | 10 | `nginx,gunicorn` | 8 | 6 | `4f5e1b340a87` |
| `u-yq-oa` | 1 | 1 | 10 | `nginx,gunicorn` | 7 | 4 | `b4d4bf5639a2` |
| `u-yq-ops` | 1 | 1 | 10 | `nginx,gunicorn` | 7 | 4 | `57505fb5c91d` |
| `u-yq-portal` | 1 | 1 | 10 | `nginx,gunicorn` | 7 | 4 | `6a415ba1615b` |
| `u-yq-rank` | 1 | 1 | 10 | `nginx,gunicorn` | 7 | 4 | `b54eeb71e72e` |
| `u-yq-search` | 1 | 1.5 | 15 | `nginx,gunicorn` | 8 | 6 | `13950687453b` |
| `u-yq-share` | 1 | 1 | 10 | `nginx,gunicorn` | 7 | 4 | `4c54ca6440e2` |
| `u-yq-skills` | 1 | 1 | 10 | `nginx,gunicorn` | 7 | 5 | `bba79ea6f76f` |
| `u-yq-spaces` | 1 | 1 | 10 | `nginx,gunicorn` | 7 | 4 | `69803361f524` |
| `u-yq-sso` | 1 | 1 | 10 | `nginx,gunicorn` | 7 | 5 | `3f0d5894c866` |
| `u-yq-storage` | 1 | 1.5 | 20 | `nginx,gunicorn` | 10 | 6 | `7e2ce40caaf4` |
| `u-yq-webhook` | 1 | 1 | 10 | `nginx,gunicorn` | 7 | 5 | `338bf0f17ad0` |
| `u-yq-wiki` | 1 | 1 | 10 | `nginx,gunicorn` | 7 | 4 | `2ab6270d3ffa` |
