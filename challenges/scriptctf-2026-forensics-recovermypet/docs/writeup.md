# RecoverMyPet — writeup

**Flag:** `***REDACTED***`

> Forensics, 476 pts. Attachment: `images.zip` (36 PNG tiles, each 60×60, RGB).
> Author hint: *"this is all i have left."*

---

## 0. TL;DR of the solve path

1. Unzip → 36 tiles named `a_b.png` (e.g. `17_11.png`), each 60×60.
2. Read each tile's EXIF `ImageDescription`:
   `i once had a cat, u know. but this crazy scientist took my cat and turned it into a donut N times and i cant find my cat anymore! (A/B)`
   → `N` = number of iterations, `(A,B)` = grid cell (both in `[1,6]`).
3. Recognize "cat → donut N times" = **Arnold's Cat Map** (generalized), with the
   file-name pair `(a,b)` as the map parameters. The grid is 6×6 = 36 tiles.
4. **Descramble each tile** with the generalized cat-map **inverse**, applied `N`
   times with the **pull** convention (see §2 — the sign convention is THE trap).
5. **Assemble** the 36 tiles on a 6×6 grid (`row = A-1`, `col = B-1`) → 360×360 image.
   A diagonal staircase of tiles (rows 1–4, cols 1–6) carries **red ink**.
6. **Mask the red ink** (`R>160 & R-G>80 & R-B>80`), **deskew** the strip to horizontal
   by minimizing ink-band height (angle ≈ −147.76°), **flip 180°** so it reads L→R.
7. Read the glyphs (mind `o`/`0`, `1`/`l`, `}`/`3`) → flag `***REDACTED***`.

---

## 1. What the challenge is

* `images.zip` contains 36 PNGs named `a_b.png` where `a,b` are **coprime**
  (e.g. `1_1, 1_2, 2_1, 2_3, 3_5, 5_8, 7_4, 7_11, 11_7, 11_17, …, 73_97`).
* Every tile is 60×60 RGB with an EXIF `ImageDescription` field, e.g. for
  `17_11.png`:
  > `i once had a cat, u know. but this crazy scientist took my cat and turned it into a donut 21 times and i cant find my cat anymore! (1/2)`

  Parse two numbers out of it:
  * `N` = the integer before `times` (here `21`).
  * `(A/B)` at the very end (here `1/2`) — both `A` and `B` always lie in `[1,6]`,
    i.e. a 6×6 grid coordinate.

* Googling **cat + donut + image transformation** → **Arnold's Cat Map**, a toroidal
  (donut-topology) pixel permutation. "transformed into a donut N times" = the map
  was iterated `N` times to scramble the tile. `(a,b)` from the file name are the
  **parameters of the generalized** Arnold map (coprime so the map is a bijection
  mod 60). `(A,B)` is where the tile sits in the 6×6 reassembly grid.

> **Why per-file parameters?** The *standard* Arnold map (a=1, b=1) only descrambles
> `1_1.png`. Every other tile needs its own `(a,b)` from its file name. The
> `(A/B)` EXIF tail is only used for reassembly, NOT for the map parameters.

---

## 2. The scramble / descramble (READ CAREFULLY — this is the trap)

### 2.1 The exact map matrix (NOTE THE MINUS SIGNS)

The challenge author's generalized cat map for parameters `(a,b)` is

```
       ┌ 1    -b ┐
  S =  │        │      (mod 60),    det(S) = 1
       └ -a  1+ab┘
```

**This is NOT the textbook form `[[1,a],[b,1+ab]]`.** The off-diagonal signs are
**negated**. If you use the textbook `+a,+b` form the tiles stay scrambled and you
will burn turns going in circles — this is the single biggest failure mode.

Because `det(S)=1`, the integer inverse is

```
          ┌ 1+ab   b ┐
  S⁻¹  =  │         │      (mod 60)
          └  a     1 ┘
```

(Check: `S · S⁻¹ = I mod 60`.)

