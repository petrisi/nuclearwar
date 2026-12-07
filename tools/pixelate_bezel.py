#!/usr/bin/env python3
"""Pixelate the AI-generated gunmetal plate into a seamless console bezel tile.

Usage: python3 tools/pixelate_bezel.py <source.png>

BOX-downscales to 64x64, quantizes (no dither) to dark console gunmetal shades
(darker than the GRAY3 screen panels so the screen reads as lit), mirror-wraps
to a seamless 128x128 logical tile and saves 2x as assets/sprites/bezel_metal.png.
Mirror-wrapping makes every edge match its opposite, so the tile repeats
cleanly at any margin size.
"""
import os
import sys
from PIL import Image, ImageOps

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PAL = [(45, 50, 45), (64, 71, 64), (82, 90, 82), (96, 104, 96)]
palim = Image.new("P", (1, 1))
flat = []
for c in PAL:
    flat.extend(c)
flat += [0] * (768 - len(flat))
palim.putpalette(flat)

src = sys.argv[1]
im = Image.open(src).convert("RGB").resize((64, 64), Image.BOX)
# emphasize horizontal brushing: blend in the per-row mean (streaks)
rows = im.resize((1, 64), Image.BOX).resize((64, 64), Image.NEAREST)
im = Image.blend(im, rows, 0.55)
im = im.quantize(palette=palim, dither=Image.Dither.NONE).convert("RGB")
tile = Image.new("RGB", (128, 128))
tile.paste(im, (0, 0))
tile.paste(ImageOps.mirror(im), (64, 0))
tile.paste(ImageOps.flip(im), (0, 64))
tile.paste(ImageOps.flip(ImageOps.mirror(im)), (64, 64))
out = os.path.join(ROOT, "assets", "sprites", "bezel_metal.png")
tile.resize((256, 256), Image.NEAREST).save(out)
print("saved", out)