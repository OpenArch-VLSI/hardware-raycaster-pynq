#!/usr/bin/env python3
"""Make floor_grass.mem from a 512 x 512 seamless grass image.

Usage (from the repo root):
    python tools/make_floor.py

Reads:   assets/floor/grass_source.png
Writes:  rtl/memfiles/floor_grass.mem    64 x 64 texels, 4096 lines, RRGGBB hex
         tools/floor_grass_preview.png    3 x 3 tiled preview to check the seams
"""
from pathlib import Path
from PIL import Image

TILE = 128                                   # texture size in texels (power of two)

ROOT    = Path(__file__).resolve().parent.parent
SRC     = ROOT / "assets" / "floor" / "grass_source.png"
MEM_DIR = ROOT / "rtl" / "memfiles"
OUT_MEM = MEM_DIR / "floor_grass.mem"
OUT_PRE = ROOT / "tools" / "floor_grass_preview.png"

if not (MEM_DIR / "textures.mem").exists():
    raise SystemExit(f"{MEM_DIR} does not contain textures.mem; check the folder")
if not SRC.exists():
    raise SystemExit(f"{SRC} not found; place grass_source.png there first")

img = Image.open(SRC).convert("RGB")
if img.width != img.height:
    raise SystemExit(f"{SRC} is {img.width} x {img.height}; it must be square")

tex = img.resize((TILE, TILE), Image.LANCZOS)

with open(OUT_MEM, "w") as f:
    for y in range(TILE):
        for x in range(TILE):
            r, g, b = tex.getpixel((x, y))
            f.write(f"{r:02X}{g:02X}{b:02X}\n")

big = tex.resize((TILE * 4, TILE * 4), Image.NEAREST)
preview = Image.new("RGB", (TILE * 4 * 3, TILE * 4 * 3))
for j in range(3):
    for i in range(3):
        preview.paste(big, (i * TILE * 4, j * TILE * 4))
preview.save(OUT_PRE)

print(f"Wrote {OUT_MEM} ({TILE * TILE} lines)")
print(f"Wrote {OUT_PRE}")
