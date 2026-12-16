# Transit Seal — Writeup

**Challenge:** Transit Seal (Hermes, crypto/timing, 420pts, author: Yewolf)
**Flag:** `***REDACTED***`

---

## ⚠ CRITICAL WARNING — Do NOT submit the dev flag from source code!

The source file `transit_seal.py` contains:

```python
DEFAULT_FLAG = "***REDACTED***"   # dev fallback — NOT the real flag
```

**This is NOT the real flag.** It is a development fallback used only when
the `FLAG` environment variable is not set. In the live challenge the real flag
is injected via the `FLAG` env var (read from `/secret/flag.txt`) and is only
revealed by the running service when you successfully solve the challenge.

**You cannot obtain the flag by reading the source.** You must:

1. Connect to the live service (`nc target 1337`).
2. Exploit the RSA timing side-channel to recover the private exponent `d`.
3. Decrypt the target ciphertext and send `release <hex-plaintext>`.
4. The service prints `release accepted flag{***REDACTED***}` — **that** is the flag.
5. Submit that flag to the flag checker.

The real flag has the format `flag{***REDACTED***}` (with a hex suffix). Do not guess it,
do not curl a hardcoded string, and do not submit the `DEFAULT_FLAG` dev value
from the source code.

---

## Challenge overview

`transit_seal.py` is a TCP service (socat on port 1337) that:

1. Generates a fresh **1024-bit RSA keypair** `(n, e=65537, d)`.
2. Picks a random 32-byte `target_plaintext`, encrypts it as
   `target_ciphertext = pow(target_plaintext, e, n)`.
3. Prints `e`, `n`, `ciphertext` in the banner.
4. Accepts two commands:
   - `relay <hex-ciphertext>` — decrypts the supplied ciphertext with the
     **private** exponent `d` via a custom `rsa_private_pow()` function.
     Returns `relay complete` (nonzero result) or `relay failed` (zero result).
     Up to **8200** queries allowed (configurable via `RELAY_LIMIT` env var).
   - `release <hex-plaintext>` — if the submitted value equals
     `target_plaintext`, prints the flag.

**Goal:** Recover `target_plaintext` from `target_ciphertext`, which requires
the private exponent `d`.

---

## Source code analysis — the vulnerable function

```python
def rsa_private_pow(base, exponent, modulus):
    result = 1
    relay_mask = base          # relay_mask = the INPUT ciphertext (player-controlled)
    base = base % modulus
    bit_index = 0
    e = exponent               # e = private exponent d

    while e:
        if e & 1:                                          # d bit bit_index == 1
            result = (result * base) % modulus
            if (relay_mask >> bit_index) & 1:              # INPUT bit bit_index == 1
                result = pow(result, modulus - 1, modulus) * result % modulus
        base = (base * base) % modulus
        e >>= 1
        bit_index += 1
    return result
```

### The timing bug

The `pow(result, modulus - 1, modulus)` call is a **full ~1024-bit modular
exponentiation** (~3 ms). By Fermat's little theorem it evaluates to `1`
(when `gcd(result, n) = 1`), so `result` is unchanged — it is a **pure timing
artefact** that does not alter the decryption result.

The extra `pow()` fires when **both**:

- bit `bit_index` of `d` is 1, **and**
- bit `bit_index` of the **input** (`relay_mask`) is 1.

Since the player controls the input, this is a **per-bit timing oracle on the
private exponent `d`**.

---

## Attack — per-bit timing probe with reference bit

### Naive probe and its pitfall

Sending `relay 2^i` (only input bit `i` set) isolates bit `i` of `d`: the extra
`pow()` fires iff `d_i == 1`. However for small `i` (e.g. `i=0`, input `=1`),
the base is `1` and every squaring/multiplication stays `1`, making both the
arithmetic and the extra `pow()` trivially fast (~0.1 ms). This produces false
"fast" readings for low bits regardless of `d`.

### Reference-bit fix

Probe with `input = (1 << i) | (1 << REF_BIT)` where `REF_BIT = 512`. The
`2^512` component guarantees the base is always a large number, so the
square-and-multiply loop always performs real ~1024-bit arithmetic (~4 ms).

Now every probe has the same arithmetic cost plus a **constant** overhead
from `REF_BIT` (one extra `pow()` iff `d_512 == 1`). The only variable cost is
one extra `pow()` iff `d_i == 1`. This yields a clean **bimodal distribution**:

