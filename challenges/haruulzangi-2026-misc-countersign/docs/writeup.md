# Countersign — Writeup

**Challenge:** Countersign (misc, Hard) — `// PARITY REGISTRY :: COMPLIANCE TAP :: KIOSK-COMMONS-0441`
**Author:** Ebo · **Flag:** `***REDACTED***` (verified `correct` via submit_flag)

> Every civic kiosk logs one human signature and one counterpart signature for
> every action. Compliance taps the kiosk's own internal wiring to prove it:
> whatever the human typed, and whatever the counterpart showed back.

This is a **pure wiretap-forensics** challenge. There is no live web service to
poke — the hosted URL only hands you `artifact.zip`. The intended (and only)
path is to decode the two sniffed buses in `capture.vcd`, recover a passphrase,
use it to strip a SHA-256 counter-mode mask off an e-paper framebuffer, and read
the flag off the rendered display.

## 1. Artifact

`artifact.zip` contains:

```
README.md          challenge description (SSD1680 hint, "framebuffer not in the clear")
capture.vcd        the tap: six single-bit signals, one combined timeline
logo/hz-logo.png   banner
```

`capture.vcd` is a plain-text [VCD](https://en.wikipedia.org/wiki/Value_change_dump)
(Value Change Dump), timescale `1ns`. It declares six `wire` signals:

| Signal     | Bus | Role                                        | VCD symbol |
|------------|-----|---------------------------------------------|------------|
| `i2c_sda`  | I2C | data                                        | `!`        |
| `i2c_scl`  | I2C | clock                                       | `"`        |
| `spi_sclk` | SPI | clock                                       | `#`        |
| `spi_mosi` | SPI | data (kiosk → display)                       | `$`        |
| `spi_cs`   | SPI | chip select, active low                      | `%`        |
| `spi_dc`   | SPI | data/command select (0 = command, 1 = data)  | `&`        |

The symbol→name mapping comes from the `$var` lines in the VCD header; the
single-character identifiers (`!`, `"`, `#`, …) are what the value-change lines
reference.

### Reading a VCD by hand

A VCD is just timestamped bit changes. Lines look like:

```
#25000        <- advance the global clock to t=25000 ns
0!            <- set signal `!` (i2c_sda) to 0
1"            <- set signal `"` (i2c_scl) to 1
```

A ~50-line Python parser walks this list once, tracking the last value of every
signal, and decodes both buses. You do **not** need GTKWave/PulseView — a text
parser is faster and fully scriptable.

## 2. Step 1 — Keypad (I2C): recover what the human typed

I2C framing on these two wires:

- **START**: `i2c_sda` falls (1→0) **while `i2c_scl` is high**.
- **STOP**: `i2c_sda` rises (0→1) **while `i2c_scl` is high**.
- **Data bit**: sample `i2c_sda` on every **rising edge of `i2c_scl`** between
  START and STOP. Group 8 bits (MSB first) + 1 ACK bit into a byte.

Decoding every transaction yields a two-byte write per keystroke:

- **byte 0** = address + R/W. In this capture it is always `0xbe`
  → 7-bit slave address `0x5f`, R/W bit `0` (write). Every keypress is a
  single-byte I2C write to the keypad controller at `0x5f`.
- **byte 1** = the ASCII keystroke itself (`0x0D` = Enter).

Concatenating byte 1 of every transaction spells the passphrase, terminated by
Enter:

```
Typed: PARITYWIRE<ENTER>
key = b"PARITYWIRE"
```

This is the **human signature**, and — as Step 3 shows — it is also the
decryption key for the framebuffer.

## 3. Step 2 — Display (SPI): reassemble the framebuffer

SPI mode-0 decode:

- A transfer begins when `spi_cs` goes **low** and ends when it goes **high**.
- While `spi_cs` is low, sample `spi_mosi` on every **rising edge of `spi_sclk`**.
- Group 8 sampled bits (MSB first) into a byte; tag each byte with the current
  value of `spi_dc` (`0` = command, `1` = data).

The display speaks the real, documented **SSD1680** e-paper command set. The
relevant RAM-addressing commands are:

| Cmd    | Name                | Data bytes                          |
|--------|---------------------|-------------------------------------|
| `0x44` | set RAM X window    | `[x0, x1]`                          |
| `0x45` | set RAM Y window    | `[y0lo, y0hi, y1lo, y1hi]` (LE u16) |
| `0x4E` | set current X        | `[x]`                               |
| `0x4F` | set current Y        | `[ylo, yhi]` (LE u16)               |
| `0x24` | `WRITE_RAM`         | data bytes → framebuffer            |

(Plus housekeeping: `0x12` SW_RESET, `0x01` DRIVER_OUTPUT_CONTROL,
`0x11` DATA_ENTRY_MODE, `0x22`/`0x20` display refresh.)

### The address-window trap

For this capture the windows are **X = 0x00..0x18 = 25 bytes (200 px wide)** and
**Y = 0..23 = 24 rows**, so the framebuffer is `25 × 24 = 600` bytes
(`200 × 24` pixels). The `WRITE_RAM` bursts come in this order on the wire:

| Burst (transfer idx) | `0x24` data len | placed at (curX,curY) | content        |
|----------------------|-----------------|------------------------|----------------|
| 7                    | 600             | (0, 0)                 | 600 **zeros** → clears the whole RAM |
| 12                   | 300             | (0, 12)                | encrypted → **lower half (rows 12–23)** |
| 17                   | 300             | (0, 0)                 | encrypted → **upper half (rows 0–11)** |

> ⚠️ **The lower half is transmitted *before* the upper half.** Wire order is
> *not* image order. You **must** replay the `0x44/0x45/0x4E/0x4F` commands to
> place each `WRITE_RAM` byte at its true RAM address (current `y*width + x`,
> incrementing `x`, wrapping `x` back to `x0` and advancing `y` when `x > x1`).
> A later write to the same cell always wins, so the final ciphertext ends up in
> its logical position. Naïve concatenation of the bursts in arrival order is
> **wrong** and produces garbage.

After honoring the windows you have a contiguous 600-byte ciphertext array.

## 4. Step 3 — Strip the SHA-256 counter-mode mask

The README warns "the framebuffer itself is not sent in the clear." The title
**Countersign** and the recovered passphrase both point at a SHA-256
**counter-mode** keystream keyed by the typed passphrase:

```
keystream = SHA256(b"PARITYWIRE" + (0).to_bytes(4,"big"))
          || SHA256(b"PARITYWIRE" + (1).to_bytes(4,"big"))
          || ...                                # each block = 32 bytes
plaintext[i] = ciphertext[i] XOR keystream[i]    # row-major framebuffer order
```

### The tell (instant confirmation)

The top-left of the notice is blank, so the first 32 plaintext bytes are all
`0x00`. With an XOR mask, `cipher = plaintext XOR mask = 0 XOR mask = mask`.
Therefore the **first 32 ciphertext bytes literally equal
`SHA256(b"PARITYWIRE" + (0).to_bytes(4,"big"))`**, byte-for-byte. If you compute
that digest and it matches `ciphertext[:32]`, the construction (key + counter
endian + block size) is confirmed before you decrypt a single pixel. (Verified
on this capture: match is exact.)

### Correctness proof

After XOR, **431 of 600** plaintext bytes are `0x00` (blank display
background). The remaining 169 non-zero bytes form clean 5×7-font glyph columns —
exactly the structure of rendered text, not noise.

## 5. Step 4 — Render and read the display

The framebuffer is a 1-bpp bitmap: **one byte = 8 horizontal pixels, MSB first;
a set bit (1) = black ink, an unset bit (0) = background.** Render row-major
into a `200×24` image (optionally upscale 4× for legibility).

The decrypted notice shows the flag in a 5×7 font. Decoding the 33 glyph
segments (using the pixel columns to disambiguate look-alikes) gives the flag.
Example glyph discriminations that matter:

- `c` vs `o`/`e`: middle row is `#....` (single left stroke), not `#...#`;
  no `####.` middle bar → not `e`.
- `g`: x-height start **plus** a descender hook; a `9` would start at cap height.
- `f`: ` ### / #   # / #    / #### / #` (descender on the left).
- `m`: x-height `# ## / # # # / #   #`, not a cap-height `W`.

The display literally reads:

```
***REDACTED***
```

## 6. Full solver

This single self-contained script reproduces the entire solve. It depends only
on `Pillow` (`pip install Pillow`) and the `capture.vcd` from the artifact.

```python
#!/usr/bin/env python3
"""Countersign solver.

Parses the VCD capture, recovers the I2C keypad passphrase, follows the
SSD1680 address-window commands to reassemble the SPI framebuffer, removes the
SHA-256 counter-mode mask keyed with the passphrase, and renders the flag.
"""
from hashlib import sha256
from pathlib import Path
from PIL import Image

VCD = Path("capture.vcd")

# Symbols assigned in the VCD header.
I2C_SDA, I2C_SCL = "!", '"'
SPI_CLK, SPI_MOSI, SPI_CS, SPI_DC = "#", "$", "%", "&"
known_symbols = {I2C_SDA, I2C_SCL, SPI_CLK, SPI_MOSI, SPI_CS, SPI_DC}


def read_events(path):
    """Return (time, signal, value) for every single-bit change."""
    now = 0
    events = []
    for line in path.read_text().splitlines():
        if line.startswith("#"):
            now = int(line[1:])
        elif len(line) >= 2 and line[0] in "01" and line[1] in known_symbols:
            events.append((now, line[1], int(line[0])))
    return events


events = read_events(VCD)


# ---------------- I2C ----------------
# Start = SDA falls while SCL high; Stop = SDA rises while SCL high.
# Sample SDA on every SCL rising edge; 8 data bits + 1 ACK per byte.
state = {I2C_SDA: 1, I2C_SCL: 1}
active = False
bits = []
i2c_transactions = []

for _, signal, value in events:
    if signal not in state:
        continue
    old = state[signal]
    state[signal] = value

    if signal == I2C_SDA and state[I2C_SCL] == 1:
        if old == 1 and value == 0:          # START
            if active and bits:
                i2c_transactions.append(bits)
            bits = []
            active = True
        elif old == 0 and value == 1:        # STOP
            if active and bits:
                i2c_transactions.append(bits)
            bits = []
            active = False
    elif signal == I2C_SCL and old == 0 and value == 1 and active:
        bits.append(state[I2C_SDA])


def i2c_bytes(transaction):
    result = []
    for pos in range(0, (len(transaction) // 9) * 9, 9):
        data_bits = transaction[pos:pos + 8]
        value = sum(bit << (7 - index) for index, bit in enumerate(data_bits))
        result.append(value)
    return result


decoded_i2c = [i2c_bytes(tx) for tx in i2c_transactions]
typed = bytes(tx[1] for tx in decoded_i2c if len(tx) >= 2)  # byte0 = addr+R/W
key = typed.rstrip(b"\r")
print("Typed:", typed.replace(b"\r", b"<ENTER>").decode())


# ---------------- SPI ----------------
# Mode 0: sample MOSI on SCL rising edge while CS low; group into bytes.
state = {SPI_CLK: 0, SPI_MOSI: 0, SPI_CS: 1, SPI_DC: 0}
bits = []
current_transfer = []
spi_transfers = []

for _, signal, value in events:
    if signal not in state:
        continue
    old = state[signal]
    state[signal] = value

    if signal == SPI_CS and old == 1 and value == 0:
        bits = []
        current_transfer = []
    elif signal == SPI_CS and old == 0 and value == 1:
        if current_transfer:
            spi_transfers.append(current_transfer)
        bits = []
        current_transfer = []
    elif signal == SPI_CLK and old == 0 and value == 1 and state[SPI_CS] == 0:
        bits.append(state[SPI_MOSI])
        if len(bits) == 8:
            value = sum(bit << (7 - index) for index, bit in enumerate(bits))
            current_transfer.append((state[SPI_DC], value))
            bits = []


# Follow the SSD1680 address windows. The final ciphertext lands in its logical
# RAM positions regardless of the burst order on the wire (later write wins).
x0 = x1 = y0 = y1 = current_x = current_y = 0
width_bytes, height = 25, 24
ciphertext = [None] * (width_bytes * height)

for transfer in spi_transfers:
    command_bytes = [value for dc, value in transfer if dc == 0]
    data = [value for dc, value in transfer if dc == 1]
    if not command_bytes:
        continue
    command = command_bytes[0]

    if command == 0x44:                     # X window
        x0, x1 = data
    elif command == 0x45:                   # Y window, little endian
        y0 = data[0] | (data[1] << 8)
        y1 = data[2] | (data[3] << 8)
    elif command == 0x4E:                   # current X
        current_x = data[0]
    elif command == 0x4F:                   # current Y
        current_y = data[0] | (data[1] << 8)
    elif command == 0x24:                   # WRITE_RAM
        for value in data:
            ciphertext[current_y * width_bytes + current_x] = value
            current_x += 1
            if current_x > x1:
                current_x = x0
                current_y += 1

assert all(value is not None for value in ciphertext)
ciphertext = bytes(ciphertext)


# SHA-256 counter-mode keystream, XOR decrypt.
stream = b"".join(
    sha256(key + counter.to_bytes(4, "big")).digest()
    for counter in range((len(ciphertext) + 31) // 32)
)
framebuffer = bytes(a ^ b for a, b in zip(ciphertext, stream))
print("zero bytes:", sum(1 for v in framebuffer if v == 0), "/", len(framebuffer))


# One byte = eight horizontal pixels, MSB first; set bit = black.
image = Image.new("1", (width_bytes * 8, height), 1)
for y in range(height):
    for byte_x in range(width_bytes):
        value = framebuffer[y * width_bytes + byte_x]
        for bit_index in range(8):
            bit = (value >> (7 - bit_index)) & 1
            image.putpixel((byte_x * 8 + bit_index, y), 0 if bit else 1)

image.resize((800, 96)).save("recovered.png")
print("Saved recovered.png")
```

## 7. Reproduce

```bash
# from the directory containing the extracted README.md + capture.vcd
pip install Pillow            # only dependency
python3 solve.py
# Typed: PARITYWIRE<ENTER>
# zero bytes: 431 / 600
# Saved recovered.png          <- open this; the flag is printed on the display
```

The `recovered.png` (upscaled 4×) shows the flag in a 5×7 font. The exact flag
text is what the counterpart's e-paper notice displayed — submit it verbatim
(including the `HZ{***REDACTED***}` wrapper).

## 8. Pitfalls & dead ends

- **Do not probe the live host.** Path scanning, vhost guessing, or HTTP
  request smuggling against `countersign-*.challenge.2026.haruulzangi.mn` is a
  dead end (the SSO edge blocks direct fetch anyway). The hosted endpoint only
  serves `artifact.zip`; the rest is pure offline forensics on the VCD.
- **Honor the SSD1680 address windows.** Concatenating the `WRITE_RAM` bursts in
  wire order (clear → lower half → upper half) scrambles the image, because the
  lower half is sent first. Only replaying `0x44/0x45/0x4E/0x4F` places each
  byte correctly.
- **Use the right pixel bit-order.** One byte = 8 horizontal pixels, **MSB
  first**, set bit = black. LSB-first or inverted polarity yields mirrored/
  inverted glyphs that OCR badly.
- **The flag is the literal display text.** Earlier wrong submissions rearranged
  the words ("countersigned by PARITYWIRE"); the correct answer is simply the
  text the counterpart's display shows after decryption.
- **Keystream tell first.** Before rendering, confirm
  `ciphertext[:32] == SHA256(key + (0).to_bytes(4,"big"))`. If it matches, the
  key, counter width, and endian choice are all correct — no guessing left.

## Key takeaways

- A VCD is just timestamped bit changes; a ~50-line parser decodes I2C + SPI with
  no GUI tooling.
- I2C framing (START/STOP on SDA vs. SCL) and SPI mode-0 sampling are simple
  once you sample on the correct clock edge.
- Display controllers keep their own RAM address counters; replay the
  address-window commands to reconstruct the true framebuffer when data arrives
  out of order ("later write wins").
- A keystream that leaves blank (zero) plaintext regions unchanged leaks
  itself — the visible "random" bytes over a blank area *are* the keystream,
  confirming the construction instantly.