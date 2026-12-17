# po1337nomial-revenge Writeup

## Challenge Overview

**Competition:** L3AK CTF 2026  
**Category:** Crypto  
**Points:** 165 (23 solves)  
**Connection:** `ncat --ssl po1337nomial-revenge.instances.ctf.l3ak.team 1337` (or `nc target 1337` locally)

This is the "revenge" version of **po1337nomial** from Crew CTF 2025 (writeup:
<https://7rocky.github.io/en/ctf/other/crewctf/po1337nomial/>). The server
generates 1337 consecutive 32-bit Mersenne Twister (MT19937) outputs, shuffles
them, and asks you to predict a future `randbytes(1337)`.

### Server source code

```python
#!/usr/bin/env python3
from os import getenv
from random import getrandbits, randbytes, randrange, shuffle

FLAG = getenv('FLAG', 'L3AK{***REDACTED***}')

a = [getrandbits(32) for _ in range(1337)]
options = {'1': 'Get coefficients', '2': 'Evaluate', '3': 'Unlock flag'}

while options:
    option = input(''.join(f'\n{k}. {v}' for k, v in options.items()) + '\n> ')

    if option not in options:
        break

    options.pop(option)

    if option == '1':
        shuffle(s := a.copy())
        print('s:', s)

    if option == '2':
        x = int(input('x: '))
        a[randrange(0, 1337)] = 1337
        print('y:', 'REDACTED')       # <-- THE REVENGE TWIST

    if option == '3':
        if input('k: ') == randbytes(1337).hex():
            print(FLAG)
```

### The Revenge Twist

In the **original** Crew CTF 2025 challenge, option 2 printed the actual
polynomial evaluation:

```python
print('y:', sum(a_i * x ** i for i, a_i in enumerate(a)))
```

The original solution used this `y` value (together with the shuffled
coefficients) to recover the **original order** of `a` via backtracking
(modulo arithmetic on the polynomial). Once the original order was known, the
first 624 values were fed to `randcrack` to clone the MT state, and future
`randbytes` was predicted.

In the **revenge** version, the output is replaced with the literal string
`'REDACTED'`. You **only** get the shuffled coefficients — order destroyed,
values intact. The polynomial-evaluation oracle is gone. A completely different
technique is needed to recover the original order.

---

## MT19937 Background

Python's `random` module is backed by the **Mersenne Twister** (MT19937). Key
facts:

| Property | Value |
|---|---|
| State size | 624 × 32-bit words |
| Period | 2^19937 − 1 |
| Tempering | Invertible XOR/shift on each output |
| State refresh ("twist") | Every 624 outputs |

### Tempering (forward)

Each raw state word `s` is transformed before output:

```
y  = s
y ^= (y >> 11)
y ^= (y <<  7) & 0x9D2C5680
y ^= (y << 15) & 0xEFC60000
y ^= (y >> 18)
output = y & 0xFFFFFFFF
```

### Untempering (inverse)

Since tempering is a sequence of XOR/shift operations, it is fully invertible.
Given an output `y`, we recover the raw state word `s`:

```python
def untemper(y):
    y &= 0xFFFFFFFF
    # Undo: y ^= (y >> 18)        — 1 iteration (18*2 = 36 > 32)
    y ^= (y >> 18)
    # Undo: y ^= (y << 15) & M3   — 2 iterations
    t = y
    for _ in range(2):
        t = (y ^ ((t << 15) & 0xEFC60000)) & 0xFFFFFFFF
    y = t
    # Undo: y ^= (y << 7) & M2    — 4 iterations
    t = y
    for _ in range(4):
        t = (y ^ ((t << 7) & 0x9D2C5680)) & 0xFFFFFFFF
    y = t
    # Undo: y ^= (y >> 11)        — 2 iterations
    t = y
    for _ in range(2):
        t = (y ^ (t >> 11)) & 0xFFFFFFFF
    y = t
    return y
```

### Twist recurrence (state refresh)

When all 624 words have been output, the state is refreshed via the **twist**:

```
for i in range(624):
    y = (state[i] & 0x80000000) | (state[(i+1) % 624] & 0x7FFFFFFF)
    state[i] = state[(i + 397) % 624] ^ (y >> 1)
    if y & 1:
        state[i] ^= 0x9908B0DF
```

Define the **twist function** `f(a, b)` that captures the per-element
transformation:

```python
UPPER_MASK = 0x80000000
LOWER_MASK = 0x7FFFFFFF
MATRIX_A   = 0x9908B0DF

def twist_func(a, b):
    y = (a & UPPER_MASK) | (b & LOWER_MASK)
    result = y >> 1
    if y & 1:
        result ^= MATRIX_A
    return result
```

Then the twist recurrence is:

```
state_new[i] = state_old[(i + 397) % 624]  XOR  twist_func(state_old[i], state_old[(i+1) % 624])
```

### Output sequence layout

The 1337 outputs `x[0], x[1], …, x[1336]` span **three** state blocks:

| Block | Outputs | State |
|---|---|---|
| S0 | x[0] … x[623] | initial state |
| S1 | x[624] … x[1247] | S1 = twist(S0) |
| S2 | x[1248] … x[1336] | S2 = twist(S1) (only 89 values) |

The critical structural relation connecting consecutive blocks:

```
x[i + 624] = x[(i + 397) % 624]  XOR  twist_func(x[i], x[(i + 1) % 624])
```

This holds for `i = 0 … 623` (S0→S1) and for `i = 0 … 88` with the S1/S2
indices (S1→S2), giving **713 twist relations** total.

---

## The Core Problem

We receive `s` — a **shuffled** permutation of `a = [x[0], …, x[1336]]`.

- We know the **set** of 1337 values (after untempering: the raw state words).
- We do **not** know the **order** (the shuffle destroyed it).
- We cannot use `y` (it is `REDACTED`).

To clone the MT, we need 624 **consecutive, ordered** state words. So the
problem reduces to:

> **Recover the original chronological order of 1337 shuffled MT19937 outputs,
> using only the internal structure of the twist recurrence.**

---

## Solution Overview

1. **Connect** and choose option 1 → receive shuffled coefficients `s`.
2. **Untemper** all 1337 values to get raw state words.
3. **Find twist relations** — for each pair `(u, v)`, compute
   `twist_func(u, v)` and search for pairs `(w, d)` with `w ⊕ d = twist_func(u, v)`.
4. **Build two graphs** — a *template* graph over known positions `0…1336`
   (using the twist recurrence structure) and an *observed* graph over the
   shuffled indices (using the found relations).
5. **Run iterative color refinement** (1-WL) on both graphs. The unusual
   offsets (396, 623, with difference 227) create enough asymmetry that all
   1337 nodes get a unique color after ~287 rounds. Match equal colors to
   recover the chronological order.
6. **Clone the MT state** from the first 624 ordered words; verify with the
   remaining 713.
7. **Replay `shuffle()`** on the clone (consuming the same rejection-sampled
   randomness as the server), then predict `randbytes(1337).hex()`.
8. **Submit** via option 3.

---

## Step-by-Step Solution

### Step 1: Get the shuffled coefficients

```python
from pwn import remote
from ast import literal_eval

io = remote('target', 1337)

# Choose option 1: Get coefficients
io.sendlineafter(b'> ', b'1')
io.recvuntil(b's: ')
s = literal_eval(io.recvline().decode())   # list of 1337 ints
n = 1337
```

> **Strategy note:** Skip option 2 entirely (it gives no useful information —
> `y` is `REDACTED`). Use option 1 then option 3 directly.

### Step 2: Untemper all values

```python
untempered = [untemper(v) for v in s]   # raw MT19937 state words
```

Each `untempered[i]` is a raw state word, but we don't know its original
position in the output sequence.

### Step 3: Find twist relations

The twist recurrence gives us, for each pair of **consecutive** outputs
`(x[i], x[(i+1)%624])`, a relation:

```
x[(i+397)%624]  XOR  x[i+624]  =  twist_func(x[i], x[(i+1)%624])
```

We **don't** know which values are consecutive, but we can search for
relations: for every ordered pair `(u, v)` from the 1337 values, compute
`t = twist_func(u, v)` and look for pairs `(w, d)` in the set where
`w ⊕ d = t`.

Since the values are random 32-bit numbers, accidental XOR collisions are
extremely rare (~1337² / 2³² ≈ 0.0004 per target). Only the **correct** pairs
(i.e., truly consecutive values) will have matches.

```python
# Precompute: for each XOR value, which pairs produce it?
xor_map = {}   # xor_val -> list of (idx_a, idx_b)
for i in range(n):
    for j in range(i + 1, n):
        xv = untempered[i] ^ untempered[j]
        xor_map.setdefault(xv, []).append((i, j))

# For each ordered pair (u, v), look for matching (w, d)
relations = []   # list of (u_idx, v_idx, w_idx, d_idx)
for i in range(n):
    for j in range(n):
        if i == j:
            continue
        t = twist_func(untempered[i], untempered[j])
        if t in xor_map:
            for (a_idx, b_idx) in xor_map[t]:
                # (u, v) is the twist pair; {w, d} is the XOR pair
                relations.append((i, j, a_idx, b_idx))

# Filter: keep only relations where all 4 indices are distinct
relations = [(u, v, w, d) for u, v, w, d in relations
             if len({u, v, w, d}) == 4]
```

Expected output: **~713 correct relations** (624 from S0→S1 + 89 from S1→S2),
plus a handful of accidental collisions (filtered by consistency checks).

**Consistency checks:**
- All 1337 values should be unique (no duplicate MT outputs).
- The number of relations should be close to 713.
- If checks fail, reconnect and try again.

### Step 4: Build template and observed graphs

**Template graph** — built over known positions `0…1336`, using the twist
recurrence. For each twist index `i`, four positions are connected:
`i`, `(i+1)%624`, `(i+397)%624`, and `i+624` (or `1248+j` for S1→S2).

```python
N = 624
M = 397
template_nodes = list(range(n))
template_edges = []

def add_relation_edges(edges, a, b, c, d):
    """Connect all 6 pairs within a 4-node twist relation."""
    for u, v in [(a,b),(a,c),(a,d),(b,c),(b,d),(c,d)]:
        edges.append((u, v))

# S0 -> S1 relations
for i in range(N):
    a = i
    b = (i + 1) % N
    c = (i + M) % N
    d = N + i
    if d < n:
        add_relation_edges(template_edges, a, b, c, d)

# S1 -> S2 relations (only 89)
for j in range(n - 2 * N):   # 0..88
    a = N + j
    b = N + (j + 1) % N
    c = N + (j + M) % N
    d = 2 * N + j
    if d < n:
        add_relation_edges(template_edges, a, b, c, d)
```

**Observed graph** — built over shuffled indices, using the found relations:

```python
observed_nodes = list(range(n))
observed_edges = []

for u_idx, v_idx, w_idx, d_idx in relations:
    add_relation_edges(observed_edges, u_idx, v_idx, w_idx, d_idx)
```

### Step 5: Iterative color refinement (1-WL)

The template and observed graphs are **isomorphic** — same structure,
different node labels. We run the 1-dimensional Weisfeiler-Leman (1-WL) color
refinement algorithm on both. After enough rounds, each node gets a unique
color, and matching colors between the two graphs recovers the mapping.

```python
from collections import defaultdict

def color_refinement(nodes, edges):
    """1-WL color refinement. Returns dict: node -> color (int)."""
    # Build adjacency list
    adj = defaultdict(list)
    for u, v in edges:
        adj[u].append(v)
        adj[v].append(u)

    # Initialize: all nodes same color
    color = {n: 0 for n in nodes}

    while True:
        # Compute new color from own color + sorted neighbor colors
        sig_map = {}
        next_color = 0
        new_color = {}

        for node in nodes:
            nbr_colors = tuple(sorted(color[nbr] for nbr in adj[node]))
            sig = (color[node], nbr_colors)
            if sig not in sig_map:
                sig_map[sig] = next_color
                next_color += 1
            new_color[node] = sig_map[sig]

        if new_color == color:
            break   # converged
        color = new_color

        # Early exit if all colors unique
        if len(set(color.values())) == len(nodes):
            break

    return color

template_colors = color_refinement(template_nodes, template_edges)
observed_colors = color_refinement(observed_nodes, observed_edges)
```

**Why it works:** The twist offsets 396 and 623 (difference 227), combined with
the modular wrapping at 624, inject enough structural asymmetry that the
1-WL algorithm distinguishes all 1337 nodes within ~287 rounds. Each node's
"neighborhood signature" at a sufficient depth is unique.

**Matching:**

```python
# Build reverse maps: color -> node
template_by_color = {}
for pos, col in template_colors.items():
    template_by_color[col] = pos

observed_by_color = {}
for idx, col in observed_colors.items():
    observed_by_color[col] = idx

# mapping: original_position -> shuffled_index
mapping = {}
for col, pos in template_by_color.items():
    if col in observed_by_color:
        mapping[pos] = observed_by_color[col]

assert len(mapping) == n, f"Only matched {len(mapping)}/{n} nodes — try again"

# Reconstruct original order
a_original = [s[mapping[pos]] for pos in range(n)]
a_untempered = [untempered[mapping[pos]] for pos in range(n)]
```

### Step 6: Clone the MT state

The first 624 untempered values (in original order) are a full MT19937 state
block. We set the state with **index = 624** so the next output triggers a
twist and produces `x[624]`:

```python
import random

state_words = [a_untempered[i] for i in range(N)]   # first 624 raw words
# Python's setstate format: (version, (624 words + index), gauss_next)
random.setstate((3, (*state_words, N), None))

# Verify: generate the remaining 713 outputs and check they match
for i in range(n - N):   # 713 values
    expected = a_original[N + i]          # tempered output
    got = random.getrandbits(32)           # should match
    assert got == expected, f"Mismatch at position {N+i}: state recovery failed"
```

If verification passes, the clone is now at the exact state the server was in
**after** generating `a` (i.e., state = S2, index = 89).

### Step 7: Replay shuffle and predict randbytes

The server's sequence of `random` calls after generating `a`:

1. `shuffle(a.copy())` — option 1 (Fisher-Yates with rejection sampling)
2. `randbytes(1337)` — option 3

We **replay** the high-level `shuffle()` call on our clone (rather than
counting individual `getrandbits`/`randbelow` calls) so the clone consumes
**exactly** the same rejection-sampled randomness:

```python
# Replay the shuffle (list contents don't matter — only length affects MT usage)
dummy = list(range(n))
random.shuffle(dummy)

# Now the clone's state matches the server's state exactly
prediction = random.randbytes(n).hex()
```

> **Important:** Do NOT try to manually count PRNG calls inside `shuffle()`.
> Python 3.11's `_randbelow_with_getrandbits` uses rejection sampling
> (`getrandbits(k)` where `k = n.bit_length()`, retrying while
> `r >= n`). The number of retries varies, so simply replaying
> `shuffle()` on a same-length list is the correct approach.

### Step 8: Submit the prediction

```python
# Choose option 3: Unlock flag
io.sendlineafter(b'> ', b'3')
io.sendlineafter(b'k: ', prediction.encode())

# Receive the flag
flag_line = io.recvline().decode().strip()
print(flag_line)
io.close()
```

---

## Full Solve Script

```python
#!/usr/bin/env python3
"""
Solve po1337nomial-revenge (L3AK CTF 2026).

Recover the original order of 1337 shuffled MT19937 outputs using the twist
recurrence + graph color refinement, then clone the generator and predict
randbytes(1337).

Based on the approach described in:
  https://cybersecurityelite.com/ctf-writeups/l3akctf-2026-crypto-writeup/
Original challenge writeup:
  https://7rocky.github.io/en/ctf/other/crewctf/po1337nomial/
"""
import random
import sys
from ast import literal_eval
from collections import defaultdict

from pwn import remote

# ── MT19937 constants ──────────────────────────────────────────────
N          = 624
M          = 397
MATRIX_A   = 0x9908B0DF
UPPER_MASK = 0x80000000
LOWER_MASK = 0x7FFFFFFF

def untemper(y):
    """Invert MT19937 tempering to recover the raw state word."""
    y &= 0xFFFFFFFF
    y ^= (y >> 18)                                    # undo >> 18
    t = y
    for _ in range(2):
        t = (y ^ ((t << 15) & 0xEFC60000)) & 0xFFFFFFFF
    y = t                                             # undo << 15
    t = y
    for _ in range(4):
        t = (y ^ ((t << 7) & 0x9D2C5680)) & 0xFFFFFFFF
    y = t                                             # undo << 7
    t = y
    for _ in range(2):
        t = (y ^ (t >> 11)) & 0xFFFFFFFF
    y = t                                             # undo >> 11
    return y

def twist_func(a, b):
    """The per-element twist transformation f(a, b)."""
    y = (a & UPPER_MASK) | (b & LOWER_MASK)
    result = y >> 1
    if y & 1:
        result ^= MATRIX_A
    return result

# ── Graph helpers ─────────────────────────────────────────────────
def add_relation_edges(edges, a, b, c, d):
    for u, v in [(a,b),(a,c),(a,d),(b,c),(b,d),(c,d)]:
        edges.append((u, v))

def color_refinement(nodes, edges):
    """1-WL iterative color refinement."""
    adj = defaultdict(list)
    for u, v in edges:
        adj[u].append(v)
        adj[v].append(u)
    color = {n: 0 for n in nodes}
    while True:
        sig_map = {}
        next_c = 0
        new_color = {}
        for node in nodes:
            nbr = tuple(sorted(color[x] for x in adj[node]))
            sig = (color[node], nbr)
            if sig not in sig_map:
                sig_map[sig] = next_c
                next_c += 1
            new_color[node] = sig_map[sig]
        if new_color == color:
            break
        color = new_color
        if len(set(color.values())) == len(nodes):
            break
    return color

# ── Main ──────────────────────────────────────────────────────────
def solve(host, port):
    n = 1337
    io = remote(host, port)

    # 1. Get shuffled coefficients
    io.sendlineafter(b'> ', b'1')
    io.recvuntil(b's: ')
    s = literal_eval(io.recvline().decode())

    # 2. Untemper
    unt = [untemper(v) for v in s]

    # 3. Find twist relations
    #    Precompute XOR lookup table
    xor_map = {}
    for i in range(n):
        for j in range(i + 1, n):
            xv = unt[i] ^ unt[j]
            xor_map.setdefault(xv, []).append((i, j))

    relations = []
    for i in range(n):
        for j in range(n):
            if i == j:
                continue
            t = twist_func(unt[i], unt[j])
            if t in xor_map:
                for (a, b) in xor_map[t]:
                    if len({i, j, a, b}) == 4:
                        relations.append((i, j, a, b))

    print(f"[*] Found {len(relations)} twist relations")

    # 4. Build template + observed graphs
    tpl_edges = []
    for i in range(N):
        d = N + i
        if d < n:
            add_relation_edges(tpl_edges, i, (i+1)%N, (i+M)%N, d)
    for j in range(n - 2*N):
        d = 2*N + j
        if d < n:
            add_relation_edges(tpl_edges, N+j, N+(j+1)%N, N+(j+M)%N, d)

    obs_edges = []
    for u, v, w, d in relations:
        add_relation_edges(obs_edges, u, v, w, d)

    # 5. Color refinement
    tpl_c = color_refinement(list(range(n)), tpl_edges)
    obs_c = color_refinement(list(range(n)), obs_edges)

    tpl_by = {}
    for pos, c in tpl_c.items():
        tpl_by[c] = pos
    obs_by = {}
    for idx, c in obs_c.items():
        obs_by[c] = idx

    mapping = {}
    for c, pos in tpl_by.items():
        if c in obs_by:
            mapping[pos] = obs_by[c]

    assert len(mapping) == n, f"Matched {len(mapping)}/{n}"
    print("[+] Recovered original order via color refinement")

    # 6. Clone MT state
    state_words = [unt[mapping[i]] for i in range(N)]
    random.setstate((3, (*state_words, N), None))

    # Verify
    for i in range(n - N):
        assert random.getrandbits(32) == s[mapping[N + i]]
    print("[+] MT state verified (713 outputs match)")

    # 7. Replay shuffle + predict randbytes
    random.shuffle(list(range(n)))          # replay server's shuffle
    prediction = random.randbytes(n).hex()
    print("[+] Predicted randbytes(1337)")

    # 8. Submit
    io.sendlineafter(b'> ', b'3')
    io.sendlineafter(b'k: ', prediction.encode())
    flag = io.recvline().decode().strip()
    print(f"[+] {flag}")
    io.close()
    return flag

if __name__ == '__main__':
    host = sys.argv[1] if len(sys.argv) > 1 else 'target'
    port = int(sys.argv[2]) if len(sys.argv) > 2 else 1337
    solve(host, port)
```

---

## Key Techniques Summary

| Step | Technique | Why it works |
|---|---|---|
| Untemper | Invert MT19937 tempering | Tempering is XOR/shift — fully reversible |
| Find relations | XOR pair search | `w ⊕ d = twist_func(u, v)` — random 32-bit values make collisions rare |
| Recover order | 1-WL color refinement | Template & observed graphs are isomorphic; twist offsets (396/623, diff 227) give enough asymmetry for unique colors |
| Clone MT | `setstate` with 624 raw words + index 624 | First 624 outputs = initial state block; index 624 triggers twist on next call |
| Replay shuffle | Call `shuffle()` on clone | Consumes exactly the same rejection-sampled randomness — no manual PRNG call counting |
| Predict | `randbytes(1337).hex()` | Cloned generator produces identical future outputs |

## Why the Original Approach Fails

The original po1337nomial solution (Crew CTF 2025) used `y = P(x)` (the
polynomial evaluation at a chosen `x`) together with the shuffled coefficients
to recover the original order via **backtracking** — testing all coefficient
assignments consistent with `y mod x` at each position.

In the revenge version, `y` is `REDACTED`, so there is no polynomial oracle.
The twist recurrence provides an **alternative structural constraint** that
replaces `y`: the fixed relationship `x[i+624] = x[(i+397)%624] ⊕ f(x[i],
x[(i+1)%624])` turns the shuffled leak into a **graph isomorphism problem**
solvable by color refinement, with no seed brute force required.

## Practical Considerations

- **Python version:** The server runs Python 3.11 (`python:3.11-slim`). The
  `shuffle` and `getrandbits` implementations are consistent across CPython
  versions, so the clone behaves identically.
- **Duplicate values:** With 1337 random 32-bit values, the probability of a
  duplicate is ~1337²/2³³ ≈ 0.0002. If duplicates occur, the graph may not
  distinguish all nodes — simply reconnect.
- **Accidental XOR collisions:** ~0.0004 probability per relation. Filter by
  requiring exactly 4 distinct indices and consistency checks.
- **Color refinement rounds:** ~287 iterations for all 1337 nodes to get
  unique colors. In Python, this takes a few minutes.
- **Option ordering:** Use option 1 → option 3 (skip option 2, since `y` is
  `REDACTED` and it only consumes an extra `randrange` call). After option 1,
  the server waits for the next input; send `3` to trigger `randbytes`.

## Flag

```
***REDACTED***
```

## References

- Original po1337nomial writeup (Crew CTF 2025):
  <https://7rocky.github.io/en/ctf/other/crewctf/po1337nomial/>
- Original solve script:
  <https://github.com/7Rocky/CTF-scripts/blob/main/CrewCTF/po1337nomial/solve.py>
- L3AK CTF 2026 crypto writeup (po1337nomial-revenge):
  <https://cybersecurityelite.com/ctf-writeups/l3akctf-2026-crypto-writeup/>
- CTFtime task page:
  <https://ctftime.org/task/32963>
- Weisfeiler-Leman / color refinement:
  <https://en.wikipedia.org/wiki/Color_refinement>
- MT19937 reference implementation (CPython `_randommodule.c`)