#!/usr/bin/env python3
"""Procedural pixel-art sprite factory for Nuclear War (homage to the Amiga original).
Style inspiration: original Amiga release (metallic console, green weapon panels,
yellow faces, desert viewer). All art here is our own redrawn work.
Draws at 1x (320x200 era sizes), saves at 2x nearest-neighbour into assets/sprites/.
Requires: Pillow. Run: python3 tools/make_sprites.py
"""
import os
import math
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sprites")
os.makedirs(OUT, exist_ok=True)

# Palette sampled from reference screenshots of the original (colors as inspiration).
C = {
    "black": (0, 0, 0), "white": (255, 255, 255),
    "gray0": (48, 48, 48), "gray1": (64, 71, 64), "gray2": (96, 103, 96),
    "gray3": (112, 119, 112), "gray4": (143, 136, 143), "gray5": (175, 168, 175),
    "gray6": (223, 223, 223),
    "green0": (0, 103, 48), "green1": (0, 149, 61), "green2": (22, 203, 83),
    "yellow": (255, 223, 16), "cream": (255, 239, 143),
    "blue0": (64, 32, 159), "blue1": (64, 71, 207), "blue2": (96, 119, 223),
    "blue3": (143, 168, 239), "sky": (191, 223, 255),
    "sand0": (219, 136, 57), "sand1": (255, 184, 112), "rust": (239, 103, 48),
    "red": (177, 45, 11), "purple": (64, 16, 112),
    "skin0": (255, 200, 150), "skin1": (230, 160, 100), "skin2": (150, 95, 55),
    "steel": (190, 198, 205), "steel_d": (120, 128, 135),
    "olive": (110, 130, 60), "khaki": (180, 170, 120),
}


class Px:
    """Bounds-guarded pixel access so shapes can overflow a sprite safely."""
    def __init__(self, im):
        self.p = im.load(); self.w = im.width; self.h = im.height
    def __setitem__(self, xy, v):
        x, y = xy
        if 0 <= x < self.w and 0 <= y < self.h:
            self.p[x, y] = v


def new(w, h, bg=None):
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0) if bg is None else C[bg] + (255,))
    return im, Px(im)


def save(im, name):
    im = im.resize((im.width * 2, im.height * 2), Image.NEAREST)
    im.save(os.path.join(OUT, name + ".png"))
    print("saved", name, im.size)


def rect(p, x0, y0, x1, y1, c):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            p[x, y] = C[c] + (255,)


def px(p, x, y, c):
    p[x, y] = C[c] + (255,)


def disc(p, cx, cy, r, c):
    for y in range(cy - r, cy + r + 1):
        for x in range(cx - r, cx + r + 1):
            if (x - cx) ** 2 + (y - cy) ** 2 <= r * r:
                px(p, x, y, c)


# --- happy faces: 0 hostile .. 4 benevolent (14x14) ---
def face(idx):
    im, p = new(14, 14)
    disc(p, 6, 6, 6, "yellow")
    disc(p, 6, 6, 6, "yellow")
    # outline
    for y in range(14):
        for x in range(14):
            if (x - 6) ** 2 + (y - 6) ** 2 in (36, 37, 38, 39, 40, 41, 42):
                px(p, x, y, "black")
    px(p, 4, 4, "black"); px(p, 8, 4, "black")  # eyes
    if idx == 0:  # hostile: brows + frown
        px(p, 3, 3, "black"); px(p, 4, 3, "black"); px(p, 8, 3, "black"); px(p, 9, 3, "black")
        for x in range(4, 9): px(p, x, 10, "black")
        px(p, 3, 9, "black"); px(p, 9, 9, "black")
    elif idx == 1:  # unfriendly
        px(p, 3, 3, "black"); px(p, 9, 3, "black")
        for x in range(4, 9): px(p, x, 9, "black")
    elif idx == 2:  # neutral
        for x in range(4, 9): px(p, x, 9, "black")
    elif idx == 3:  # friendly smile
        for x in range(4, 9): px(p, x, 9, "black")
        px(p, 3, 8, "black"); px(p, 9, 8, "black")
    else:  # benevolent grin
        for x in range(3, 10): px(p, x, 8, "black")
        for x in range(4, 9): px(p, x, 9, "black")
        px(p, 3, 7, "black"); px(p, 9, 7, "black")
        px(p, 4, 3, "black"); px(p, 8, 3, "black")
    save(im, "face_%d" % idx)


