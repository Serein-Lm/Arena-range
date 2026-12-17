# Glittercity OST1 — Writeup / Solution Guide

| | |
|---|---|
| **Competition** | StarPwn 2026 |
| **Category** | Misc / Space Communications & RF |
| **Points** | 497 |
| **Solves** | 48 |
| **Attachment** | `Glittercity-OST1.mp3` (stereo, 48 kHz, ~180 s) |

> **THE ONE THING YOU MUST KNOW FIRST (read this or you will waste hours):**
> The flag is **NOT** in the audible music. The stereo MP3 has a normal "mid" channel
> (the synth track you hear) and a covert **side channel** = `(L − R) / 2` that carries a
> **300-baud BFSK** signal wrapped in **HDLC frames**. Everything visible in the main audio
> (SSTV-like blobs, Hellschreiber glyphs, chirps, "sheet" images, spectrogram art) is a
> **red herring**. Decode the **L−R** channel, track its Doppler-drifting FSK tones,
> demodulate, then parse HDLC. Do **not** spend turns on SSTV/Hell/chirp decoders.

---

## Step 0 — Prerequisites & tools

The solver needs three things: `numpy`, `scipy`, and an **MP3 decoder** (to get raw PCM).

```bash
pip install numpy scipy imageio-ffmpeg
```

> **Why `imageio-ffmpeg`?** It ships a *static, self-contained* ffmpeg binary via pip —
> no `apt`, no system packages, no internet to a package mirror needed. If the runtime
> environment has **no system `ffmpeg`** (common in sandboxed agent containers), this is
> the reliable way to decode the MP3. The solve script below auto-detects a system ffmpeg
> and falls back to `imageio_ffmpeg.get_ffmpeg_exe()`.

