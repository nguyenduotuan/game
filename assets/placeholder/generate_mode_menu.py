"""Generates the game-mode menu art: dark ember background, scroll cards and emblems.

Outputs:
  assets/backgrounds/bg_mode_menu.png        480x270 near-black brown backdrop
  assets/ui/mode_menu/card_*.png             104x150 parchment scrolls (active states + 3 locked looks)
  assets/ui/mode_menu/card_focus.png         104x150 ember outline drawn over the focused card
  assets/ui/mode_menu/emblem_*.png           32x32 white emblems, tinted in the scene

Run from the project root:  python3 assets/placeholder/generate_mode_menu.py
Requires Pillow (development-time only). Original work, released under CC0.
"""
import math
import os
import random
from PIL import Image, ImageDraw

CARD_W, CARD_H = 104, 150
ROLL_H = 10
ROLL_TOP = 4
BAYER = ((0, 8, 2, 10), (12, 4, 14, 6), (3, 11, 1, 9), (15, 7, 13, 5))
WHITE = (255, 255, 255, 255)


def shade(color, factor):
    return tuple(max(0, min(255, round(c * factor))) for c in color[:3]) + (255,)


def make_background():
    w, h = 480, 270
    ramp = [(9, 6, 5), (16, 10, 7), (26, 14, 9), (40, 21, 12), (58, 30, 15), (80, 41, 19)]
    steps = len(ramp) - 1
    img = Image.new("RGBA", (w, h))
    for y in range(h):
        for x in range(w):
            dx = (x - 240) / 250.0
            dy = (y - 190) / 170.0
            glow = max(0.0, 1.0 - math.sqrt(dx * dx + dy * dy)) ** 1.8 * 0.8
            if x % 8 == 0:
                glow += 0.04
            level = glow * steps
            index = int(level) + (1 if (level - int(level)) * 16 > BAYER[y % 4][x % 4] else 0)
            img.putpixel((x, y), ramp[min(index, steps)] + (255,))
    rng = random.Random(7)
    for _ in range(40):
        x, y = rng.randrange(20, w - 20), rng.randrange(90, h - 10)
        img.putpixel((x, y), (150, 74, 28, 255) if rng.random() < 0.7 else (200, 120, 48, 255))
    return img


def make_card(pal, seed, wood):
    """pal: base, light, dark, edge, burn colours of the parchment."""
    base, light, dark, edge, burn = pal
    rng = random.Random(seed)
    img = Image.new("RGBA", (CARD_W, CARD_H), (0, 0, 0, 0))
    px = img.load()
    top, bottom = ROLL_TOP + ROLL_H - 1, CARD_H - ROLL_TOP - ROLL_H + 1
    left_jitter = [rng.choice((0, 0, 1)) for _ in range(CARD_H)]
    right_jitter = [rng.choice((0, 0, 1)) for _ in range(CARD_H)]
    for y in range(top, bottom):
        x0, x1 = 6 + left_jitter[y], CARD_W - 7 - right_jitter[y]
        for x in range(x0, x1 + 1):
            depth = min(x - x0, x1 - x, y - top, bottom - 1 - y)
            if depth == 0:
                colour = burn
            elif depth <= 2:
                colour = edge if depth == 1 or rng.random() < 0.5 else dark
            else:
                roll = rng.random()
                colour = light if roll < 0.12 else dark if roll < 0.3 else base
            px[x, y] = colour[:3] + (255,)
    for _ in range(14):  # horizontal fibres
        fx, fy, length = rng.randrange(10, CARD_W - 24), rng.randrange(top + 4, bottom - 4), rng.randrange(4, 12)
        for x in range(fx, fx + length):
            if px[x, fy][3]:
                px[x, fy] = dark[:3] + (255,)
    for _ in range(3):  # stains
        cx, cy, r = rng.randrange(14, CARD_W - 14), rng.randrange(top + 10, bottom - 10), rng.randrange(3, 6)
        for y in range(cy - r, cy + r + 1):
            for x in range(cx - r, cx + r + 1):
                if (x - cx) ** 2 + (y - cy) ** 2 <= r * r and px[x, y][3] and rng.random() < 0.6:
                    px[x, y] = dark[:3] + (255,)
    for i in range(3):  # shadow cast by the rollers
        for x in range(6, CARD_W - 6):
            for y in (top + 1 + i, bottom - 2 - i):
                if px[x, y][3]:
                    px[x, y] = shade(px[x, y], 0.8 - 0.1 * i)
    d = ImageDraw.Draw(img)
    for roll_y in (ROLL_TOP, CARD_H - ROLL_TOP - ROLL_H):
        draw_roll(d, roll_y, wood)
    return img


def draw_roll(d, y, wood):
    """A horizontal rolled-up end of the scroll with wooden rod tips."""
    rows = (0.55, 0.8, 1.1, 1.25, 1.1, 0.9, 0.75, 0.6, 0.45, 0.35)
    for i, factor in enumerate(rows):
        d.line([(3, y + i), (CARD_W - 4, y + i)], fill=shade(wood, factor))
    d.rectangle([1, y + 3, 2, y + 6], fill=shade(wood, 0.7))
    d.rectangle([CARD_W - 3, y + 3, CARD_W - 2, y + 6], fill=shade(wood, 0.7))
    d.line([(3, y), (CARD_W - 4, y)], fill=shade(wood, 0.3))
    d.line([(3, y + ROLL_H - 1), (CARD_W - 4, y + ROLL_H - 1)], fill=shade(wood, 0.25))


