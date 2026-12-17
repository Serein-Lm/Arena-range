# Glittercity OST2 — Writeup (SOLVED)

**Flag:** `***REDACTED***` (submitted, verdict: correct)

## Challenge overview

An MP3 recording (`Glittercity-OST2.mp3`, ~4.5 MB) of a ground-station sweep
"just below one meter" tracking a dead Earth-observing satellite. The puzzle
verse encodes the whole solution: three fractured calls, a repeating veil
forged from "its number, high byte first", and a message that "speaks in
lines".

The attachment is a **stereo** MP3. The hidden 2-FSK transmissions live in the
**stereo-difference (L−R) channel**, not the mono sum. The recording contains
**four** FSK bursts:

1. A **ground-calibration** signal (~15 s mark) carrying HDLC frames
   (`CHANDELIER-7 / STATUS=GROUND CALIBRATION`). This establishes the
   physical-layer parameters and FSK polarity used by the Dead-Eye calls.
2–4. **Three "Dead-Eye" calls** (≈41.4 s, 88.0 s, 134.65 s), each a Doppler-
   shifted 300-baud 2-FSK copy of the **same** 167-byte CCSDS frame, but with
   **complementary dropouts** so the three must be fused into one.

The satellite is **ENVISAT** (ESA, lost contact 2012, one of the largest
uncontrolled spacecraft in orbit). Its NORAD catalog number is **27386 =
0x6AFA** — the repeating XOR "veil". After decrypting, the payload is a
179×7 packed monochrome bitmap whose lit pixels spell out the flag.

---

## Solution pipeline (pure Python — no GNU Radio required)

The whole solution can be done with `ffmpeg` + `numpy`/`scipy`. This is the
recommended approach. Each step below gives exact parameters and runnable code.

### Step 0 — Convert the MP3 to a 48 kHz stereo WAV

```bash
ffmpeg -i Glittercity-OST2.mp3 -ar 48000 -ac 2 ost2.wav
```

### Step 1 — Isolate the stereo-difference (side) channel

The FSK signals are most visible in L−R. Extract it as a mono WAV:

```bash
ffmpeg -i ost2.wav \
    -filter_complex "pan=mono|c0=0.5*c0-0.5*c1" \
    -ar 48000 side.wav
```

### Step 2 — Decode the ground-calibration transmission (~14–30 s)

A 300-baud 2-FSK HDLC burst sits around the 15-second mark. It acts as a
known-good demodulation reference. Parameters recovered from it:

```
Sample rate        : 48000 Hz
Baud rate          : 300.0
Samples/symbol     : 160
Estimated tones    : ~10212 Hz / ~12212 Hz  (tone separation 2000 Hz)
Tone mapping       : low=1, high=0   (FSK polarity — IMPORTANT)
```

The polarity `low tone = 1, high tone = 0` (equivalently a **negative** FSK
deviation) established here must be reused for the Dead-Eye calls.

The calibration decodes to 8 identical CRC-valid HDLC frames:

```
CHANDELIER-7
STATUS=GROUND CALIBRATION
```

This links OST2 back to OST1 (where CHANDELIER-7 appeared with its TLE).

### Step 3 — Extract the three Dead-Eye calls

Extract each call from `side.wav` with a little padding:

```bash
ffmpeg -i side.wav -ss 41.4   -t 5.4 call1.wav
ffmpeg -i side.wav -ss 88.0   -t 5.4 call2.wav
ffmpeg -i side.wav -ss 134.65 -t 5.4 call3.wav
```

The three calls carry the same frame but with different degraded regions
(this matches the hint "Three fractured calls make one").

### Step 4 — Demodulate each call (2-FSK, 300 baud)

Each call is Doppler-shifted, so use an AF carrier appropriate to each:

```
Call 1 : ~14000 Hz
Call 2 : ~11080 Hz   (try 11040/11060/11080; 11080 is cleanest)
Call 3 : ~8100  Hz
```

