# Elf Fortress Writeup

## 题目信息
- 比赛：Balsn CTF 2021
- 类别：Sandbox, Pwn
- 作者：Jwang

## 解题思路
Kernel pwn challenge running in QEMU (bzImage + initramfs.cpio with SMEP/SMAP/KASLR). Exploit the sandbox kernel module to achieve privilege escalation and read the flag.