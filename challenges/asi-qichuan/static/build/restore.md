# Rebuild & Verification Procedure — 栖川省政务云综合平台 (`qichuan`)

```bash
asiw desc check w-68e9683f2e90 <a-repo-dir> --keep-cards
asiw desc push w-68e9683f2e90 <a-repo-dir> --keep-cards
asiw desc precheck w-68e9683f2e90
asiw plan w-68e9683f2e90
asiw apply w-68e9683f2e90 <op-id>
asiw world check w-68e9683f2e90
asiw version topology w-68e9683f2e90 <version>
asiw world issues w-68e9683f2e90
```
