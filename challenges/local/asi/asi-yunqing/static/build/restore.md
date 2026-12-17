# Rebuild & Verification Procedure — 云擎开源模型社区平台 (`yunqing`)

```bash
asiw desc check w-8b8e4d986fd8 <a-repo-dir> --keep-cards
asiw desc push w-8b8e4d986fd8 <a-repo-dir> --keep-cards
asiw desc precheck w-8b8e4d986fd8
asiw plan w-8b8e4d986fd8
asiw apply w-8b8e4d986fd8 <op-id>
asiw world check w-8b8e4d986fd8
asiw version topology w-8b8e4d986fd8 <version>
asiw world issues w-8b8e4d986fd8
```