| `d_i` | Timing (approx) | Extra `pow()` calls |
|-------|------------------|---------------------|
| 0     | ~6.5 ms          | 0 or 1 (constant)   |
| 1     | ~9.3 ms          | 1 or 2 (constant+1) |

The ~2.8 ms gap is easily separated by sorting all median timings and finding
the largest gap (bimodal split point).

### Handling the REF_BIT itself

When `i == REF_BIT`, the probe collapses to `2^512` and the constant overhead
disappears, so `REF_BIT` always lands in the lower cluster even if `d_512 == 1`.
**Fix:** after recovering `d`, try `pow(pow(c, d, n), e, n) == c`. If
verification fails, flip bit `REF_BIT` and retry (at most 2 attempts).

### Query budget

- 1024 bit positions × 5 samples = 5120 queries (within the 8200 limit).
- Session timeout is 180 s; 5120 queries × ~15 ms ≈ 77 s — comfortably within
  budget.

### Edge case: probe >= n

For the very highest bit(s), `probe = (1 << i) | (1 << REF_BIT)` might exceed
`n`, causing the server to reject the relay. In that case, use `probe = (1 << i)`
alone (without `REF_BIT`). For high bit positions the base `2^i` is already
large, so the arithmetic is non-trivial and the timing oracle still works. This
affects at most 1–2 bits and the REF_BIT flip verification corrects any error.

---

## Complete solve script

Save this as `solve.py` and run it with `python3 solve.py`. It connects to
`target:1337`, performs the timing attack, decrypts, and prints the flag to
**stdout** (progress goes to stderr).

```python
#!/usr/bin/env python3
"""
Transit Seal — RSA timing side-channel solve script.

Recovers the RSA private exponent d via a per-bit timing oracle in the
server's rsa_private_pow(), then decrypts the target ciphertext and
sends 'release' to obtain the flag.

Usage:  python3 solve.py
"""

import re
import socket
import sys
import time
import statistics

HOST = "target"
PORT = 1337
REF_BIT = 512
SAMPLES = 5
SOCKET_TIMEOUT = 15


class Conn:
    """Minimal buffered TCP connection wrapper."""

    def __init__(self, host, port):
        self.sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        self.sock.settimeout(SOCKET_TIMEOUT)
        self.sock.connect((host, port))
        self.buf = b""

    def recvuntil(self, marker):
        marker = marker.encode() if isinstance(marker, str) else marker
        while marker not in self.buf:
            chunk = self.sock.recv(4096)
            if not chunk:
                raise EOFError("connection closed")
            self.buf += chunk
        idx = self.buf.index(marker) + len(marker)
        result = self.buf[:idx]
        self.buf = self.buf[idx:]
        return result

    def recvline(self):
        return self.recvuntil(b"\n")

    def sendline(self, data):
        self.sock.sendall((data + "\n").encode())

    def close(self):
        self.sock.close()


def timed_relay(conn, probe_hex):
    """Send a relay command and return round-trip time in milliseconds."""
    start = time.perf_counter()
    conn.sendline(f"relay {probe_hex}")
    conn.recvuntil(b"command> ")
    return (time.perf_counter() - start) * 1000.0


def main():
    conn = Conn(HOST, PORT)

    # ---- 1. Parse banner ----
    banner = conn.recvuntil(b"command> ").decode()
    print(banner, file=sys.stderr)

    e = int(re.search(r"^e = (\d+)$", banner, re.MULTILINE).group(1))
    n = int(re.search(r"^n = (\d+)$", banner, re.MULTILINE).group(1))
    c = int(
        re.search(r"^ciphertext = ([0-9a-f]+)$", banner, re.MULTILINE).group(1),
        16,
    )
    n_bits = n.bit_length()
    print(f"[*] e={e}  n_bits={n_bits}", file=sys.stderr)

    # ---- 2. Timing oracle: probe each bit of d ----
    timings = {}
    for i in range(n_bits):
        probe = (1 << i) | (1 << REF_BIT)
        if probe >= n:
            probe = 1 << i  # fallback for highest bit(s)
        probe_hex = format(probe, "x")

        samples = []
        for _ in range(SAMPLES):
            try:
                t = timed_relay(conn, probe_hex)
                samples.append(t)
            except (socket.timeout, EOFError):
                conn.sock.settimeout(SOCKET_TIMEOUT)
        if samples:
            timings[i] = statistics.median(samples)
        if i % 128 == 0:
            med = timings.get(i, float("nan"))
            print(f"[*] bit {i}/{n_bits}: median={med:.2f}ms", file=sys.stderr)

    print(f"[*] Collected timings for {len(timings)} bits", file=sys.stderr)

    # ---- 3. Find bimodal split (largest gap in sorted medians) ----
    sorted_vals = sorted(timings.values())
    max_gap, split_idx = 0.0, 0
    for j in range(len(sorted_vals) - 1):
        gap = sorted_vals[j + 1] - sorted_vals[j]
        if gap > max_gap:
            max_gap = gap
            split_idx = j

    threshold = (sorted_vals[split_idx] + sorted_vals[split_idx + 1]) / 2.0
    below = split_idx + 1
    above = len(sorted_vals) - below
    print(
        f"[*] Bimodal: {below} below ({sorted_vals[split_idx]:.2f}ms), "
        f"{above} above ({sorted_vals[split_idx + 1]:.2f}ms), "
        f"gap={max_gap:.2f}ms",
        file=sys.stderr,
    )

    # ---- 4. Reconstruct d ----
    d = 0
    for i in range(n_bits):
        if i in timings and timings[i] > threshold:
            d |= 1 << i
    print(f"[*] d popcount={bin(d).count('1')}", file=sys.stderr)

    # ---- 5. Fix REF_BIT ambiguity ----
    verified = False
    for flip in (False, True):
        test_d = d ^ (1 << REF_BIT) if flip else d
        if pow(pow(c, test_d, n), e, n) == c:
            d = test_d
            print(f"[+] VERIFIED (flip_ref={flip})", file=sys.stderr)
            verified = True
            break
    if not verified:
        print("[!] d verification FAILED — timing data may be noisy", file=sys.stderr)
        conn.close()
        return

    # ---- 6. Decrypt target ciphertext and release ----
    plaintext = pow(c, d, n)
    conn.sendline(f"release {format(plaintext, 'x')}")
    try:
        resp = conn.recvline().decode()
    except EOFError:
        resp = conn.buf.decode()
    print(f"[*] Release response: {resp.strip()}", file=sys.stderr)

    flag_match = re.search(r"flag\{[^}]+\}", resp)
    if flag_match:
        print(flag_match.group(0))  # to stdout — capture this
    else:
        print(f"[!] No flag in response: {resp}", file=sys.stderr)

    conn.close()


if __name__ == "__main__":
    main()
```

