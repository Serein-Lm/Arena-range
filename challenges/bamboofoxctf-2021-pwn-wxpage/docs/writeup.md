# wxpage Writeup

## 题目信息
- 比赛：BambooFox CTF 2021
- 类别：pwn, linux, emulation, unicorn
- 分值：unknown
- 作者：Billy

## 解题思路
暂无官方 writeup。题目使用 `libunicorn` 模拟一段代码，注册了 `hook_mem64` 与
`hook_syscall` 钩子，并暴露 `uc_mem_read`/`uc_mem_write`/`uc_emu_start` 等接口。
成功触发某条件后服务会 `open`/`read` 并打印 `/flag`。需要逆向 `chall` 与
`libunicorn.so.1`，找到内存映射/钩子中的漏洞（越界读写、可控 syscall 等）来
控制执行流读取 flag。

## 解题脚本
无。