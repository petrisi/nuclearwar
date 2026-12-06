#!/usr/bin/env python3
"""Pixelate AI-generated city icons (experiment) to 32x24 (saved 64x48).
Reads /tmp/city_gen.map, quantizes to the game palette, writes candidates to
/tmp/city_candidates/ (black-bg and black->alpha variants) plus a comparison
sheet against the current procedural sprites: /tmp/city_compare.png.
"""
import os
from PIL import Image
from make_sprites import C

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = "/tmp/city_candidates"
os.makedirs(OUT, exist_ok=True)
PAL = list(C.values()) + [(255, 255, 255), (40, 40, 40), (160, 160, 160),
                          (240, 220, 130), (140, 100, 60), (120, 70, 40)]
palim = Image.new("P", (1, 1))
flat = []
for c in PAL:
    flat.extend(c)
flat += [0] * (768 - len(flat))
palim.putpalette(flat)

TIERS = ["tent", "hut", "cottage", "mansion", "metropolis", "crater", "dome"]
mapped = {}
with open("/tmp/city_gen.map") as f:
    for line in f:
        p = line.split()
        if len(p) == 2 and os.path.exists(p[1]):
            mapped[p[0]] = p[1]

rows = []
for t in TIERS:
    proc = Image.open(os.path.join(ROOT, "assets/sprites/city_%s.png" % t)).convert("RGBA")
    row = [proc]
    if t in mapped:
        im = Image.open(mapped[t]).convert("RGB")
        w, h = im.size
        # center-crop to 4:3 then box-downscale to the sprite grid
        tw, th = 4, 3
        side_w = min(w, h * tw // th)
        side_h = side_w * th // tw
        im = im.crop(((w - side_w) // 2, (h - side_h) // 2,
                      (w + side_w) // 2, (h + side_h) // 2))
        im = im.resize((32, 24), Image.BOX)
        im = im.quantize(palette=palim, dither=Image.Dither.NONE).convert("RGB")
        black = im.resize((64, 48), Image.NEAREST)
        black.save(os.path.join(OUT, "city_%s_black.png" % t))
        alpha = black.convert("RGBA")
        px = alpha.load()
        # flood-fill background black from the borders only; keep interior
        # blacks (crater hole, outlines) opaque
        from collections import deque
        seen = set()
        dq = deque()
        for x in range(64):
            dq.append((x, 0)); dq.append((x, 47))
        for y in range(48):
            dq.append((0, y)); dq.append((63, y))
        while dq:
            x, y = dq.popleft()
            if (x, y) in seen or not (0 <= x < 64 and 0 <= y < 48):
                continue
            seen.add((x, y))
            if px[x, y][:3] != (0, 0, 0):
                continue
            px[x, y] = (0, 0, 0, 0)
            dq.extend([(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)])
        alpha.save(os.path.join(OUT, "city_%s.png" % t))
        row += [black.convert("RGBA"), alpha]
    rows.append((t, row))

# comparison sheet: procedural | generated black-bg | generated alpha on sky
cell_w, cell_h, pad = 128, 96, 8
sheet = Image.new("RGB", (3 * cell_w + 4 * pad, len(rows) * (cell_h + pad) + pad), (64, 71, 207))
for i, (t, row) in enumerate(rows):
    for j, im in enumerate(row):
        bg = Image.new("RGBA", (cell_w, cell_h), (64, 71, 207, 255) if j != 1 else (0, 0, 0, 255))
        bg.paste(im, ((cell_w - im.width) // 2, (cell_h - im.height) // 2), im)
        sheet.paste(bg.convert("RGB"), (pad + j * (cell_w + pad), pad + i * (cell_h + pad)))
sheet.save("/tmp/city_compare.png")
print("candidates:", sorted(os.listdir(OUT)))
print("sheet /tmp/city_compare.png")