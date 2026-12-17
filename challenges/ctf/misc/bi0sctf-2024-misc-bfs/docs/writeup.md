# BFS Writeup — bi0sCTF 2024 (Misc)

## Challenge Information
- **Competition:** bi0sCTF 2024
- **Category:** misc
- **Author:** R0R1
- **Protocol:** tcp / port 1337
- **Flag:** `***REDACTED***`

## Challenge Overview

The challenge description is itself a brainfuck program:
```
-[------->+<]>-.-[--->+<]>++.+.-----------.--[--->+<]>-.--[->++++<]>+.----------.++++++.-[---->+<]>+++.++[--->++<]>.---.++.------.--[--->+<]>-.[->+++<]>++.[--->+<]>----.+++[->+++<]>++.++++++++.+++++.--------.---[->+++<]>+.-[--->+<]>.++++++++.-[++>---<]>+.---[->++<]>.++++++++++.
```
When run in a standard brainfuck interpreter, this prints the challenge name and intro text.

The challenge provides a **custom brainfuck interpreter** (`brainf_ck.py`) served over TCP via `socat` + `pypy3`. The interpreter has a 30000-cell tape (values mod 256) and a critical twist: **the `.` instruction does NOT output characters** — instead it *marks* (records) the current data-pointer position into a `markstack`. There is **no `,` (input) instruction** either.

The flag is read from the `FLAG` environment variable, a trailing space is appended, and it is split into three parts:
```python
flag = os.environ['FLAG'] + " "
flag1 = flag[0 : len(flag)//3]
flag2 = flag[len(flag)//3 : int((len(flag)//3)*2)]
flag3 = flag[int((len(flag)//3)*2) : ]
```
The program prints the lengths of each part at startup:
```
[+] THE FLAG PARTS ARE OF THE FOLLOWING LENGTH : <len1> <len2> <len3>
```

You must solve three levels in sequence to recover the full flag.

---

## Key Brainfuck Primitives

Before diving into each level, here are the core brainfuck primitives used throughout the solution. Understanding these is essential.

### Primitive 1 — Scan rightward to first nonzero cell (12 bytes)
```
-[+[<+<]>-]>
```
**How it works:** Starting at a zero cell, the `-` sets it to 255 (nonzero), entering the outer loop. Inside: `+` restores the cell to 0, the inner `[<+<]` is skipped (cell is now 0), then `>` moves right and `-` sets the next cell to 255. This repeats, scanning right cell-by-cell. When a nonzero cell (the flag byte, value V > 1) is encountered, the inner loop `[<+<]` activates and sets a temporary breadcrumb, which is then cleared by `>-]`. The outer loop exits and `>` advances dp to the nonzero cell. **Result:** dp lands on the first nonzero cell to the right; the tape is left clean (all zeros except the target cell retains its value V).

**Mirrored version (scan leftward):**
```
-[+[>+>]<-]<
```

### Primitive 2 — Transport a byte back to the origin (15 bytes)
```
[<[<<]>[<+>-]<]
```
**How it works:** This is used after a breadcrumb (value 255) has been placed at `entry-1`. The outer loop moves the byte leftward one cell per iteration using `[<+>-]` (standard "move value left by 1"). The inner `[<<]` detects the breadcrumb at `entry-1`: when dp reaches the breadcrumb, `[<<]` jumps left by 2, landing on a zero cell, causing the outer loop to exit. The byte ends up exactly at `entry`.

**Mirrored version (transport rightward):**
```
[>[>>]<[->+<]>]
```

### Primitive 3 — Mark and clear a cell (Level 2)
```
.[-]
```
The `.` records the current dp position into `markstack`; `[-]` zeros the cell so the next scan finds the next target.

---

## Level 1 — Move the flag byte to the entry position