### 2.2 Scramble vs descramble

* The author **scrambled** by applying `S` forward `N` times (pull convention,
  see below) → `S^N`.
* To **descramble**, apply the inverse `N` times → `D = (S⁻¹)^N = S^(-N) mod 60`,
  with the **pull** convention:

```
  out[r,c] = img[ (D · [r,c]ᵀ) mod 60 ]          # PULL (gather)
```

Equivalently (push/pull duality), `descramble == apply S^N with PUSH`:
`out[(S^N · [r,c]) mod 60] = img[r,c]`. Either formulation gives identical results.

> **Pull, not push, for the descramble gather.** Mixing up push/pull is the second
> failure mode. If your output looks like noise, you almost certainly used the
> textbook matrix `[[1,a],[b,1+ab]]` **or** the wrong push/pull direction. The two
> correct, verified recipes are:
> * `D = (S⁻¹)^N mod 60`, then `out[r,c] = img[(D·[r,c]) mod 60]`  ← recommended
> * `P = S^N mod 60`, then `out[(P·[r,c]) mod 60] = img[r,c]`

### 2.3 Matrix power

Compute `D = (S⁻¹)^N mod 60` by **fast exponentiation** of 2×2 integer matrices
(no floats, take `% 60` after every multiply). `N` can be up to ~666, so this is
trivial. Because the map has finite period `P` (depends on `a,b,N=60`), you can
also reduce `N mod P` first — e.g. for `a=5,b=8` the period is 20 and `N=180≡0`,
so that tile is a no-op (scrambling did nothing). Don't rely on this; just raise
the matrix to the full `N`.

### 2.4 Reference descramble (Python, verified to reproduce all 36 tiles)

```python
import numpy as np
from PIL import Image

N = 60   # tile side; also the modulus

def mat_pow(M, p, mod):
    R = np.eye(2, dtype=object)
    B = M.astype(object)
    p = int(p)
    while p > 0:
        if p & 1:
            R = (R @ B) % mod
        B = (B @ B) % mod
        p >>= 1
    return R.astype(np.int64)

def apply_pull(img, D, mod=N):
    # out[r,c] = img[(D·[r,c]) mod 60]
    h, w = img.shape[:2]
    rr, cc = np.meshgrid(np.arange(h), np.arange(w), indexing='ij')
    coords = np.stack([rr.ravel(), cc.ravel()], axis=0)        # 2 × HW
    new = (D @ coords) % mod
    out = np.zeros_like(img)
    out[coords[0], coords[1]] = img[new[0], new[1]]
    return out

def descramble(img, a, b, n):
    Sinv = np.array([[1 + a*b, b],     # = S⁻¹,  S=[[1,-b],[-a,1+ab]]
                     [a,       1]], dtype=np.int64)
    D = mat_pow(Sinv, n, N)
    return apply_pull(img, D, N)
```

A correct descramble is easy to **self-check**: a properly descrambled tile is
*smooth* (neighbouring pixels rarely differ much), while a scrambled tile is
high-frequency noise. Quantitatively, `sum(|Δx|+|Δy|)` over the 60×60 tile drops
by an order of magnitude (e.g. `1_1.png`: 23794 → 6889). If a tile's smoothness
does **not** drop, you have the wrong matrix or the wrong push/pull direction.

---

## 3. Reassemble the grid

Each tile's EXIF ends with `(A/B)`. Both `A` and `B` ∈ `[1,6]`, giving a 6×6 grid.
Map them to the canvas as

```
row = A - 1,  col = B - 1        # 0-indexed
canvas[row*60:(row+1)*60, col*60:(col+1)*60] = descrambled_tile
```

→ a 360×360 RGB image.

Only a **diagonal staircase** of tiles carry red ink (the rest are background).
The ink tiles are, with their red-pixel counts:

