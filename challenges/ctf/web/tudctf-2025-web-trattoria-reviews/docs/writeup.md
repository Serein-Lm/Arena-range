# Trattoria Reviews Writeup

## 题目信息
- 比赛：TU Delft CTF 2025
- 类别：web
- 分值：299
- 作者：martin

## 解题思路
### solution.txt
```python
Second-order SQL injection.

1. Register a user with username:

brrr", 1), ((SELECT password from users where username = "admin"), 1), ("brrrrrr

2. Log in
3. Add a restaurant as favourite. The SQL injection payload will trigger and the admin password will be added in the list of favourited users.
4. Log in as admin and go to the admin panel

```