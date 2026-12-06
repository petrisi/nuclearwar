#!/usr/bin/env python3
"""Pixelate generated caricatures into 40x32 (saved 80x64) Amiga-style portraits.
Reads /tmp/portraits.map (id -> artifact path, produced by tools/gen_portraits.sh),
downscales with box filter, quantizes to the game palette (no dithering), saves
assets/sprites/leader_<id>.png. Requires: Pillow.
"""
import os
from PIL import Image
from make_sprites import C, OUT

PAL = list(C.values()) + [
    (255, 220, 180), (200, 140, 90), (120, 70, 40), (90, 50, 30),
    (255, 255, 255), (40, 40, 40), (160, 160, 160), (250, 200, 200),
    (180, 60, 60), (60, 60, 90), (240, 220, 130), (140, 100, 60),
]
palim = Image.new("P", (1, 1))
flat = []
for c in PAL:
    flat.extend(c)
flat += [0] * (768 - len(flat))
palim.putpalette(flat)

mapped = {}
with open("/tmp/portraits.map") as f:
    for line in f:
        parts = line.split()
        if len(parts) == 2 and os.path.exists(parts[1]):
            mapped[parts[0]] = parts[1]

for lid, path in sorted(mapped.items()):
    im = Image.open(path).convert("RGB")
    w, h = im.size
    side = min(w, h)
    im = im.crop(((w - side) // 2, (h - side) // 2, (w + side) // 2, (h + side) // 2))
    im = im.resize((40, 32), Image.BOX)
    im = im.quantize(palette=palim, dither=Image.Dither.NONE).convert("RGB")
    im = im.resize((80, 64), Image.NEAREST)
    im.save(os.path.join(OUT, "leader_%s.png" % lid))
    print("portrait", lid)
print("done", len(mapped))