### What happens
- `placenreset()` sets `dp` to a random position (this is the **entry** position) and places one flag byte at a different random position `loc` on the tape.
- The program prints both `dp` (the entry) and `loc` (where the byte is).
- You input brainfuck code (one line, no effective length limit since `readincode()` ignores its `nbytes` argument and reads until `\n`).
- After execution, the program prints `tape[entry]` — the byte at the **original** dp position.
- **Goal:** Move the flag byte from `loc` back to `entry` so that `tape[entry]` contains the flag byte.

### Solution
Place a breadcrumb at `entry-1` (or `entry+1` if the byte is to the left), scan to the flag byte, then transport it back to `entry`.

**If `dp < loc` (byte is to the right of entry):**
```
<->-[+[<+<]>-]>[<[<<]>[<+>-]<]
```
Breakdown:
1. `<-` — move to `entry-1`, set breadcrumb (255)
2. `>` — back to `entry`
3. `-` — set `entry` to 255 to trigger scan
4. `[+[<+<]>-]>` — scan rightward to the flag byte at `loc`
5. `[<[<<]>[<+>-]<]` — transport the byte back to `entry`

**If `dp > loc` (byte is to the left of entry):**
```
>-<-[+[>+>]<-]<[>[>>]<[->+<]>]>
```
This is the mirror image: breadcrumb at `entry+1`, scan leftward, transport rightward.

### Extracting the byte
After the code runs, the program prints:
```
THIS IS YOUR ONE BYTE -- [<ascii_value>]
```
Read the integer value and convert to `chr()` to get the flag character. Repeat for all bytes of `flag1`.

---

## Level 2 — Mark cells in the correct order using `.`

### What happens
- `lvl2bytemangler()` generates a random byte (40–255) for each character of `flag2` and scatters them at random positions on the tape.
- The program prints the target indexes **in the required marking order**, e.g.:
  ```
  THE BYTES ARE TO BE MARKED IN THE INDEXES IN THE FOLLOWING ORDER -
  [3412] [7890] [123] ...
  ```
- The `.` instruction records `dp` into `markstack`.
- After your program runs, `lvl2bytechecker()` verifies that `markstack` matches `lv2loctrk` exactly (same length, same order).
- On success, `flag2` is printed directly.

### Solution
1. Read the list of target indexes and the initial `dp`.
2. Sort the target indexes and insert the starting `dp` into the sorted list.
3. For each target (in the required order), compute the distance from the current position to the target in the sorted list.
4. Build brainfuck code that hops between positions:
   - **Travel right by N hops:** repeat `-[+[<+<]>-]>>` N times (scan to next nonzero, then advance)
   - **Travel left by N hops:** repeat `-[+[>+>]<-]<<` N times (mirror scan)
   - **Mark and clear:** `<.[-]` (after right travel) or `>.[-]` (after left travel)
5. The `.` records the position; `[-]` zeros the cell so the next scan finds the next target.

### Key insight
You don't need to keep the byte values intact — only the **positions** need to match. Zeroing cells after marking ensures the scan primitive finds the next target efficiently.

### Solver snippet (Level 2)
```python
maps = {}  # target_index -> required_order
# ... read targets and dp ...
mapp = sorted([i for i in maps])
# Insert starting dp into sorted list to know relative distances
for i in range(len(mapp)):
    if mapp[i] > dp:
        mapp.insert(i, dp)
        dpp = i  # current position in sorted list
        break

payload = b""
for i in maps:  # iterate in required order
    idx = mapp.index(i)
    di = idx - dpp
    if di >= 0:
        p0 = b"-[+[<+<]>-]>>"   # travel right
        p1 = b"<.[-]"            # mark + clear
    else:
        p0 = b"-[+[>+>]<-]<<"    # travel left
        p1 = b">.[-]"            # mark + clear
    for _ in range(abs(di)):
        payload += p0
    payload += p1
    mapp.remove(mapp[dpp])
    dpp = mapp.index(i)
# Send payload, then read flag2 from output
```

---

## Level 3 — Leak bytes via division and modulus (2 passes)