# --- city tiers + crater + dome (28x20) ---
def city(kind):
    """32x24 @1x: readable silhouette per population tier, grounded on sand."""
    im, p = new(32, 24)
    rect(p, 0, 22, 31, 23, "sand1")
    for x in (2, 7, 12, 17, 22, 27):
        px(p, x, 23, "sand0")
    if kind == "tent":
        rect(p, 6, 21, 26, 21, "sand0")
        for i in range(7):  # small tent, left
            rect(p, 7 - i, 15 + i, 7 + i, 15 + i, "khaki")
        rect(p, 6, 19, 8, 21, "gray1")
        for i in range(8):  # main tent
            rect(p, 17 - i, 14 + i, 17 + i, 14 + i, "khaki")
        for i in range(8):  # sunlit left face
            px(p, 17 - i, 14 + i, "sand1")
        rect(p, 15, 18, 18, 21, "gray1")
        px(p, 17, 13, "gray2")
        rect(p, 18, 12, 20, 13, "rust")  # pennant
        px(p, 10, 20, "gray2"); px(p, 25, 20, "gray2")  # guy ropes
    elif kind == "hut":
        rect(p, 7, 21, 25, 21, "sand0")
        rect(p, 9, 13, 22, 21, "sand1")
        for y in (15, 18):
            rect(p, 9, y, 22, y, "sand0")  # mud brick courses
        for i in range(7):
            rect(p, 15 - i, 7 + i, 15 + i, 7 + i, "rust")
        for i in range(0, 7, 2):
            px(p, 15 - i + 1, 8 + i, "sand0")  # thatch strokes
        rect(p, 14, 16, 17, 21, "gray1")
        px(p, 14, 15, "gray1"); px(p, 17, 15, "gray1")
        px(p, 11, 16, "gray1")  # window slit
        disc(p, 26, 20, 2, "rust")  # water pot
        px(p, 25, 19, "sand1")
    elif kind == "cottage":
        rect(p, 6, 21, 25, 21, "sand0")
        rect(p, 8, 12, 23, 21, "cream")
        for i in range(8):
            rect(p, 15 - i, 5 + i, 15 + i, 5 + i, "red")
        rect(p, 8, 12, 23, 12, "rust")  # eave highlight
        rect(p, 20, 3, 22, 7, "gray2")  # chimney
        px(p, 21, 2, "gray5"); px(p, 22, 1, "gray4"); px(p, 23, 0, "gray5")
        rect(p, 14, 16, 17, 21, "gray1")  # door
        px(p, 16, 18, "yellow")
        rect(p, 13, 21, 18, 21, "sand0")  # step
        for wx in (10, 19):
            rect(p, wx, 14, wx + 2, 16, "blue1")
            px(p, wx + 1, 15, "blue3")
        for fx in (4, 5, 26, 27):  # fence
            px(p, fx, 19, "white"); px(p, fx, 20, "white")
        rect(p, 4, 20, 5, 20, "white"); rect(p, 26, 20, 27, 20, "white")
    elif kind == "mansion":
        rect(p, 4, 21, 27, 21, "sand0")
        rect(p, 6, 9, 25, 21, "white")
        rect(p, 5, 8, 26, 8, "red")  # cornice
        for x in range(6, 26, 2):
            px(p, x, 7, "white")  # balustrade
        rect(p, 15, 3, 15, 6, "gray2")
        rect(p, 16, 3, 18, 4, "rust")  # flag
        for wx in (8, 14, 20):
            rect(p, wx, 10, wx + 2, 12, "blue1")
            px(p, wx + 1, 11, "blue3")
        for cx in (9, 12, 19, 22):  # portico columns
            rect(p, cx, 15, cx, 21, "white")
            px(p, cx + 1, 15, "gray5")
        rect(p, 8, 14, 23, 14, "gray5")  # entablature
        rect(p, 14, 17, 17, 21, "gray1")
        px(p, 16, 19, "yellow")
        rect(p, 12, 21, 19, 21, "sand0")  # steps
        rect(p, 7, 16, 8, 18, "blue1"); rect(p, 23, 16, 24, 18, "blue1")
    elif kind == "metropolis":
        rect(p, 2, 21, 29, 21, "sand0")
        rect(p, 3, 10, 8, 21, "gray4")
        rect(p, 10, 4, 16, 21, "steel")
        rect(p, 18, 8, 23, 21, "gray5")
        rect(p, 25, 13, 29, 21, "gray3")
        rect(p, 3, 10, 8, 10, "gray6"); rect(p, 10, 4, 16, 4, "gray6")
        rect(p, 18, 8, 23, 8, "gray6"); rect(p, 25, 13, 29, 13, "gray6")
        rect(p, 4, 7, 7, 9, "steel_d")  # water tower
        px(p, 4, 10, "gray2"); px(p, 7, 10, "gray2")
        rect(p, 13, 1, 13, 3, "gray2")  # antenna
        px(p, 13, 0, "red")
        for y in range(6, 21, 3):
            for x in (11, 13, 15):
                px(p, x, y, "yellow" if (x + y) % 4 else "gray1")
        for y in range(12, 21, 3):
            px(p, 4, y, "yellow"); px(p, 6, y, "gray1" if y == 15 else "yellow")
        for y in range(10, 21, 3):
            px(p, 19, y, "yellow"); px(p, 21, y, "gray1" if y == 13 else "yellow")
        for y in range(15, 21, 3):
            px(p, 26, y, "yellow"); px(p, 28, y, "yellow")
    elif kind == "crater":
        for y in range(24):
            for x in range(32):
                d = (x - 16) ** 2 + ((y - 16) * 2) ** 2
                if y <= 21 and d <= 100:
                    px(p, x, y, "gray2")
                if y <= 20 and d <= 49:
                    px(p, x, y, "gray1")
                if y <= 19 and d <= 20:
                    px(p, x, y, "black")
        for rx, ry in ((6, 18), (25, 17), (9, 11), (23, 10), (16, 8)):
            px(p, rx, ry, "gray4")  # rubble
        px(p, 4, 21, "black"); px(p, 28, 21, "black"); px(p, 3, 20, "black")
        for sx in (5, 6, 26, 27):  # scorched sand around rim
            px(p, sx, 20, "sand0"); px(p, sx, 21, "sand0")
        px(p, 14, 7, "gray4"); px(p, 15, 5, "gray5"); px(p, 14, 3, "gray4")
        px(p, 16, 1, "gray5")  # smoke wisp
    elif kind == "dome":
        rect(p, 10, 14, 21, 21, "steel")  # sheltered city
        rect(p, 13, 10, 17, 21, "gray5")
        for y in (12, 15, 18):
            px(p, 14, y, "yellow"); px(p, 16, y, "yellow")
        px(p, 11, 16, "yellow"); px(p, 20, 16, "yellow")
        for y in range(22):
            for x in range(32):
                d = (x - 16) ** 2 + ((y - 21) * 1) ** 2
                if y <= 21 and 100 <= d <= 144:
                    px(p, x, y, "blue2")  # glass shell, contrasts with sky
                elif y <= 21 and 64 <= d < 100 and x < 14:
                    px(p, x, y, "white")  # glass highlight
        rect(p, 4, 21, 27, 21, "gray5")  # base ring
    save(im, "city_" + kind)