def make_focus():
    img = Image.new("RGBA", (CARD_W, CARD_H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, CARD_W - 1, CARD_H - 1], outline=(214, 128, 58, 255))
    d.rectangle([1, 1, CARD_W - 2, CARD_H - 2], outline=(120, 62, 26, 255))
    return img


def emblem_infinity():
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    for i in range(600):
        t = i / 600 * 2 * math.pi
        denom = 1 + math.sin(t) ** 2
        x = 14 + 13 * math.cos(t) / denom
        y = 14 + 13 * math.sin(t) * math.cos(t) / denom * 1.5
        for dx in range(3):
            for dy in range(3):
                if dx + dy < 4:
                    img.putpixel((round(x) + dx, round(y) + dy), WHITE)
    return img


def emblem_lock():
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.arc([9, 3, 22, 18], 180, 360, fill=WHITE, width=3)
    d.line([(10, 10), (10, 15)], fill=WHITE, width=3)
    d.line([(21, 10), (21, 15)], fill=WHITE, width=3)
    d.rectangle([5, 15, 26, 28], fill=WHITE)
    d.rectangle([14, 19, 17, 23], fill=(0, 0, 0, 0))
    d.rectangle([15, 23, 16, 25], fill=(0, 0, 0, 0))
    return img


def emblem_diamond():
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.polygon([(15, 1), (29, 15), (15, 29), (1, 15)], outline=WHITE)
    d.polygon([(15, 6), (24, 15), (15, 24), (6, 15)], outline=WHITE)
    d.rectangle([14, 14, 16, 16], fill=WHITE)
    for x, y in ((15, 0), (30, 15), (15, 30), (0, 15)):
        d.point((x, y), fill=WHITE)
    return img


def emblem_star():
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([5, 5, 26, 26], outline=WHITE)
    d.polygon([(15, 0), (17, 13), (31, 15), (17, 17), (15, 31), (13, 17), (0, 15), (13, 13)], fill=WHITE)
    d.ellipse([13, 13, 18, 18], fill=(0, 0, 0, 0))
    return img


def emblem_claws():
    """Three tapered claw scratches inside a ring, for the PvP mode."""
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([1, 1, 30, 30], outline=WHITE)
    for off in (-7, 0, 7):
        x = 17 + off
        d.polygon([(x + 5, 6), (x + 8, 6), (x - 3, 26), (x - 4, 26)], fill=WHITE)
    return img


def emblem_jester():
    """A jester's three-pointed hat with bells over a smiling face, for Blind Auction."""
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Three floppy points: the outer two droop sideways, the middle one flops over.
    d.line([(8, 15), (6, 8), (2, 9)], fill=WHITE, width=3, joint="curve")
    d.line([(23, 15), (25, 8), (29, 9)], fill=WHITE, width=3, joint="curve")
    d.line([(15, 15), (15, 6), (19, 2)], fill=WHITE, width=3, joint="curve")
    for x, y in ((2, 13), (29, 13), (22, 3)):
        d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=WHITE)
    d.rectangle([4, 15, 27, 18], fill=WHITE)
    d.line([(7, 16), (24, 16)], fill=(0, 0, 0, 0))
    d.ellipse([7, 18, 24, 30], outline=WHITE)
    d.rectangle([11, 22, 12, 23], fill=WHITE)
    d.rectangle([19, 22, 20, 23], fill=WHITE)
    d.arc([11, 22, 20, 28], 20, 160, fill=WHITE)
    return img


ACTIVE = ((168, 126, 80), (190, 148, 98), (140, 100, 62), (100, 66, 40), (60, 38, 24))
LOCKED = {
    "rust": ((78, 44, 36), (90, 52, 42), (64, 36, 30), (46, 28, 24), (30, 18, 16)),
    "ochre": ((80, 66, 38), (92, 77, 44), (66, 54, 32), (48, 40, 26), (32, 26, 18)),
    "plum": ((70, 50, 52), (82, 60, 62), (58, 42, 44), (42, 31, 33), (28, 21, 22)),
}
WOOD = (110, 68, 38)

if __name__ == "__main__":
    os.makedirs("assets/ui/mode_menu", exist_ok=True)
    make_background().save("assets/backgrounds/bg_mode_menu.png")
    make_card(ACTIVE, 1, WOOD).save("assets/ui/mode_menu/card_active.png")
    make_card(tuple(shade(c, 1.15) for c in ACTIVE), 1, shade(WOOD, 1.15)).save("assets/ui/mode_menu/card_active_hover.png")
    make_card(tuple(shade(c, 0.8) for c in ACTIVE), 1, shade(WOOD, 0.8)).save("assets/ui/mode_menu/card_active_pressed.png")
    for seed, (name, pal) in enumerate(LOCKED.items(), start=2):
        make_card(pal, seed, shade(WOOD, 0.55)).save(f"assets/ui/mode_menu/card_locked_{name}.png")
    make_focus().save("assets/ui/mode_menu/card_focus.png")
    for name, make in (("infinity", emblem_infinity), ("lock", emblem_lock),
                       ("diamond", emblem_diamond), ("star", emblem_star), ("claws", emblem_claws),
                       ("jester", emblem_jester)):
        make().save(f"assets/ui/mode_menu/emblem_{name}.png")
    print("mode menu art generated")