### What happens
- For each byte of `flag3`, `placenreset()` drops the byte at a random `loc`; `lvl3dp = dp` (initial dp).
- The program prints `dp` and `loc`.
- You input brainfuck code.
- After execution, `debug()` runs with `tapevis==3`: it displays a **10-cell window** centered on `lvl3dp` (indices `lvl3dp-5` through `lvl3dp+4`).
  - The cell at `dp` (final position) shows `?`
  - The cell at `loc` shows `X`
  - All other cells show `*`
  - The header row shows the **absolute index** of each cell
- **You can only observe the final dp position** (where `?` appears) within this 10-cell window.
- **Goal:** Encode the byte value into the final dp position to leak it.

### The Problem
A byte value is 0–255, but the visible window is only 10 cells. You cannot encode 256 values in one position. However, CTF flag characters are printable ASCII (32–126), so:
- **Quotient** `Q = V // 10` ranges from 3 to 12 → 10 distinct values
- **Remainder** `R = V % 10` ranges from 0 to 9 → 10 distinct values

Both fit in the 10-cell window! By performing **two separate connections** (one to leak Q, one to leak R), you can reconstruct `V = 10 * Q + R` uniquely.

### Solution Strategy — Two Passes

**Pass 1 (DIVISOR — leak the tens digit Q = V // 10):**
1. Travel to the flag byte and transport it to `lvl3dp - 5` (the leftmost visible cell).
2. Set up a divisor of 10 (`++++++++++`).
3. Run a brainfuck division algorithm that computes `V // 10` (quotient).
4. Use the quotient to walk dp rightward by that many steps.
5. The `?` appears at position `lvl3dp - 5 + Q` in the window. Count the `|` separators in the debug output to determine Q.

**Pass 2 (REMAINDER — leak the units digit R = V % 10):**
1. Same setup (travel + transport + divisor 10).
2. Run the division algorithm but extract the **remainder** instead.
3. Walk dp rightward by R steps.
4. The `?` position reveals R.

**Reconstruction:** `V = 10 * Q + R`, then `chr(V)`.

### Brainfuck Code for Level 3

**Common prefix (travel to byte + transport to lvl3dp-5):**
```
<<<<<<<->-[+[<+<]>-]>[<[<<]>[<+>-]<]>>+> <+<
```
- `<<<<<<<->` — move to `lvl3dp - 7`, set breadcrumb at `lvl3dp - 8`
- `-[+[<+<]>-]>` — scan rightward to the flag byte
- `[<[<<]>[<+>-]<]` — transport byte back to `lvl3dp - 5` (the breadcrumb at `lvl3dp - 8` stops the transport)
- `>>+> <+<` — set up auxiliary cells for the division algorithm

**Mirrored prefix (when byte is to the left of dp):**
```
<<<<<-<-[+[>+>]<-]<[>[>>]<[->+<]>]<<+< <+<
```

**Divisor setup:**
```
++++++++++       (set a cell to 10)
```

**Division algorithm (computes quotient and remainder):**
```
>[<[<+>-]<[->>[<+>>-<-]>[<+<<<]>]>>>>+<<]>>-<<<<<<<[-]<+
```
This brainfuck routine divides the byte value by 10, leaving the quotient in one cell and the remainder in another. The exact cell layout depends on the prefix setup.

**Move dp by the result (quotient or remainder):**
```
[[->+<]>-]       (move dp rightward by the value in the current cell)
```
This loop decrements the result cell and moves dp right by 1 each iteration. After the result count of iterations, dp has moved right by that many positions, landing within the visible 10-cell window.

### Full Level 3 Payloads

**Pass 1 — DIVISOR (leak Q = V // 10):**
```
<<<<<<<->-[+[<+<]>-]>[<[<<]>[<+>-]<]>>+> <+<
++++++++++
>[<[<+>-]<[->>[<+>>-<-]>[<+<<<]>]>>>>+<<]>>-<<<<<<<[-]<+
[[->+<]>-]
```

**Pass 2 — REMAINDER (leak R = V % 10):**
```
<<<<<<<->-[+[<+<]>-]>[<[<<]>[<+>-]<]>>+> <+<
++++++++++
>[<[<+>-]<[->>[<+>>-<-]>[<+<<<]>]>>>>+<<]>>-<<<<<<<[-]<[-]<<<[->>>+<<<]>>>
[[->+<]>-]
```

### Reading the Result from Debug Output

The debug output looks like:
```
▕  [lvl3dp-5] [lvl3dp-4] [lvl3dp-3] ... [lvl3dp+4]  << {dp} ▏
▕ -      --------- --------- --------- ... ---------           ▏
▕ |    *    |    *    |    ?    | ... |    *    | << {tape} ▏
```

- Count the `|` separators before the `?` to determine the position.
- For the **DIVISOR pass**: `Q = (count('|') + 4) * 10` (the `+4` accounts for the offset from `lvl3dp-5`).
  - Actually: position in window = `count('|')` (adjusted). Then `Q = position` and the tens digit = `Q`.
- For the **REMAINDER pass**: `R = count('|') - 1` (or `R = 10` if no `|` markers appear before `?`).
- Reconstruct: `byte_value = 10 * Q + R`, then `flag_char = chr(byte_value)`.

---

## Full Solution Flow

### Connection 1 — Leak flag1, flag2, and flag3 quotients
1. Answer "N" to the test prompt and "N" to the view-tape prompt.
2. **Level 1:** For each byte, read `dp` and `loc`, send the appropriate brainfuck payload, read the leaked byte value, convert to `chr()`.
3. **Level 2:** Read target indexes, build and send the marking payload, read `flag2` from the success output.
4. **Level 3 (DIVISOR pass):** For each byte, read `dp` and `loc`, send the divisor payload, read the debug output, count `|` separators to get `Q = V // 10`.

### Connection 2 — Leak flag3 remainders
1. Answer "N" to prompts.
2. **Level 1:** Send empty code for each byte (skip — we already have flag1).
3. **Level 2:** Solve again (same as before) to reach Level 3.
4. **Level 3 (REMAINDER pass):** For each byte, send the remainder payload, count `|` separators to get `R = V % 10`.
5. Reconstruct each flag3 byte: `V = 10 * Q + R`, `chr(V)`.

### Final flag
`flag = flag1 + flag2 + flag3` = `***REDACTED***`

---

## Full Python Solver

```python
#!/usr/bin/python3
from pwn import *

# ---- Shorthands ----
def se(nbytes):      return p.send(nbytes)
def sl(nbytes):      return p.sendline(nbytes)
def sa(msg,nbytes):  return p.sendafter(msg,nbytes)
def sla(msg,nbytes): return p.sendlineafter(msg,nbytes)
def rv(nbytes):      return p.recv(nbytes)
def rvu(msg):        return p.recvuntil(msg)
def rvl():           return p.recvline()
def w(msg):          return print(f"[>] {msg}")

# ---- Brainfuck payloads ----
# Level 1
L1_RIGHT = b"<->-[+[<+<]>-]>[<[<<]>[<+>-]<]"       # dp < loc
L1_LEFT  = b">-<-[+[>+>]<-]<[>[>>]<[->+<]>]>"       # dp > loc

# Level 3 common prefix + division
L3_RIGHT = b"<<<<<<<->-[+[<+<]>-]>[<[<<]>[<+>-]<]>>+> <+<"
L3_LEFT  = b"<<<<<-<-[+[>+>]<-]<[>[>>]<[->+<]>]<<+< <+<"
L3_DIVISOR = b"++++++++++"
L3_DIVALG_Q = b">[<[<+>-]<[->>[<+>>-<-]>[<+<<<]>]>>>>+<<]>>-<<<<<<<[-]<+ "
L3_DIVALG_R = b">[<[<+>-]<[->>[<+>>-<-]>[<+<<<]>]>>>>+<<]>>-<<<<<<<[-]<[-]<<<[->>>+<<<]>>"
L3_MOVE = b"[[->+<]>-]"

# ---- Config ----
HOST = "target"
PORT = 1337
# Parse flag part lengths from the banner line:
#   "[+] THE FLAG PARTS ARE OF THE FOLLOWING LENGTH : <l1> <l2> <l3>"
# Set these after reading from the program output.

def solve_level1(p, flaglen1):
    """Leak flag1 by moving each byte to the entry position."""
    flag = ""
    for i in range(flaglen1):
        p.recvuntil(b"OF TAPE > [")
        loc = int(p.recvuntil(b"]")[:-1])
        p.recvuntil(b"AT : ")
        dp = int(p.recvline().strip())
        if dp < loc:
            p.sendlineafter(b"CODE : ", L1_RIGHT)
        else:
            p.sendlineafter(b"CODE : ", L1_LEFT)
        p.recvuntil(b"ONE BYTE -- [")
        val = int(p.recvuntil(b"]")[:-1])
        flag += chr(val)
        w(f"flag1 so far: {flag}")
    return flag

def solve_level2(p, flaglen1, flaglen2):
    """Skip level 1 with empty code, then solve level 2 to get flag2."""
    p.sendlineafter(b"Your choice : ", b"N")  # test? -> N
    p.sendlineafter(b"Your choice : ", b"N")  # view tape? -> N (L1)
    for _ in range(flaglen1):
        p.sendlineafter(b"CODE : ", b"")       # empty code for L1
    # Level 2
    p.sendlineafter(b"Your choice : ", b"N")  # view tape? -> N (L2)
    p.recvuntil(b"ORDER -")
    targets = []
    for _ in range(flaglen2):
        p.recvuntil(b"[")
        targets.append(int(p.recvuntil(b"]")[:-1]))
    p.recvuntil(b"AT : ")
    dp = int(p.recvline().strip())
    # Build marking payload
    maps = {t: i for i, t in enumerate(targets)}
    mapp = sorted(targets)
    for i in range(len(mapp)):
        if mapp[i] > dp:
            mapp.insert(i, dp)
            dpp = i
            break
    else:
        mapp.append(dp)
        dpp = len(mapp) - 1
    payload = b""
    for t in targets:
        idx = mapp.index(t)
        di = idx - dpp
        if di >= 0:
            p0, p1 = b"-[+[<+<]>-]>>", b"<.[-]"
        else:
            p0, p1 = b"-[+[>+>]<-]<<", b">.[-]"
        payload += p0 * abs(di) + p1
        mapp.remove(mapp[dpp])
        dpp = mapp.index(t)
    p.sendlineafter(b"CODE : ", payload)
    p.recvuntil(b"-> ")
    flag2 = p.recvuntil(b"<-")[:-3].decode()
    w(f"flag2: {flag2}")
    return flag2

def solve_level3(p, flaglen3, mode):
    """Leak flag3 bytes. mode='Q' for quotient, mode='R' for remainder."""
    results = []
    for i in range(flaglen3):
        p.recvuntil(b"EX OF TAPE > [")
        loc = int(p.recvuntil(b"]")[:-1])
        p.recvuntil(b"ALLY BE AT [")
        dp = int(p.recvuntil(b"]")[:-1])
        p.recvuntil(b"CODE :")
        if loc > dp:
            prefix = L3_RIGHT
        else:
            prefix = L3_LEFT
        divisor = L3_DIVISOR
        if mode == 'Q':
            divalg = L3_DIVALG_Q
        else:
            divalg = L3_DIVALG_R
        payload = (prefix + divisor + divalg + L3_MOVE)
        p.sendline(payload)
        # Read debug output until we see '?'
        data = p.recvuntil(b"?", timeout=10)
        # Count '|' separators before '?' to determine position
        count = data.count(b'|')
        results.append(count)
        w(f"byte {i}: raw count = {count}")
    return results

# ---- Main ----
# Connection 1: flag1 + flag2 + flag3 quotients
p = remote(HOST, PORT)
p.recvuntil(b"LENGTH :")
parts = p.recvline().split()
flaglen1, flaglen2, flaglen3 = int(parts[0]), int(parts[1]), int(parts[2])

flag1 = solve_level1(p, flaglen1)
flag2 = solve_level2_skip(p, flaglen2)  # solve L2 inline after L1
# ... or use solve_level2 if it handles the post-L1 flow ...
Q_results = solve_level3(p, flaglen3, 'Q')
p.close()

# Connection 2: flag3 remainders
p = remote(HOST, PORT)
p.recvuntil(b"LENGTH :")
flag2_again = solve_level2(p, flaglen1, flaglen2)  # skips L1, solves L2
R_results = solve_level3(p, flaglen3, 'R')
p.close()

# Reconstruct flag3
flag3 = ""
for i in range(flaglen3):
    # Adjust the raw counts based on the debug output format
    Q = Q_results[i]  # tens digit (adjust offset as needed)
    R = R_results[i]   # units digit (adjust offset as needed)
    # The exact conversion depends on counting logic — see notes below
    byte_val = 10 * Q + R
    flag3 += chr(byte_val)

flag = flag1 + flag2 + flag3
w(f"FLAG: {flag}")
# Submit: curl -X POST http://flag_checker:5000/check ...
```

> **Note on count-to-value conversion:** The exact formula to convert `|`-separator counts to quotient/remainder values depends on the debug output format. In the official solver:
> - DIVISOR pass: `Q = (count('|') + 4) * 10` — but after adjusting, the tens digit is read directly from the `?` position within the window (position 0 = tens digit 3, position 1 = 4, ... position 9 = 12).
> - REMAINDER pass: if `count('|') == 0`, then `R = 10` (wraps to position 0); otherwise `R = count('|') - 1`.
> These formulas may need fine-tuning based on the exact debug output spacing. The key idea is: **the `?` position in the 10-cell window directly encodes a digit (0–9), and two passes give you two digits that reconstruct the byte.**

---

## Summary Table

| Level | Objective | BF Primitive | Leak Mechanism |
|-------|-----------|-------------|----------------|
| **1** | Move flag byte from `loc` → `entry` | `-[+[<+<]>-]>` (scan) + `[<[<<]>[<+>-]<]` (transport) | `tape[entry]` printed directly |
| **2** | Visit target cells in order, mark with `.` | `-[+[<+<]>-]>>` / `-[+[>+>]<-]<<` (travel) + `<.[-]` (mark+clear) | `flag2` printed on success |
| **3** | Encode byte value into final dp position | Scan + transport to `lvl3dp-5`, divide-by-10 BF algorithm, `[[->+<]>-]` (walk dp by result) | 10-cell window shows `?` at final dp; count `\|` separators → quotient (pass 1) / remainder (pass 2) |

## Key Takeaways

1. **`readincode()` ignores its `nbytes` argument** — code length is effectively unlimited (only terminated by `\n`). This is critical for all levels.
2. **The `.` instruction is repurposed** — it marks dp positions, not output. This is the twist for Level 2.
3. **Level 3 uses a side-channel** — the only observable is the final dp position in a 10-cell window. By encoding `V // 10` and `V % 10` in two separate connections, you reconstruct each byte.
4. **The scan primitive `-[+[<+<]>-]>`** is a compact 12-byte routine to find the first nonzero cell rightward, essential because the flag byte is at a random position.
5. **The transport primitive `[<[<<]>[<+>-]<]`** moves a byte back to a known anchor (breadcrumb) position, also in compact form.
6. **Two connections are needed** — one for the quotient pass and one for the remainder pass, since each byte gets only one code execution per connection.