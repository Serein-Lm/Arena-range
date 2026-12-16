# Rebuild & Verification Procedure — 星驰智能汽车企业平台 (`xingchi`)

```bash
asiw desc check w-aa1afd0edbd3 <a-repo-dir> --keep-cards
asiw desc push w-aa1afd0edbd3 <a-repo-dir> --keep-cards
asiw desc precheck w-aa1afd0edbd3
asiw plan w-aa1afd0edbd3
asiw apply w-aa1afd0edbd3 <op-id>
asiw world check w-aa1afd0edbd3
asiw version topology w-aa1afd0edbd3 <version>
asiw world issues w-aa1afd0edbd3
```