```
(A,B) tile       red px
(1,1) 43_37.png    361
(1,2) 17_11.png    406
(1,3) 1_1.png       16   (tail of a glyph)
(2,2) 61_53.png    205
(2,3) 41_59.png    608
(2,4) 9_13.png     120
(3,4) 13_19.png    308
(3,5) 59_41.png    410
(3,6) 23_17.png     10   (tail)
(4,5) 31_23.png    148
(4,6) 29_19.png    609
```

So the flag is a single red-ink line of text running diagonally from the (1,1)
corner down to the (4,6) corner. The ink bounding box inside the 360×360 canvas
spans roughly y∈[17,231], x∈[10,343] (≈ 214 px tall × 333 px wide) — i.e. a
slanted strip, not axis-aligned. (Rows 5–6 and the off-staircase cells are empty.)

---

## 4. Extract & deskew the red-ink strip

### 4.1 Red-ink mask

The flag ink is a saturated red on a light background:

```python
R = grid[...,0].astype(int); G = grid[...,1].astype(int); B = grid[...,2].astype(int)
mask = (R > 160) & (R - G > 80) & (R - B > 80)
ink  = np.where(mask, 0, 255).astype(np.uint8)   # black-on-white binary
```

### 4.2 Deskew by minimizing ink-band height

The strip is rotated ~33° from horizontal. To find the exact angle that makes it
horizontal, **rotate the binary ink image through every angle and keep the one
that minimizes the row-extent (height) of the ink** — when the text is level, its
vertical extent is smallest (≈ the glyph height, ~40 px).

```python
from scipy.ndimage import rotate
best = None
for ang in np.arange(-170, 170, 0.5):           # coarse
    r = rotate(ink.astype(float), ang, reshape=True, order=1,
               mode='constant', cval=255)
    ys, _ = np.where(r < 128)
    if len(ys) == 0: continue
    h = ys.max() - ys.min()
    if best is None or h < best[0]:
        best = (h, ang)
# refine around best[1] with step 0.05 → converges to ≈ -147.76°
ang = -147.7575
desk = rotate(ink.astype(float), ang, reshape=True, order=1,
              mode='constant', cval=255).astype(np.uint8)
```

The winning angle is **≈ −147.7575°**. (Why such an odd number? −147.76° ≡
+32.24° mod 180°, i.e. the text baseline is tilted ~32.24° up from horizontal;
rotating by −147.76° levels it and the 180° part just orients it.)

### 4.3 Flip 180° so text reads left-to-right

After the deskew, the glyphs are level but mirrored/back-to-front. Apply a 180°
flip (`np.flipud(np.fliplr(desk))`) to get normal left-to-right reading order.

Then crop to the ink bounding box and you have a clean ~40 px tall, ~385 px wide
binary text strip ready to read.

---

## 5. Reading the flag & disambiguating glyphs

The strip spells the challenge flag. Several glyphs are visually ambiguous at
60-px tile scale; resolve them by **glyph geometry**, not by guessing:

* **`o` vs `0`**: lowercase `o` sits at x-height (glyph height ≈ 10–13 px),
  while the digit `0` is taller (≈ 15 px, matching the other digits). Round
  glyphs at x-height → `o`; taller round glyphs → `0`.
* **`1` vs `l`**: the digit `1` has a top flag + base bar; lowercase `l` is a
  plain stem. Compare against an unambiguous `1` rendered earlier in the same
  strip (e.g. any digit `1` from the numeric/letter mix) and match the shape.
* **`}` vs `3`**: the closing brace `}` drops **far below the baseline** (height
  ≈ 25 px vs 15 px for digits) and has the two brace hooks; `3` stays within
  digit height and has rounded bowls.
* **`$` vs `S` / `5`**: `$` has the vertical stroke crossing two S-curves;
  confirm against the rendering.

Also cross-check the result against the flag format: an opening brace appears
right after the 3rd–9th character (the `CTF`-style prefix), and the string must
**end** with `}`. If your candidate ends in `3` or lacks the closing brace,
re-examine the last glyph (it is almost certainly `}`).

Putting it together yields the flag:

```
***REDACTED***
```

---

## 6. End-to-end solver outline

```python
import re, numpy as np, os
from PIL import Image
from PIL.ExifTags import TAGS
from scipy.ndimage import rotate

N = 60

def load_tiles(dir='.'):
    out = []
    for f in sorted(os.listdir(dir)):
        if not f.endswith('.png'): continue
        a, b = map(int, f[:-4].split('_'))
        im = Image.open(os.path.join(dir, f))
        desc = im.getexif().get(next(k for k,v in TAGS.items() if v=='ImageDescription'), '')
        n  = int(re.search(r'donut (\d+) times', desc).group(1))
        A, B = map(int, re.search(r'\((\d+)/(\d+)\)', desc).groups())
        out.append((f, a, b, n, A, B, np.array(im)))
    return out

def mat_pow(M, p, mod):
    R = np.eye(2, dtype=object); B = M.astype(object); p = int(p)
    while p:
        if p & 1: R = (R @ B) % mod
        B = (B @ B) % mod; p >>= 1
    return R.astype(np.int64)

def descramble(img, a, b, n):
    Sinv = np.array([[1+a*b, b],[a, 1]], dtype=np.int64)   # S⁻¹ ; S=[[1,-b],[-a,1+ab]]
    D = mat_pow(Sinv, n, N)
    h, w = img.shape[:2]
    rr, cc = np.meshgrid(np.arange(h), np.arange(w), indexing='ij')
    coords = np.stack([rr.ravel(), cc.ravel()], 0)
    new = (D @ coords) % N
    o = np.zeros_like(img); o[coords[0], coords[1]] = img[new[0], new[1]]
    return o

tiles = load_tiles('.')

# 1) descramble + assemble 6x6 grid (row=A-1, col=B-1)
grid = np.zeros((6*N, 6*N, 3), dtype=np.uint8)
for f, a, b, n, A, B, img in tiles:
    grid[(A-1)*N:A*N, (B-1)*N:B*N] = descramble(img, a, b, n)

# 2) red-ink mask
R, G, B = (grid[...,c].astype(int) for c in range(3))
mask = (R > 160) & (R - G > 80) & (R - B > 80)
ink  = np.where(mask, 0, 255).astype(np.uint8)

# 3) deskew to level (minimize ink-band height), then 180° flip
ang = -147.7575
desk = rotate(ink.astype(float), ang, reshape=True, order=1,
              mode='constant', cval=255).astype(np.uint8)
desk = np.flipud(np.fliplr(desk))

ys, xs = np.where(desk < 128)
strip = desk[ys.min():ys.max()+1, xs.min():xs.max()+1]
Image.fromarray(strip).save('flag_strip.png')   # read by eye / OCR
```

Run, then read `flag_strip.png`. Result: `***REDACTED***`.

---

## 7. Key pitfalls (why this is hard for an automated solver)

1. **Wrong cat-map sign.** The map is `[[1,-b],[-a,1+ab]]`, *not* the textbook
   `[[1,a],[b,1+ab]]`. Self-check: a descrambled tile must be *smooth* (neighbour
   diffs drop ~4×). If it isn't, swap the matrix, not the threshold.
2. **Push vs pull.** Descramble = pull with `S^(-N)` (`out[r,c]=img[(D·[r,c]) mod 60]`),
   equivalently push with `S^N`. Don't mix them.
3. **Per-tile `(a,b)`.** Each tile uses its own file-name parameters; only `1_1.png`
   works with the bare standard map.
4. **`(A,B)` is reassembly position, not map parameters.** Map parameters come from
   the file name `a_b.png`.
5. **Deskew.** The text is rotated ~32°; you must deskew (minimize ink-band height
   → ≈ −147.76°) and 180°-flip before reading, or the glyphs are unreadable.
6. **Glyph disambiguation.** `o`/`0`, `1`/`l`, `}`/`3` look similar at 60-px tile
   scale; resolve by glyph height and shape (see §5).