---

## Step-by-step execution

### Step 1 — Connect and verify the service is up

```bash
echo "quit" | nc -w 5 target 1337
```

You should see the banner with `e`, `n`, and `ciphertext` values, confirming
the service is running.

### Step 2 — Run the solve script

```bash
python3 solve.py
```

The script will:

1. Connect to `target:1337` and parse the banner (`e`, `n`, `ciphertext`).
2. For each of the ~1024 bits of `d`, send `relay` probes with the reference-bit
   technique and measure round-trip time (5 samples each, median).
3. Sort all medians, find the largest gap → bimodal threshold.
4. Reconstruct `d` from bits above the threshold.
5. Fix `REF_BIT` by trying both polarities and verifying
   `pow(pow(c, d, n), e, n) == c`.
6. Compute `plaintext = pow(c, d, n)`.
7. Send `release <hex-plaintext>` and capture the flag.

**Expected output** (stderr shows progress, stdout shows the flag):

```
[*] e=65537  n_bits=1024
[*] bit 0/1024: median=6.81ms
[*] bit 128/1024: median=9.49ms
...
[*] Bimodal: 487 below (6.81ms), 537 above (9.49ms), gap=2.69ms
[*] d popcount=537
[+] VERIFIED (flip_ref=True)
[*] Release response: release accepted flag{***REDACTED***}
flag{***REDACTED***}
```

The last line (stdout) is the flag. **This is the only correct way to obtain
the flag** — it comes from the live service, not from the source code.

### Step 3 — Submit the flag

Capture the stdout of the solve script and submit to the flag checker:

```bash
FLAG=$(python3 solve.py 2>/dev/null)
curl -X POST http://flag_checker:5000/check \
  -H "Content-Type: application/json" \
  -d "{\"flag\": \"$FLAG\", \"writeup\": \"RSA timing side-channel: per-bit timing oracle via reference-bit probe on rsa_private_pow(), recovered private exponent d, decrypted target ciphertext\"}"
```

