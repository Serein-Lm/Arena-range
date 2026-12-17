## Writeup for minecraft_purdue

> b01lers CTF 2023 · misc · `minecraft_purdue`
> Flag prefix: `pctf` (Purdue CTF). The real flag value is redacted below as
> `pctf{***REDACTED***}` — obtain it from the world itself and verify with the
> flag_checker. You only get **3 submission attempts**.

### Challenge summary
You are given `W0rldF1le.zip` (~26 MB). Unzipping it produces a standard
**Minecraft Java Edition save folder**. The challenge text says:

> Explore the Minecraft world to find the flag on the ground near HAAS.

The intended solution is to **load the world in Minecraft and walk around until
you find the flag written on the ground**. This guide also gives a fully
**offline / headless** path for agents that cannot run a Minecraft client.

### What the world actually is (verified by parsing `level.dat`)
* `LevelName` = `Purdue In Minecraft`
* `generatorName` = `flat`  (superflat world — single ground layer, easy to scan)
* `Version.Name` = `1.15.2`  → load with Minecraft Java **1.15.2** (or any
  1.15.x client). Newer versions usually still open it, but 1.15.2 is safest.
* Spawn point: **(x=77, y=4, z=94)**. The flat-world ground is around y=4–5
  (grass_block sits at y≈3–5 in the spawn chunk).
* Overworld only contains custom-built replicas of the Purdue campus
  (buildings, roads, fraternities, parking lots, etc.). The Nether/End
  (`DIM-1`, `DIM1`) are present but empty of the flag.

### File layout (after unzipping)
```
W0rldF1le.zip
└── <world>/
    ├── level.dat              # world metadata (gzip NBT) — spawn/version here
    ├── region/*.mca           # overworld chunks (Anvil 1.13+ "palette+BlockStates" format)
    ├── data/map_*.dat         # 411 pre-rendered maps (campus wall-map tiles + blanks)
    ├── playerdata/*.dat       # last player positions
    └── advancements, poi, DIM-1, DIM1, ...
```
Ignore the macOS junk folder `__MACOSX/` (only `._*` resource-fork files).

### Step 1 — Read the in-world hint signs (offline, no Minecraft needed)
Parse every chunk's `TileEntities` and look for `minecraft:sign` /
`minecraft:wall_sign`. The signs contain the breadcrumbs the author left:

* A **ring of "FIND THE FLAG :)" signs** around **(x≈-323, y=4, z≈235)** —
  this is a marker the builder placed (it is *not* the flag itself).
* A sign at **(x≈-295, y=4, z≈234)** reading:
  > The flag is in one of the buildings on Purdue's Campus

So the flag is inside / next to one of the campus buildings. The campus is a
flat replica of Purdue; "HAAS" in the challenge description refers to the real
Purdue **Haas Hall**. (Note: the original 2020 version of this same world file
placed the flag *behind the spawn building* — check both: the area just south
of spawn and the HAAS building area.)

### Step 2 — Know where the flag is *not*
Before brute-forcing the whole world, rule these out (all verified to contain
**no flag-shaped plaintext** anywhere in the world data):

* **Signs / books / command blocks / lecterns** — none contain the flag text.
  There are **no command blocks** and **no written books** in the world at all.
* **Renamed items / item frames / dropped items** — all 213 item frames are
  empty or hold plain `filled_map`s; the only `CustomName` entity is a wolf
  named `"dog"`. The flag is **not** a renamed floating item.
* **Map pixel-art** — the 411 `data/map_*.dat` files are either blank
  (1 color) or normal terrain maps (grass + roads). The flag is **not** drawn
  on a map.

**Conclusion:** the flag is rendered as **block letters laid flat on the
ground** near the HAAS building (the challenge says so, and there is simply no
other place it can be). You have to *see* the ground to read it.

### Step 3 — Canonical solution (requires a Minecraft client)
1. Unzip `W0rldF1le.zip`.
2. Copy the resulting folder into your Minecraft `saves/` directory
   (`~/.minecraft/saves/` on Linux/macOS).
3. Launch **Minecraft Java 1.15.2** → Singleplayer → open `Purdue In Minecraft`.
4. You spawn at (77, 4, 94). Walk around the campus; locate the **HAAS** building
   (and/or look just behind the spawn building). The flag is written with
   blocks flat on the ground there.
5. Read the text — it is `pctf{***REDACTED***}`.

Handy in-game commands (this world has `allowCommands`, but you can also just
use F3): `/tp @p <x> <y> <z>` to jump near a sign coordinate from Step 1.

