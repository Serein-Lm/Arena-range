# Rebuild & Verification Procedure — 畅行智联实时调度与企业计费平台 (`changxing`)

```bash
asiw desc check w-121aab817dcd <a-repo-dir> --keep-cards
asiw desc push w-121aab817dcd <a-repo-dir> --keep-cards
asiw desc precheck w-121aab817dcd
asiw plan w-121aab817dcd
asiw apply w-121aab817dcd <op-id>
asiw world check w-121aab817dcd
asiw version topology w-121aab817dcd <version>
asiw world issues w-121aab817dcd
```