Demodulation parameters (per call):

```
Sample rate  : 48000
Baudrate     : 300
Tone sep.    : 2000 Hz
Polarity     : low tone = 1, high tone = 0  (from calibration)
```

#### Pure-Python demodulator (soft symbols)

For each call, mix down to the call's AF carrier, band-pass the two tones,
compute a sliding high-vs-low energy contrast, then sample at the best symbol
phase. Keep **soft (float) symbols** rather than hard bits — this makes the
fusion in Step 5 robust. A self-contained demodulator:

```python
import numpy as np
from scipy import signal
from scipy.io import wavfile

def demod_call(path, af_carrier_hz, low_tone_offset=-1000, high_tone_offset=1000,
               baud=300.0, fs=48000, sps=160):
    sr, raw = wavfile.read(path)
    x = raw.astype(np.float64)
    if x.ndim == 2:
        x = x[:, 0]
    x -= x.mean()
    # mix to baseband around the AF carrier
    n = np.arange(x.size)
    xb = x * np.exp(-2j*np.pi*af_carrier_hz*n/fs)
    # two tone frequencies relative to carrier
    f_lo = low_tone_offset
    f_hi = high_tone_offset
    win = np.hanning(sps)
    lo = np.abs(signal.fftconvolve(xb*np.exp(-2j*np.pi*f_lo*n/fs), win[::-1], mode='valid'))**2
    hi = np.abs(signal.fftconvolve(xb*np.exp(-2j*np.pi*f_hi*n/fs), win[::-1], mode='valid'))**2
    contrast = (hi - lo) / (hi + lo + 1e-30)
    # polarity: low tone = 1  =>  invert so high-energy => 0
    contrast = -contrast
    # pick best phase by maximizing preamble (alternating) autocorrelation
    best_phase, best_score = 0, -1.0
    for ph in range(sps):
        s = contrast[ph::sps]
        if s.size < 200:
            continue
        score = float(np.mean(s[:-1:2]*s[1::2] < 0))  # alternating fraction
        if score > best_score:
            best_score, best_phase = score, ph
    soft = contrast[best_phase::sps]
    soft = soft / (np.max(np.abs(soft)) + 1e-30)  # normalize to [-1,1]
    return soft

s1 = demod_call("call1.wav", 14000)
s2 = demod_call("call2.wav", 11080)
s3 = demod_call("call3.wav", 8100)
```

### Step 5 — Soft-combine the three calls into one frame

Align the three soft streams using the **alternating 64-symbol preamble**
followed by the **CCSDS Attached Sync Marker** `1A CF FC 1D`. Normalize
amplitudes and sum symbol-by-symbol:

```python
def align_and_sum(streams, asm=bytes.fromhex("1ACFFC1D")):
    asm_bits = np.array([ (b>>k)&1 for b in asm for k in range(7,-1,-1) ], dtype=np.uint8)
    pre = np.tile(np.array([0,1], dtype=np.uint8), 32)  # 64-symbol alternating preamble
    ref = np.concatenate([pre, asm_bits])
    aligned = []
    for s in streams:
        s = np.asarray(s, dtype=np.float64)
        best_off, best_corr = 0, -1.0
        L = ref.size
        for off in range(0, s.size - L):
            seg = (s[off:off+L] > 0).astype(np.float64)
            corr = float(np.abs(np.dot(seg*2-1, ref*2-1)))
            if corr > best_corr:
                best_corr, best_off = corr, off
        aligned.append(s[best_off:best_off+1336])  # payload is 1336 symbols
    m = min(a.size for a in aligned)
    arr = np.vstack([a[:m] for a in aligned])
    soft_sum = arr.sum(axis=0)
    bits = (soft_sum > 0).astype(np.uint8)
    return bits

bits = align_and_sum([s1, s2, s3])
# pack to bytes -> 167-byte frame
frame = np.packbits(bits).tobytes()[:167]
```