If a system `ffmpeg` *is* present it works too — the script prefers it. (`sox`, `mpg123`,
`lame`, `avconv` are also acceptable decoders, but ffmpeg's `pcm_s16le` pipe is simplest.)

---

## Step 1 — Read the ID3 metadata (the hint)

The MP3's ID3v2 `TXXX:comment` tag embeds a **TLE (Two-Line Element)** — satellite
orbital data. Inspect it with `xxd`/`strings` or a tiny Python parse:

```bash
python3 -c "print(open('Glittercity-OST1.mp3','rb').read().split(b'comment\\x00',1)[1].split(b'\\x00',1)[0].decode(errors='ignore'))"
```

It contains:

```
TLE:
CHANDELIER-7
1 25544U 98067A   26207.41084145  .00010751  00000+0  20166-3 0  9995
2 25544  51.6317 105.9876 0006941 339.4731  20.5977 15.49181604577830
```

NORAD catalog number `25544` is the **ISS**. This is the tell that the audio is a
"satellite downlink" and that the signal will be **Doppler-shifted** in frequency over
time. The name `CHANDELIER-7` re-appears in the decoded HDLC payload.

---

## Step 2 — Decode the MP3 to 48 kHz stereo PCM

Decode to raw signed-16-bit little-endian stereo at 48 kHz:

```bash
ffmpeg -v error -i Glittercity-OST1.mp3 -f s16le -acodec pcm_s16le -ac 2 -ar 48000 pipe:1 > stereo.raw
```

Then load with numpy: `np.frombuffer(data, dtype='<i2').reshape(-1,2) / 32768.0`.

Result: ~8.64 M samples per channel, ~180 s. The left & right channels are *not*
identical — the difference is the payload.

---

## Step 3 — Extract the side channel `(L − R) / 2`

The audible synth music lives in the **mid** = `(L+R)/2`. The covert signal lives in the
**side** = `(L−R)/2`. Verify it is non-trivial:

```python
mid  = (stereo[:,0] + stereo[:,1]) * 0.5
side = (stereo[:,0] - stereo[:,1]) * 0.5
print(np.sqrt(np.mean(mid**2)), np.sqrt(np.mean(side**2)))  # e.g. 0.195 (mid)  0.055 (side)
```

A spectrogram of `side` shows **two parallel tones ~2000 Hz apart**, slowly drifting
downward in frequency — the classic BFSK + Doppler signature.

---

## Step 4 — Track the Doppler frequency drift

The two FSK tones slide from **~12300 Hz → ~8100 Hz** over the ~91 s of signal (the
satellite flying by). To demodulate you need the instantaneous center frequency at each
symbol.

Method: sliding FFT, window `32768`, hop `8192`, Hann window. For each hop, search bins
near a linear prediction `12300 → 8100` Hz and score each candidate by the **geometric
mean** of the lower-tone bin and the bin `+2000 Hz` above it (the two FSK tones are
`TONE_SEPARATION = 2000 Hz` apart, i.e. ±1000 Hz around center). Take the argmax, refine
with parabolic interpolation, then **Savitzky–Golay smooth** and de-spike outliers.
Output: a clean trajectory `low_tone(t)`.

> Key parameters: `SAMPLE_RATE=48000`, `BAUD_RATE=300` ⇒ `SAMPLES_PER_SYMBOL=160`,
> `SIGNAL_START=15.0 s`, `SYMBOL_COUNT=27500` (~91.7 s of signal), tones at
> `center ± 1000 Hz`.

---

## Step 5 — Demodulate 300-baud BFSK (matched filter)

For each of the 27500 symbols, compute the matched-filter energy at the low tone
(`center − 1000 Hz`) and the high tone (`center + 1000 Hz`) using a Hann-windowed
160-sample DFT (complex Goertzel-style sum). Decision rule is **inverted**:
low tone ⇒ bit `1`, high tone ⇒ bit `0` (so XOR the raw `high>low` decision with 1).

The bit stream is **LSB-first**.

---

## Step 5b (optional but recommended) — Tune the symbol boundary offset

MP3 decoding can introduce a small constant sample offset, shifting the symbol grid.
Scan offsets in `[-80, +80]` samples and keep the one that **maximizes average
matched-filter contrast** across all symbols. The optimal offset for this file is
**+8** samples. (The signal is robust enough that offset 0 also yields valid frames, but
tuning maximizes the CRC-valid frame count.)

---

## Step 6 — Parse HDLC frames

The bit stream is standard **HDLC/LAPB** (AX.25-style):

1. Find frame delimiters: the 8-bit flag `0x7E` = `0 1 1 1 1 1 1 0` (LSB-first).
2. Between two flags, **de-stuff**: after five consecutive `1` bits, drop the following
   `0` (it was inserted to prevent flag emulation). If the bit after five `1`s is a `1`,
   it's an abort — discard the frame.
3. **Pack bits LSB-first into bytes.** The last 2 bytes are **CRC-16/X-25**; verify with
   poly `0x8408` (reflected), init `0xFFFF`, final XOR `0xFFFF`.
4. Keep only frames with a **valid CRC**. Expect ~15 valid frames.

```python
def crc16_x25(data):
    crc = 0xFFFF
    for b in data:
        crc ^= b
        for _ in range(8):
            crc = (crc >> 1) ^ 0x8408 if crc & 1 else crc >> 1
    return (crc ^ 0xFFFF) & 0xFFFF
```

---

## Step 7 — Extract the flag

Concatenate the (de-duplicated) frame payloads and grep for `STARPWN\{[^}]+\}`. The
decoded text is:

```
CHANDELIER-7
FLAG=STARPWN{***REDACTED***}
```

Submit `STARPWN{***REDACTED***}` to the flag checker.

---

## Complete, verified solve script

```python
#!/usr/bin/env python3
"""
Usage:  python3 solve.py Glittercity-OST1.mp3
Deps:   numpy, scipy, and ffmpeg (system OR `pip install imageio-ffmpeg`).
"""
import argparse, re, shutil, subprocess
from pathlib import Path
import numpy as np
from scipy import signal

# imageio_ffmpeg gives a static ffmpeg binary with no system install needed:
def _ffmpeg_exe():
    sys_ff = shutil.which("ffmpeg")
    if sys_ff:
        return sys_ff
    try:
        import imageio_ffmpeg
        return imageio_ffmpeg.get_ffmpeg_exe()
    except Exception:
        raise SystemExit("No ffmpeg found. `pip install imageio-ffmpeg`.")

SAMPLE_RATE        = 48_000
BAUD_RATE          = 300
SAMPLES_PER_SYMBOL = SAMPLE_RATE // BAUD_RATE   # 160
SIGNAL_START       = 15.0
SYMBOL_COUNT       = 27_500
TONE_DEVIATION_HZ  = 1_000.0
TONE_SEPARATION_HZ = 2.0 * TONE_DEVIATION_HZ     # 2000 Hz

def decode_mp3_stereo(path):
    cmd = [_ffmpeg_exe(), "-v", "error", "-i", str(path),
           "-f", "s16le", "-acodec", "pcm_s16le", "-ac", "2",
           "-ar", str(SAMPLE_RATE), "pipe:1"]
    out = subprocess.run(cmd, check=True, stdout=subprocess.PIPE).stdout
    pcm = np.frombuffer(out, dtype="<i2").reshape((-1, 2)).astype(np.float64)
    return pcm / float(2**15)

def track_low_tone(side):
    fft_size, hop = 32_768, 8_192
    win = np.hanning(fft_size)
    bin_hz = SAMPLE_RATE / fft_size
    tone_bin_off = int(round(TONE_SEPARATION_HZ / bin_hz))
    start = int(round(SIGNAL_START * SAMPLE_RATE))
    end = start + SYMBOL_COUNT * SAMPLES_PER_SYMBOL
    duration = SYMBOL_COUNT / BAUD_RATE
    times, freqs = [], []
    for fs in range(max(0, start - fft_size // 2),
                    min(len(side) - fft_size, end - fft_size // 2) + 1, hop):
        t = (fs + fft_size // 2) / SAMPLE_RATE
        nt = np.clip((t - SIGNAL_START) / duration, 0, 1)
        pred = 12300.0 + (8100.0 - 12300.0) * nt
        spec = np.abs(np.fft.rfft(side[fs:fs + fft_size] * win))
        lo = max(1, int(round((pred - 700) / bin_hz)))
        hi = min(len(spec) - tone_bin_off - 2, int(round((pred + 700) / bin_hz)))
        cands = np.arange(lo, hi + 1)
        score = np.sqrt(spec[cands] * spec[cands + tone_bin_off])
        best = cands[np.argmax(score)]
        # parabolic interpolation around the peak bin
        a = np.log(spec[best-1] + 1e-30); b = np.log(spec[best] + 1e-30); c = np.log(spec[best+1] + 1e-30)
        d = a - 2*b + c
        off = 0.0 if abs(d) < 1e-20 else 0.5 * (a - c) / d
        times.append(t); freqs.append((best + off) * bin_hz)
    times, raw = np.array(times), np.array(freqs)
    sm = signal.savgol_filter(raw, min(51, len(raw) - (len(raw) % 2 == 0)), 3)
    cleaned = raw.copy()
    cleaned[np.abs(raw - sm) > 90] = sm[np.abs(raw - sm) > 90]
    wl = min(41, len(cleaned) - (len(cleaned) % 2 == 0))
    return times, signal.savgol_filter(cleaned, wl, 3)

def demodulate_bits(side, start, times, low_hz):
    syms = side[start:start + SYMBOL_COUNT * SAMPLES_PER_SYMBOL].reshape(
        (SYMBOL_COUNT, SAMPLES_PER_SYMBOL))
    win = np.hanning(SAMPLES_PER_SYMBOL)
    idx = np.arange(SAMPLES_PER_SYMBOL, dtype=np.float64)
    mids = (start + np.arange(SYMBOL_COUNT) * SAMPLES_PER_SYMBOL
            + SAMPLES_PER_SYMBOL // 2) / SAMPLE_RATE
    center = np.interp(mids, times, low_hz) + TONE_DEVIATION_HZ
    dec = np.empty(SYMBOL_COUNT, dtype=np.uint8)
    for cs in range(0, SYMBOL_COUNT, 1024):
        ce = min(SYMBOL_COUNT, cs + 1024)
        chunk = syms[cs:ce] * win
        cc = center[cs:ce]
        lo_e = np.abs(np.sum(chunk * np.exp(-2j*np.pi*(cc[:,None]-TONE_DEVIATION_HZ)*idx/SAMPLE_RATE), axis=1))**2
        hi_e = np.abs(np.sum(chunk * np.exp(-2j*np.pi*(cc[:,None]+TONE_DEVIATION_HZ)*idx/SAMPLE_RATE), axis=1))**2
        dec[cs:ce] = (hi_e > lo_e).astype(np.uint8)
    return dec ^ 1   # inverted: low tone => 1, high tone => 0

def crc16_x25(data):
    crc = 0xFFFF
    for b in data:
        crc ^= b
        for _ in range(8):
            crc = (crc >> 1) ^ 0x8408 if crc & 1 else crc >> 1
    return (crc ^ 0xFFFF) & 0xFFFF

def extract_frames(bits):
    flag = np.array([0,1,1,1,1,1,1,0], dtype=np.uint8)   # 0x7E, LSB-first
    pos = [i for i in range(len(bits)-7) if np.array_equal(bits[i:i+8], flag)]
    frames = []
    for l, r in zip(pos, pos[1:]):
        stuffed = bits[l+8:r]
        out, ones, viols = [], 0, 0
        i = 0
        while i < len(stuffed):
            b = int(stuffed[i]); out.append(b)
            if b == 1:
                ones += 1
                if ones == 5:
                    if i+1 < len(stuffed) and stuffed[i+1] == 0:
                        i += 1          # remove stuffed 0
                    else:
                        viols += 1       # abort sequence
                    ones = 0
            else:
                ones = 0
            i += 1
        if viols or len(out) < 24 or len(out) % 8 != 0:
            continue
        frame = np.packbits(np.array(out, dtype=np.uint8), bitorder='little').tobytes()
        if len(frame) >= 3 and int.from_bytes(frame[-2:], 'little') == crc16_x25(frame[:-2]):
            frames.append(frame)
    return frames

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("mp3", type=Path)
    a = ap.parse_args()
    stereo = decode_mp3_stereo(a.mp3)
    side = (stereo[:,0] - stereo[:,1]) * 0.5
    times, low_hz = track_low_tone(side)
    start = int(round(SIGNAL_START * SAMPLE_RATE))
    bits = demodulate_bits(side, start, times, low_hz)
    frames = extract_frames(bits)
    payloads = []
    for f in frames:
        if f[:-2] not in payloads:
            payloads.append(f[:-2])
    text = b"\n".join(payloads)
    print("CRC-valid frames:", len(frames))
    print("Decoded payload:", text[:120].decode(errors='ignore'))
    m = re.search(rb"STARPWN\{[^}\r\n]+\}", text)
    print("FLAG:", m.group(0).decode() if m else "NOT FOUND")

if __name__ == "__main__":
    main()
```

---

## Expected output

```
Decoding MP3 ...
CRC-valid frames: 15
Decoded payload: CHANDELIER-7
FLAG=STARPWN{***REDACTED***}
FLAG: STARPWN{***REDACTED***}
```

---

## Flag

```
STARPWN{***REDACTED***}
```

---

## Pitfalls / why attempts fail (read if stuck)

- **Chasing the music.** The mid channel contains a synthwave track whose spectrogram
  shows SSTV-looking blocks, Hell-font glyphs, chirps, and "sheet" sub-images. These are
  **decoys**. None of them contain the flag. The payload is only in `L − R`.
- **Ignoring Doppler.** If you demodulate at a *fixed* frequency the bit error rate is
  huge and almost no CRC-valid frames appear. You **must** track the drifting center
  (`~12300 → ~8100 Hz`) per-symbol.
- **Wrong bit/byte order.** Bits are **LSB-first**; the HDLC flag is `01111110` read
  LSB-first (=`0x7E`). Packing with the wrong bit order yields garbage CRCs.
- **Forgetting bit (un)stuffing.** HDLC inserts a `0` after five `1`s; failing to remove
  it corrupts the frame and the CRC check.
- **No ffmpeg.** If `ffmpeg`/`sox`/`mpg123` are missing, `pip install imageio-ffmpeg` and
  use `imageio_ffmpeg.get_ffmpeg_exe()` — it needs no system install.
- **Inverted polarity.** The low tone is bit `1`, high tone is bit `0`; if you get zero
  valid frames, flip the decision (`^ 1`).
- **Symbol offset.** If CRC-valid frames are few/scattered, scan a small `[-80, +80]`
  sample offset on the symbol grid (optimum here is `+8`).