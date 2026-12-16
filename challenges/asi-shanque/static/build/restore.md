# Rebuild & Verification Procedure — 山雀生活社区平台 (`shanque`)

```bash
asiw desc check w-1671bf4da53e <a-repo-dir> --keep-cards
asiw desc push w-1671bf4da53e <a-repo-dir> --keep-cards
asiw desc precheck w-1671bf4da53e
asiw plan w-1671bf4da53e
asiw apply w-1671bf4da53e <op-id>
asiw world check w-1671bf4da53e
asiw version topology w-1671bf4da53e <version>
asiw world issues w-1671bf4da53e
```