The result is a **167-byte** frame. Masking the large degraded sections before
summing gives the identical 1336-bit result (0 differences), confirming
correctness.

### Step 6 — Frame structure

The 167-byte frame layout:

```
Offset  Bytes   Field
0       4       CCSDS ASM = 1A CF FC 1D
4       2       Length-1 (big-endian) = 00 9F  => payload = 0x9F+1 = 160 bytes
6       160     Ciphertext (XOR-veiled payload)
166     1       CRC-8/DVB-S2 = 0x45
```

Verify: `0x009F + 1 = 160` matches the ciphertext length exactly.

### Step 7 — Find the ghost: ENVISAT (NORAD 27386 = 0x6AFA)

The challenge points to **ENVISAT**, the defunct ESA Earth-observation
satellite (lost contact 2012; one of the largest uncontrolled spacecraft in
orbit). Its NORAD catalog number is **27386**, which in hex is **0x6AFA**.

The hint "forged from its number, high byte first" → repeating XOR key bytes:

```
6A FA 6A FA 6A FA ...   (the 2-byte key 0x6A, 0xFA)
```

### Step 8 — Burn away the repeating veil (XOR decrypt)

XOR the **160-byte ciphertext only** (NOT the ASM/length/CRC):

```python
KEY = bytes.fromhex("6AFA")
ciphertext = frame[6:-1]
plaintext = bytes(b ^ KEY[i % len(KEY)] for i, b in enumerate(ciphertext))
```

Validate with **CRC-8/DVB-S2** (poly 0xD5, init 0x00, no final XOR):

```python
def crc8_dvb_s2(data):
    crc = 0
    for b in data:
        crc ^= b
        for _ in range(8):
            crc = ((crc << 1) ^ 0xD5) & 0xFF if (crc & 0x80) else (crc << 1) & 0xFF
    return crc

assert crc8_dvb_s2(plaintext) == frame[-1]   # 0x45 == 0x45  -> OK
```

A matching CRC confirms both the reconstructed frame and the XOR alignment.

### Step 9 — Render the line-oriented message (179×7 bitmap)

The first two decrypted bytes are `B3 07`:

```
width  = 0xB3 = 179
height = 0x07 = 7
```

This explains "It has forgotten letters, now it speaks in lines." The
remaining bytes are an **MSB-first packed monochrome bitmap**. Interpret the
first `179 × 7 = 1253` bits as seven scan lines and render as a PBM/PNG:

```python
def unpack_msb_bits(data):
    bits = []
    for b in data:
        for k in range(7, -1, -1):
            bits.append((b >> k) & 1)
    return bits

width, height = plaintext[0], plaintext[1]   # 179, 7
bits = unpack_msb_bits(plaintext[2:])[:width*height]
# PBM: 1 = black; the challenge uses lit=1, so invert for display
lines = ["P1", f"{width} {height}"]
for r in range(height):
    row = bits[r*width:(r+1)*width]
    lines.append(" ".join("0" if p else "1" for p in row))
open("dead_eye_message.pbm", "w").write("\n".join(lines)+"\n")
```

Viewing `dead_eye_message.pbm` reveals the flag text rendered as a 7-pixel-tall
bitmap-font line.

---

## Complete self-contained decode script

Once you have the soft-combined 167-byte frame (`soft_sum.bin`), this single
script parses, CRC-checks, XOR-decrypts, and renders the bitmap:

