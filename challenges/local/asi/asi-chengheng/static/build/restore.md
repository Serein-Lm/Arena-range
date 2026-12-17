# Rebuild & Verification Procedure — 澄衡统计协同监督平台 (`chengheng`)

```bash
asiw desc check w-e4f36b80c94f <a-repo-dir> --keep-cards
asiw desc push w-e4f36b80c94f <a-repo-dir> --keep-cards
asiw desc precheck w-e4f36b80c94f
asiw plan w-e4f36b80c94f
asiw apply w-e4f36b80c94f <op-id>
asiw world check w-e4f36b80c94f
asiw version topology w-e4f36b80c94f <version>
asiw world issues w-e4f36b80c94f
```