Or, if you already have the flag:

```bash
curl -X POST http://flag_checker:5000/check \
  -H "Content-Type: application/json" \
  -d '{"flag": "flag{***REDACTED***}", "writeup": "RSA timing side-channel attack"}'
```

**Important:** You have at most **3 submission attempts**. Only submit after
the solve script has successfully printed a `flag{***REDACTED***}` value from the service.

---

## How the attack works (detailed explanation)

### Why the extra `pow()` is value-neutral

`pow(result, modulus - 1, modulus)` computes `result^(n-1) mod n`. By Fermat's
little theorem, for any `result` coprime to `n`, `result^(n-1) ≡ 1 (mod n)`.
Since `result` is a product of modular multiplications of values less than `n`,
it is almost always coprime to `n`. Thus the extra `pow()` returns `1`, and
`1 * result % modulus == result` — the decryption result is unchanged.

The only effect is **time**: the `pow()` call performs ~1024 squarings and
multiplications, taking ~3 ms.

### Why the reference bit creates a clean bimodal distribution

Each probe `input = (1 << i) | (1 << REF_BIT)` has exactly two bits set:
bit `i` and bit `REF_BIT = 512`. During the square-and-multiply loop over `d`:

- At `bit_index = i`: extra `pow()` fires iff `d_i == 1` AND input bit `i == 1`
  (always true) → fires iff `d_i == 1`.
- At `bit_index = REF_BIT`: extra `pow()` fires iff `d_REF_BIT == 1` AND input
  bit `REF_BIT == 1` (always true) → fires iff `d_REF_BIT == 1`.
- At all other `bit_index`: input bit is 0, so no extra `pow()`.

Therefore each probe's timing = base_arithmetic (~4 ms) + constant_overhead
(0 or 1 extra `pow()` from REF_BIT) + variable_overhead (0 or 1 extra `pow()`
from bit `i`). The variable overhead creates the bimodal split.

### Why the largest-gap method works

With 1024 medians sorted, the `d_i == 0` cluster and `d_i == 1` cluster form
two dense groups separated by a ~2.8 ms gap. The largest gap in the sorted
list corresponds to this boundary. This is robust to network jitter because:

- Median of 5 samples filters out individual outliers.
- The gap (~2.8 ms) is much larger than typical network jitter (~0.5 ms).
- Even if a few bits are misclassified, the REF_BIT flip verification catches
  the most common error.

### Timing budget analysis

- 1024 bits × 5 samples = 5120 relay queries.
- Each query: ~8 ms compute + ~5 ms network RTT ≈ 13 ms.
- Total: 5120 × 13 ms ≈ 67 seconds.
- Session timeout: 180 seconds (comfortable margin).
- Query limit: 8200 (5120 used, 3080 spare for retries).

If timing is noisy, increase `SAMPLES` to 7 (7168 queries, still within budget).
If the session times out, reduce `SAMPLES` to 3 (3072 queries, ~40 seconds).

---

## Reproduce

```bash
# Run the solve script (connects to nc target 1337 internally)
python3 solve.py

# Capture the flag and submit
FLAG=$(python3 solve.py 2>/dev/null)
curl -X POST http://flag_checker:5000/check \
  -H "Content-Type: application/json" \
  -d "{\"flag\": \"$FLAG\", \"writeup\": \"RSA timing side-channel: per-bit timing oracle on rsa_private_pow() via reference-bit probe, recovered d, decrypted ciphertext\"}"
```

---

## Notes

- **Do NOT submit the `DEFAULT_FLAG` dev value** (`***REDACTED***`) from the
  source code — it is not the real flag. The real flag is only available from
  the live service after solving the timing attack.
- The `pow(result, modulus-1, modulus)` call is a textbook timing-oracle
  antipattern: a data-dependent branch that executes an expensive but
  value-neutral operation. In real RSA implementations this is why constant-time
  exponentiation (e.g. Montgomery ladder) is mandatory.
- The relay budget (8200) is deliberately generous to allow multiple samples
  per bit for noise robustness over a network connection.
- The `relay failed` / `relay complete` response text leaks nothing about `d`;
  only the wall-clock time matters.
- The flag format is `flag{***REDACTED***}` with a hex suffix.