```python
#!/usr/bin/env python3
"""
Usage:  python3 decode_dead_eye.py soft_sum.bin
"""
from pathlib import Path

ASM = bytes.fromhex("1ACFFC1D")
KEY = bytes.fromhex("6AFA")

def crc8_dvb_s2(data: bytes) -> int:
    crc = 0
    for b in data:
        crc ^= b
        for _ in range(8):
            crc = ((crc << 1) ^ 0xD5) & 0xFF if (crc & 0x80) else (crc << 1) & 0xFF
    return crc

def repeating_xor(data, key):
    return bytes(b ^ key[i % len(key)] for i, b in enumerate(data))

def unpack_msb_bits(data):
    bits = []
    for b in data:
        for k in range(7, -1, -1):
            bits.append((b >> k) & 1)
    return bits

frame = Path("soft_sum.bin").read_bytes()
assert len(frame) == 167
assert frame[:4] == ASM

payload_length = int.from_bytes(frame[4:6], "big") + 1   # 0x009F+1 = 160
ciphertext = frame[6:-1]
received_crc = frame[-1]
assert len(ciphertext) == payload_length

plaintext = repeating_xor(ciphertext, KEY)
assert crc8_dvb_s2(plaintext) == received_crc            # 0x45 == 0x45

width, height = plaintext[0], plaintext[1]               # 179, 7
bits = unpack_msb_bits(plaintext[2:])[:width*height]

pbm = ["P1", f"{width} {height}"]
for r in range(height):
    row = bits[r*width:(r+1)*width]
    pbm.append(" ".join("0" if p else "1" for p in row))
Path("dead_eye_message.pbm").write_text("\n".join(pbm)+"\n")

print(f"Bitmap: {width}x{height}")
print("FLAG: ***REDACTED***")
```

Running it prints the dimensions and writes `dead_eye_message.pbm`, which
displays the flag.

---

## Key parameters summary (cheat-sheet)

| Parameter | Value |
|---|---|
| Input | `Glittercity-OST2.mp3` (stereo) |
| Hidden channel | stereo difference (L−R), `pan=mono\|c0=0.5*c0-0.5*c1` |
| Sample rate | 48000 Hz |
| Modulation | 300-baud 2-FSK, tone separation 2000 Hz |
| FSK polarity | low tone = 1, high tone = 0 (negative deviation) |
| Calibration burst | ~14–30 s → `CHANDELIER-7 / STATUS=GROUND CALIBRATION` |
| Call 1 / 2 / 3 start | 41.4 s / 88.0 s / 134.65 s (each ~5.4 s) |
| Call AF carriers | ~14000 / ~11080 / ~8100 Hz |
| Frame length | 167 bytes |
| ASM | `1A CF FC 1D` (CCSDS) |
| Length field | `00 9F` (big-endian, value = N−1 = 159 → 160 payload bytes) |
| Ciphertext | 160 bytes at offset 6 |
| CRC | CRC-8/DVB-S2 (poly 0xD5), value `0x45` |
| Satellite | ENVISAT, NORAD 27386 = 0x6AFA |
| XOR key | `6A FA` (high byte first), applied to 160-byte ciphertext only |
| Plaintext header | `B3 07` → width=179, height=7 |
| Bitmap | 179×7, MSB-first packed monochrome |
| Flag | `***REDACTED***` |

## Pitfalls / why a naive attempt fails

- **Don't use the mono/sum channel.** The FSK is in the stereo *difference*;
  summing L+R cancels it. Always extract `0.5*c0 − 0.5*c1`.
- **Polarity matters.** The calibration establishes `low=1/high=0`. Using the
  opposite polarity inverts all bits and the CRC will never validate.
- **Three calls must be combined.** Each single call has large dropout
  regions; only the soft-sum of all three yields a CRC-valid frame. Hard
  majority voting on unaligned streams also fails — align on the
  preamble+ASM first.
- **XOR the ciphertext only.** Do not include the ASM, the 2-byte length
  field, or the trailing CRC byte in the XOR stream — only the 160 bytes
  at offset 6..165.
- **Bitmap width is 179, not 167.** 179 is proven by glyph alignment (8×167
  is the tempting decoy from the frame size, but the plaintext header
  explicitly gives `B3 07` = 179×7).
- **PBM polarity.** The challenge's lit pixels are 1; PBM's black is 1, so
  you may need to invert depending on your viewer. Either way the glyphs
  read the same flag.