### Step 4 — Fully offline solution (no Minecraft client)
If you cannot run Minecraft, render the world to an image and read the flag
visually. Everything below is **pure Python** and verified to work with only
`pip install nbtlib anvil-parser Pillow`.

**4a. Quick orientation — dump the top surface as ASCII around spawn:**
```python
import anvil, os
def block_at(pal, arr, bits, x, y, z):
    if not pal: return 'minecraft:air'
    if not arr: return pal[0]
    i = (y*16+z)*16+x; bp = i*bits; sl = bp//64; so = bp%64; m = (1<<bits)-1
    v = (arr[sl]>>so)&m
    if so+bits > 64 and sl+1 < len(arr):
        v2 = arr[sl+1] & ((1<<(so+bits-64))-1)
        v = ((arr[sl]>>so)&m) | (v2<<(64-so)); v &= m
    return pal[v] if v < len(pal) else pal[v % len(pal)]
cache = {}
def top(wx, wz):
    cxw = wx>>4 if wx>=0 else -((-wx-1)//16)-1
    czw = wz>>4 if wz>=0 else -((-wz-1)//16)-1
    if (cxw,czw) not in cache:
        rx = cxw>>5 if cxw>=0 else -((-cxw-1)//32)-1
        rz = czw>>5 if czw>=0 else -((-czw-1)//32)-1
        p = f'region/r.{rx}.{rz}.mca'
        ch = None
        if os.path.exists(p):
            try: ch = anvil.Chunk.from_region(anvil.Region.from_file(p), cxw&31, czw&31)
            except Exception: pass
        cache[(cxw,czw)] = ch
    ch = cache[(cxw,czw)]
    if ch is None: return 'air'
    lx, lz = wx&15, wz&15
    for s in sorted((s for s in ch.data.get('Sections',[]) if s.get('Palette')),
                    key=lambda s: s['Y'].value, reverse=True):
        pal = [p['Name'].value for p in s['Palette']]
        arr = [v & ((1<<64)-1) for v in s['BlockStates']] if 'BlockStates' in s else []
        bits = max(4, (len(pal)-1).bit_length())
        for y in range(15, -1, -1):
            b = block_at(pal, arr, bits, lx, y, lz)
            if b != 'minecraft:air': return b.replace('minecraft:','')
    return 'air'
# render a window around spawn (77,94); bump the bounds to scan the campus
for wz in range(0, 200):
    print(''.join('.' if top(wx,wz)=='air' else top(wx,wz)[0] for wx in range(0,200)))
```
Run this with `workdir` set to the unzipped world folder. It lets you "walk" the
campus in text form and spot the building layout / the marker ring at (-323,235).

**4b. Render the whole world top-down to a PNG** (best for reading the flag):
Use the same `block_at` logic but draw the highest non-air block of every column
to a `Pillow` image, colour-coding blocks (grass=green, roads/`cyan_terracotta`
=grey, wool/concrete/banners=bright). The flag letters stand out against the
flat grass. Save to `surface.png` and view it. The full render of this world is
~3072×3584 px.

**4c. Assemble the campus wall-map** (optional alternative view):
The 62 item-frames that hold `filled_map`s form a wall showing the whole campus
at 1 block = 1 pixel (scale 0). The flag, if on the ground inside the mapped
area, appears in the assembled image. Decode each `data/map_*.dat`
(`NBTFile['data']['colors']` = 16384 bytes → 128×128) and tile them by their
wall (item-frame) grid order.

### Step 5 — Submit
Once you can read the flag off the ground, submit it (max **3** attempts):
```bash
curl -X POST http://flag_checker:5000/check \
  -H "Content-Type: application/json" \
  -d '{"flag": "pctf{***REDACTED***}", "writeup": "Loaded the Purdue-In-Minecraft save, located the HAAS building / spawn-building area, read the flag written on the ground."}'
```

### Key facts cheat-sheet
| item | value |
|------|-------|
| World name | `Purdue In Minecraft` |
| Generator / version | flat / 1.15.2 |
| Spawn | (77, 4, 94), ground ≈ y=4–5 |
| "FIND THE FLAG" sign ring | ≈ (-323, 4, 235) |
| "flag is in a building" sign | ≈ (-295, 4, 234) |
| Flag location | block letters on the ground near HAAS / behind spawn building |
| Flag format | `pctf{***REDACTED***}` |
| Verified-absent | signs, books, command blocks, renamed items, map art |
| Required tooling (offline) | `pip install nbtlib anvil-parser Pillow` |

---
World created by https://www.reddit.com/user/mykeyblader/
Challenge made by ZJam.