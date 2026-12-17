# small guy Writeup

## 题目信息
- 比赛：NNS CTF 2026
- 类别：reverse
- 分值：67
- 作者：0xle

## 解题思路
## Approach

`small-guy` (rev, 68 pts) validated `NNS{***REDACTED***}`. The check was implemented entirely in DWARF CFI expressions — a classic DWARF-virtualization / "small guy" obfuscation.

## Binary analysis

- `main` (0x400450) strips `NNS{***REDACTED***}` wrapper, copies the 32-byte inner to `0x4d0000..0x4d001f`, and zero-extends the first 2 bytes to `0x4d0020`.
- A recursive function 0x400618 runs to depth 256. At each depth `d`, it computes `r8[d] = (table1[d] + (input_u16 >> (d&7))) & 0x1f` (selects a jump-table case = call site) and `r9[d] = table2[d] ^ (input_u16 * 0x9e3779b97f4a7c15)`, pushes `r9` twice, then recurses.
- At i=256 it throws an `int` exception.
- The throw-frame CFI (PC 0x40078a) sets `rbx=[0x4d0000]`, `r12=[0x4d0008]`, `r13=[0x4d0010]`, `r14=[0x4d0018]`, `rcx=0` — loading the full 32-byte input into the four saved registers.
- During unwind, each call site's `DW_CFA_val_expression` transforms one of rbx/r12/r13/r14 using `rcx` (restored from the pushed r9). 256 transformations total.
- Final `(rbx, r12, r13, r14)` is stored to `0x404080` by the catch handler, then `memcmp`'d against the expected 32 bytes at `0x401dd0`.

## Inversion

Each val_expression falls into one of six invertible patterns:
1. `reg += const`
2. `reg *= const` (const odd → modular inverse)
3. `reg ^= rcx`
4. `reg += rcx * const`
5. `reg ^= rotl(other_reg, N)` (xor-with-rotation)
6. swap two regs

plus three LCG-loop variants: `n = (rcx & 3) + 1` iterations of `X = X*A + B`, inverted by `n` iterations of `X = (X - B) * A^{-1}`.

Brute-forced `input[0..1]` (65536 candidates) to fix the unwind path; for each, applied the inverse transformations to the expected output and checked the recovered `inner[0..1]` matched the guess.

## Flag

```
***REDACTED***
```

Solver: `scripts/invert2.py` (parsing CFI with pyelftools, DWARF expression evaluator, pattern-based inverter, brute-force over input[0..1]). Verified `Correct!` by the binary.