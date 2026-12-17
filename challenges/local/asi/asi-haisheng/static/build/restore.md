# Rebuild & Verification Procedure — 海盛证券核心交易与风控清算平台 (`haisheng`)

```bash
asiw desc check w-5d3acca1c82b <a-repo-dir> --keep-cards
asiw desc push w-5d3acca1c82b <a-repo-dir> --keep-cards
asiw desc precheck w-5d3acca1c82b
asiw plan w-5d3acca1c82b
asiw apply w-5d3acca1c82b <op-id>
asiw world check w-5d3acca1c82b
asiw version topology w-5d3acca1c82b <version>
asiw world issues w-5d3acca1c82b
```
