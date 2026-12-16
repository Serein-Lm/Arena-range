# Burnt Bread Writeup

## 题目信息
- 比赛：BlockCTF 2021
- 类别：pwn
- 分值：500
- 作者：BlockCTF

## 解题思路
暂无官方 writeup。这是一道堆利用 pwn 题，利用 malloc/free 管理的记录结构中的漏洞（如 UAF/double-free/heap overflow）泄露 libc 地址后劫持控制流获取 shell，再 `cat /flag` 读取 flag。