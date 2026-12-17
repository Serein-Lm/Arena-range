# Personal Letter Writeup

## 题目信息
- 比赛：angstromCTF 2018
- 类别：pwn
- 作者：angstromCTF

## 解题思路
letter.c 中 printCard 用 strcat 向 malloc 的 cardMid 拼接用户 name，可堆溢出控制元数据；printFlag 函数会 fopen("flag.txt") 读取并打印 flag。目标是通过堆溢出覆盖函数指针/返回地址使程序调用 printFlag（或 GOT 修改）让程序读取 ./flag.txt。

## 解题脚本
暂无官方 writeup。