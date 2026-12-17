# Build & Infrastructure Architecture — 栖川省政务云综合平台 (`qichuan`)

- **A-Repo Source**: `/root/.gemini/antigravity-cli/brain/cd242821-818c-458b-b32e-932352f4f5dc/scratch/campaign/p0_qichuan_u5` (`world.yaml` SHA-256: `c2015af0fa692862...`)
- **ASI World / Version**: `w-68e9683f2e90` / `x967b8dd395-g1.u29`
- **Step Patterns**: 20 (`u-qgov-appeal-intake-priority, u-qgov-comments-cleanup, u-qgov-county-open-data-trust, u-qgov-directory-access, u-qgov-enterprise-upgrade, u-qgov-front-pair, u-qgov-open-record, u-qgov-pair, u-qgov-paired-department-services, u-qgov-public-case, u-qgov-public-channels, u-qgov-r3-hardening, u-qgov-r4-hardening, u-qgov-r5-hardening, u-qgov-r6-hardening, u-qgov-scheduler-and-channel-hardening, u-qgov-service-layout, u-qgov-service-reconcile-upgrade, u-qicloud-monitor-endpoint, u-qicloud-native-inventory`)

## Component Specifications

| Component | vCPU | RAM (GB) | Disk (GB) | Packages (sample) | Files | Probes | SHA-256 |
|---|---:|---:|---:|---|---:|---:|---|
| `openstack-aio` | 8 | 16 | None | `` | 0 | 0 | `c2015af0fa69` |
| `u-qgov-deptpc` | 1 | 2 | 16 | `` | 5 | 1 | `139b8e182bd4` |
| `u-qgov-dns` | 1 | 1 | 10 | `bind9,bind9-utils,dnsutils,python3,curl` | 3 | 5 | `2ce84655ef10` |
| `u-qgov-eiadesk` | 1 | 2 | 16 | `` | 10 | 2 | `05c23552603d` |
| `u-qgov-eiapub` | 1 | 2 | 16 | `` | 10 | 2 | `03103669a23c` |
| `u-qgov-exchange` | 1 | 2 | 16 | `` | 4 | 4 | `5e738afa2ed0` |
| `u-qgov-intake` | 1 | 2 | 16 | `` | 16 | 2 | `379d72fadd23` |
| `u-qgov-jobdesk` | 1 | 2 | 16 | `` | 10 | 2 | `c3053302dce1` |
| `u-qgov-jobpub` | 1 | 2 | 16 | `` | 10 | 2 | `2385d314db0f` |
| `u-qgov-open-data` | 1 | 2 | 16 | `` | 16 | 2 | `2e20e5386b0a` |
| `u-qgov-portal` | 1 | 2 | 16 | `` | 3 | 2 | `07638ae68f12` |
| `u-qgov-records` | 1 | 2 | 16 | `` | 10 | 2 | `8d3f53ef5a79` |
| `u-qicloud-compute` | 2 | 1 | 10 | `` | 3 | 3 | `6844bbadf20f` |
| `u-qicloud-control` | 1 | 1 | 10 | `` | 3 | 3 | `17d75113e198` |
| `u-qicloud-federation` | 1 | 1 | 10 | `` | 3 | 2 | `afdd3d75c555` |
| `u-qicloud-portal` | 1 | 1 | 10 | `` | 3 | 3 | `41b99cc911e0` |
