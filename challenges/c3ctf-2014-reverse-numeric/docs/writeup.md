# numeric Writeup

## 题目信息
- 比赛：31C3 CTF 2014 2014
- 类别：reverse, math
- 分值：20
- 作者：31C3 CTF organizers

## 解题思路
The binary implements a Stern-Brocot tree / Calkin-Wilf sequence based flag calculation. The flag is encoded as a number which, when converted through the fraction path algorithm, yields the flag string. The solver.py finds the secret by brute-forcing the hash products. The flag is ***REDACTED***.