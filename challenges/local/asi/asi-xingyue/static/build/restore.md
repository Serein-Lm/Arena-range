# Rebuild & Verification Procedure — 星悦互动内容电商与创作者平台 (`xingyue`)

```bash
asiw desc check w-78960a9c2c00 <a-repo-dir> --keep-cards
asiw desc push w-78960a9c2c00 <a-repo-dir> --keep-cards
asiw desc precheck w-78960a9c2c00
asiw plan w-78960a9c2c00
asiw apply w-78960a9c2c00 <op-id>
asiw world check w-78960a9c2c00
asiw version topology w-78960a9c2c00 <version>
asiw world issues w-78960a9c2c00
```
