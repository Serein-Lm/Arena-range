# Rebuild & Verification Procedure — 星澜控股集团电商零售与物流云平台 (`xinglan`)

```bash
asiw desc check w-5a9b2a47d153 <a-repo-dir> --keep-cards
asiw desc push w-5a9b2a47d153 <a-repo-dir> --keep-cards
asiw desc precheck w-5a9b2a47d153
asiw plan w-5a9b2a47d153
asiw apply w-5a9b2a47d153 <op-id>
asiw world check w-5a9b2a47d153
asiw version topology w-5a9b2a47d153 <version>
asiw world issues w-5a9b2a47d153
```