# --- missiles (vertical, growing) ---
def missile(idx, name, h, body, tip):
    w = 6 + idx
    im, p = new(w, h)
    cx = w // 2
    rect(p, cx - 1, 3, cx + 1, h - 4, body)          # body
    for i in range(3):                              # nose cone
        rect(p, cx - (i // 2), i, cx + (i // 2), i, tip)
    rect(p, cx - 2, h - 4, cx - 1, h - 1, "gray2")   # fins
    rect(p, cx + 1, h - 4, cx + 2, h - 1, "gray2")
    rect(p, cx - 1, h - 3, cx + 1, h - 1, "rust")    # exhaust band
    px(p, cx, 5, "white")
    save(im, "missile_" + name)


# --- warheads (bomb shapes, growing) ---
def warhead(idx, name, s):
    im, p = new(s, s)
    c = s // 2
    r = s // 2 - 2
    disc(p, c, c + 1, r, ["steel", "gray5", "gray4", "steel_d"][idx])
    rect(p, c - 1, 0, c + 1, 2, "gray2")             # cap
    px(p, c - r + 1, c - r + 3, "white")             # glint
    for i in range(idx + 1):                        # yield stripes
        x = c - r + 1 + i * 2
        if x < c + r:
            rect(p, x, c, x, c + 1, "red")
    save(im, "warhead_" + name)


# --- bombers (side view jets) ---
def bomber(name, big):
    w, h = (28, 12) if big else (24, 10)
    im, p = new(w, h)
    y = h // 2
    rect(p, 2, y - 1, w - 4, y + 1, "steel")         # fuselage
    px(p, w - 3, y, "steel"); px(p, w - 2, y, "gray2")
    rect(p, 1, y - 4, 4, y - 1, "steel_d")           # tail fin
    for i in range(6):                               # swept wing
        rect(p, 10 + i, y + 1 + i // 2, 16 + i, y + 2 + i // 2, "gray5")
    rect(p, 8, y - 3, 12, y - 2, "gray4")            # canopy hump
    px(p, w - 6, y - 1, "blue1")
    if big:
        rect(p, 6, y + 2, 9, y + 3, "gray2")         # engine pod
    save(im, "bomber_" + name)


# --- defenses ---
def defense(name):
    im, p = new(20, 14)
    if name == "laser":
        rect(p, 8, 9, 11, 12, "gray2")               # tripod
        px(p, 6, 12, "gray2"); px(p, 13, 12, "gray2")
        disc(p, 9, 6, 5, "gray5")                    # dish
        disc(p, 9, 6, 3, "green1")
        rect(p, 9, 6, 15, 7, "green2")               # emitter
        px(p, 16, 6, "yellow"); px(p, 17, 6, "yellow")
    else:
        rect(p, 6, 6, 12, 11, "steel")               # cannon body
        rect(p, 12, 3, 17, 5, "steel_d")             # barrel up-right
        rect(p, 3, 8, 5, 10, "blue1")                # solar panel
        rect(p, 13, 8, 16, 10, "blue1")
        rect(p, 7, 12, 11, 13, "gray2")
        px(p, 17, 2, "yellow"); px(p, 18, 1, "yellow")
    save(im, "defense_" + name)


# --- explosion / mushroom cloud frames (32x32) ---
def explosion(frame):
    im, p = new(32, 32)
    if frame == 0:
        disc(p, 15, 20, 5, "white"); disc(p, 15, 20, 7, "yellow")
    elif frame == 1:
        disc(p, 15, 16, 9, "yellow"); disc(p, 15, 16, 6, "white")
        rect(p, 12, 22, 18, 30, "sand1")
    elif frame == 2:
        disc(p, 15, 10, 10, "rust"); disc(p, 15, 9, 7, "yellow")
        disc(p, 10, 12, 4, "sand1"); disc(p, 20, 12, 4, "sand1")
        rect(p, 12, 18, 18, 30, "sand0")
    else:
        disc(p, 15, 8, 11, "gray2"); disc(p, 15, 7, 8, "gray4")
        disc(p, 9, 10, 4, "gray3"); disc(p, 21, 10, 4, "gray3")
        rect(p, 12, 16, 18, 30, "gray2")
        for x in range(6, 26, 3): px(p, x, 28, "gray1")
    save(im, "explosion_%d" % frame)


# --- earth + shatter frames (48x48) ---
def earth(crack):
    im, p = new(48, 48)
    disc(p, 23, 23, 21, "blue1")
    disc(p, 23, 23, 19, "blue2")
    for (cx, cy, r) in [(14, 14, 6), (30, 18, 7), (20, 32, 5), (34, 32, 4)]:
        disc(p, cx, cy, r, "green1")
    disc(p, 12, 10, 3, "white"); disc(p, 32, 30, 3, "white")
    if crack >= 1:
        for i in range(40):
            px(p, 4 + i, 23 + (i % 5) - 2, "black")
            px(p, 23 + (i % 4) - 1, 4 + i, "black")
    if crack >= 2:
        for i in range(44):
            px(p, 2 + i, 44 - i, "yellow")
            px(p, 2 + i, 3 + i, "rust")
        disc(p, 23, 23, 6, "yellow")
    save(im, "earth_%d" % crack)


# --- desert viewer ground tile (64x24) ---
def desert():
    im, p = new(64, 24, "sand1")
    rect(p, 0, 0, 63, 2, "sand0")
    for x in range(0, 64, 7):
        px(p, x, 8 + (x % 3), "sand0"); px(p, x + 3, 16 + (x % 4), "sand0")
    rect(p, 10, 4, 14, 5, "rust"); rect(p, 44, 12, 50, 13, "rust")
    save(im, "desert")


def dunes():
    im, p = new(64, 14)
    for x in range(64):
        h = 6 + int(4 * math.sin(x / 9.0) + 2 * math.sin(x / 4.0))
        for y in range(14 - h, 14):
            px(p, x, y, "sand0" if y == 14 - h else "sand1")
    save(im, "dunes")


def sun():
    im, p = new(16, 16)
    disc(p, 7, 7, 6, "yellow")
    disc(p, 7, 7, 4, "cream")
    save(im, "sun")


def _gen_base():
    for i in range(5):
        face(i)
    # City icons were adopted from the AI pipeline (tools/gen_city_icons.sh +
    # pixelate_city.py, user-approved 2026-12-06). Regenerate the procedural
    # set only when explicitly requested, so factory runs never clobber them.
    if os.environ.get("NW_PROCEDURAL_CITIES"):
        for k in ["tent", "hut", "cottage", "mansion", "metropolis", "crater", "dome"]:
            city(k)
    missile(0, "carnage", 9, "steel", "red")
    missile(1, "gravedigger", 10, "gray5", "rust")
    missile(2, "deathbringer", 11, "steel_d", "red")
    missile(3, "pacifier", 12, "gray6", "purple")
    warhead(0, "w10", 8)
    warhead(1, "w20", 9)
    warhead(2, "w50", 10)
    warhead(3, "w100", 12)
    bomber("np1", False)
    bomber("gr2", True)
    defense("laser")
    defense("peacekeeper")
    for f in range(4):
        explosion(f)
    for c in range(3):
        earth(c)

# --- embossed metal logo, 5x7 pixel font at 2x cell (130x14 @1x) ---
FONT = {
    "N": ["10001", "11001", "10101", "10011", "10001", "10001", "10001"],
    "U": ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
    "C": ["01110", "10001", "10000", "10000", "10000", "10001", "01110"],
    "L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
    "E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
    "A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
    "R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
    "W": ["10001", "10001", "10001", "10101", "10101", "11011", "10001"],
    " ": ["00000"] * 7,
}


def logo():
    text = "NUCLEAR WAR"
    w = len(text) * 12 - 2 + 2
    im, p = new(w, 16)
    for i, ch in enumerate(text):
        ox = 1 + i * 12
        for ry, row in enumerate(FONT[ch]):
            for rx, bit in enumerate(row):
                if bit == "1":
                    x, y = ox + rx * 2, 1 + ry * 2
                    rect(p, x + 1, y + 1, x + 2, y + 2, "black")
                    rect(p, x - 1, y - 1, x, y, "gray6")
                    rect(p, x, y, x + 1, y + 1, "gray2")
    save(im, "logo")


def icon():
    im, p = new(64, 64)
    disc(p, 32, 32, 30, "blue0")
    disc(p, 32, 32, 28, "blue1")
    disc(p, 22, 22, 8, "green1")
    disc(p, 42, 30, 6, "green1")
    disc(p, 28, 44, 7, "green1")
    disc(p, 16, 34, 3, "white")
    disc(p, 44, 46, 3, "white")
    for t in range(34):  # missile crossing the globe, nose up-right
        x, y = 12 + t, 52 - t
        rect(p, x, y, x + 2, y + 2, "steel")
        px(p, x + 3, y - 1, "rust")
    rect(p, 10, 52, 14, 56, "steel_d")
    save(im, "icon")



# --- tutorial diagrams (own imagery, same palette) ---
def arrow_r():
    im, p = new(12, 10)
    rect(p, 0, 4, 6, 5, "gray6")
    for i in range(5):
        half = 4 - i
        rect(p, 6 + i, 4 - half, 6 + i, 5 + half, "gray6")
    for i in range(4):
        px(p, 7 + i, 6 + (3 - i), "black")
    save(im, "arrow_r")


def _pad(p, loaded):
    rect(p, 4, 22, 19, 23, "gray2")
    px(p, 6, 24, "gray1"); px(p, 17, 24, "gray1")
    rect(p, 10, 8, 13, 21, "steel")
    rect(p, 10, 6, 13, 7, "rust")
    rect(p, 11, 4, 12, 5, "rust")
    rect(p, 10, 12, 13, 12, "steel_d"); rect(p, 10, 16, 13, 16, "steel_d")
    px(p, 9, 20, "rust"); px(p, 14, 20, "rust")
    px(p, 9, 21, "rust"); px(p, 14, 21, "rust")
    if loaded:
        rect(p, 10, 9, 13, 11, "yellow")
        rect(p, 15, 6, 18, 7, "red")
        px(p, 15, 8, "gray2")


def pad_ready():
    im, p = new(24, 26)
    _pad(p, False)
    save(im, "pad_ready")


def pad_loaded():
    im, p = new(24, 26)
    _pad(p, True)
    save(im, "pad_loaded")


def _line(p, x0, y0, x1, y1, c, w=2):
    n = max(abs(x1 - x0), abs(y1 - y0))
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i // max(n, 1)
        y = y0 + (y1 - y0) * i // max(n, 1)
        rect(p, x, y, x + w - 1, y + w - 1, c)


def _head(p, x, y, dx, dy, c):
    # chevron pointing along (dx,dy)
    for i in range(4):
        px(p, x - dx * i - dy * i // 2, y - dy * i - dx * i // 2, c)
        px(p, x - dx * i + dy * i // 2, y - dy * i + dx * i // 2, c)


def loop_diagram():
    im, p = new(150, 70)
    # PLAN node: mini console
    rect(p, 8, 8, 44, 34, "gray5")
    rect(p, 12, 12, 30, 26, "green0")
    for y in (15, 19, 23):
        rect(p, 14, y, 28, y, "green2")
    rect(p, 33, 12, 40, 19, "blue1")
    rect(p, 33, 22, 40, 26, "black")
    # RESOLVE node: earth under blast
    disc(p, 117, 21, 14, "blue0")
    disc(p, 117, 21, 12, "blue1")
    disc(p, 112, 17, 4, "green1")
    disc(p, 122, 25, 3, "green1")
    disc(p, 126, 12, 4, "rust")
    disc(p, 126, 12, 2, "yellow")
    # NEXT node: sun + growing city
    disc(p, 72, 52, 6, "yellow")
    disc(p, 72, 52, 3, "cream")
    rect(p, 56, 58, 64, 64, "cream")
    for i in range(5):
        rect(p, 60 - i, 54 + i, 60 + i, 54 + i, "red")
    rect(p, 84, 60, 90, 64, "gray4")
    rect(p, 85, 56, 89, 59, "steel")
    # arrows plan->resolve->next->plan
    _line(p, 48, 20, 96, 20, "gray6")
    _head(p, 100, 21, 1, 0, "gray6")
    _line(p, 112, 38, 92, 52, "gray6")
    _head(p, 89, 54, -1, 1, "gray6")
    _line(p, 52, 56, 30, 40, "gray6")
    _head(p, 27, 38, -1, -1, "gray6")
    save(im, "loop_diagram")


def intercept_diagram():
    im, p = new(72, 36)
    _line(p, 6, 6, 26, 17, "steel", 3)
    rect(p, 27, 18, 30, 20, "rust")
    disc(p, 40, 22, 9, "green1")
    disc(p, 40, 22, 7, "gray1")
    disc(p, 40, 22, 5, "green2")
    rect(p, 36, 30, 44, 33, "gray2")
    _line(p, 31, 20, 36, 22, "yellow", 1)
    for sx, sy in ((50, 14), (54, 11), (58, 16), (62, 13)):
        px(p, sx, sy, "steel")
    for sx, sy in ((46, 9), (49, 6), (56, 7)):
        px(p, sx, sy, "yellow")
    save(im, "intercept_diagram")


def main():
    _gen_base()
    desert()
    dunes()
    sun()
    logo()
    icon()
    arrow_r()
    pad_ready()
    pad_loaded()
    loop_diagram()
    intercept_diagram()
    print("done")


if __name__ == "__main__":
    main()