"""Generates the rugged inventory panel art (stone-and-iron frame, bark, moss, rustic slots).

Outputs:
  assets/ui/inventory/panel.png   208x112 pixel-art inventory window

The layout constants must match scenes/ui/inventory_panel.tscn: the cat well,
the slot grid and both banners are drawn here, the scene only places the
CatPreview, the grid slots and the labels on top. Armour slots are art only
until the equipment system exists.
Run from the project root:  python3 assets/placeholder/generate_inventory.py
Requires Pillow (development-time only). Original work, released under CC0.
"""
import math
import os
import random
from PIL import Image

W, H = 208, 112

OUTLINE = (20, 13, 9, 255)
BARK = (84, 59, 42)
BARK_DARK = (68, 46, 33)
STONE = [(88, 94, 80), (72, 78, 68), (58, 63, 55)]
MOSS = [(44, 66, 34), (62, 92, 46), (88, 120, 60)]
WOOD = (88, 60, 40)
WOOD_DARK = (68, 45, 30)
RECESS = (38, 26, 19)
RECESS_SHADE = (26, 17, 12)
RECESS_EDGE = (72, 50, 34)
IRON = (104, 104, 94, 255)
EARTH = (52, 38, 26)

# Layout (window-local pixels). Slots are 14 px.
SLOT = 14
CAT_WELL = (34, 40, 67, 73)  # inner area, 34x34
ARMOUR_SLOTS = [(17, 23), (44, 23), (71, 23),   # top row
                (17, 40), (17, 60),             # left column
                (71, 40), (71, 60)]             # right column
GRID_ORIGIN = (97, 34)
GAP, COLS, ROWS = 2, 6, 4
TITLE_BANNER = (97, 16, 190, 28)
NAME_BANNER = (17, 78, 84, 90)


def rgba(c):
    return c[:3] + (255,)


def jitter(c, rng, amount=4):
    d = rng.randint(-amount, amount)
    return tuple(max(0, min(255, v + d)) for v in c[:3]) + (255,)


def put(px, x, y, c):
    if 0 <= x < W and 0 <= y < H:
        px[x, y] = rgba(c)


def fill(px, box, c, rng=None, amount=3):
    x0, y0, x1, y1 = box
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            put(px, x, y, jitter(c, rng, amount) if rng else c)


def in_window(x, y):
    """Rectangle with chamfered corners."""
    if not (0 <= x < W and 0 <= y < H):
        return False
    dx = min(x, W - 1 - x)
    dy = min(y, H - 1 - y)
    return dx + dy >= 3


def draw_base(px, rng):
    for y in range(H):
        for x in range(W):
            if not in_window(x, y):
                continue
            edge = min(x, y, W - 1 - x, H - 1 - y)
            if edge == 0:
                put(px, x, y, OUTLINE)
            elif edge <= 3:
                put(px, x, y, jitter(STONE[min(edge - 1, 2)], rng, 5))
            elif edge == 4:
                put(px, x, y, OUTLINE)
            else:
                t = y / H
                base = tuple(int(BARK[i] * (1.1 - 0.25 * t)) for i in range(3))
                put(px, x, y, jitter(base, rng, 3))
    # Wood grain: short dark horizontal streaks.
    for _ in range(140):
        x, y, n = rng.randint(6, W - 7), rng.randint(6, H - 7), rng.randint(5, 18)
        for i in range(n):
            if 5 <= x + i < W - 5:
                put(px, x + i, y, BARK_DARK)
    # Darker toward the inner border; no highlights anywhere.
    for y in range(5, H - 5):
        for x in range(5, W - 5):
            if min(x - 5, y - 5, W - 6 - x, H - 6 - y) < 3:
                put(px, x, y, tuple(int(v * 0.8) for v in px[x, y][:3]))


def leaf(px, x, y, rng):
    put(px, x, y, MOSS[1])
    put(px, x + 1, y, MOSS[2])
    put(px, x, y + 1, MOSS[0])
    put(px, x + 1, y + 1, MOSS[1])
    put(px, x + 2, y + 1, MOSS[0])


def vine(px, x, y, sx, sy, horizontal, rng, length=34):
    for t in range(length):
        off = int(round(2 * math.sin(t * 0.55)))
        vx, vy = (x + sx * t, y + sy * off) if horizontal else (x + sx * off, y + sy * t)
        put(px, vx, vy, MOSS[0] if t % 3 else MOSS[1])
        put(px, vx + (0 if horizontal else 1), vy + (1 if horizontal else 0), MOSS[0])
        if t % 4 == 2:
            leaf(px, vx + (0 if horizontal else sx * 2), vy + (sy * 2 if horizontal else 0), rng)


def draw_vines_and_moss(px, rng):
    for cx, cy, sx, sy in ((2, 2, 1, 1), (W - 3, 2, -1, 1), (2, H - 3, 1, -1), (W - 3, H - 3, -1, -1)):
        vine(px, cx, cy, sx, sy, True, rng)
        vine(px, cx, cy, sx, sy, False, rng, 24)
    # Moss clumps creeping over the frame band.
    for _ in range(40):
        side = rng.choice("tblr")
        if side in "tb":
            x, y = rng.randint(24, W - 25), 1 if side == "t" else H - 4
        else:
            x, y = 1 if side == "l" else W - 4, rng.randint(20, H - 21)
        for _ in range(rng.randint(3, 6)):
            put(px, x + rng.randint(-1, 2), y + rng.randint(0, 2), rng.choice(MOSS))


def recess(px, box, rng, fill_c=RECESS, nails=False):
    x0, y0, x1, y1 = box
    corners = {(x0, y0), (x1, y0), (x0, y1), (x1, y1)}
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if (x, y) in corners:
                continue
            on_edge = x in (x0, x1) or y in (y0, y1)
            if on_edge:
                put(px, x, y, OUTLINE)
            elif y == y0 + 1 or x == x0 + 1:
                put(px, x, y, jitter(RECESS_SHADE, rng, 3))
            elif y == y1 - 1 or x == x1 - 1:
                put(px, x, y, jitter(RECESS_EDGE, rng, 6))
            else:
                put(px, x, y, jitter(fill_c, rng, 4))
    # Chips and cracks on the rim keep the edges uneven.
    for _ in range(3):
        x = rng.randint(x0 + 1, x1 - 1)
        put(px, x, rng.choice((y0, y1)), jitter(RECESS_EDGE, rng, 8))
    if nails:
        for x, y in ((x0 + 2, y0 + 2), (x1 - 2, y0 + 2)):
            put(px, x, y, IRON)


def draw_cat_well(px, rng):
    x0, y0, x1, y1 = CAT_WELL
    recess(px, (x0 - 1, y0 - 1, x1 + 1, y1 + 1), rng, fill_c=(34, 28, 20))
    # Patch of earth with grass tufts where the cat rests.
    for y in range(y1 - 4, y1):
        for x in range(x0 + 1, x1):
            put(px, x, y, jitter(EARTH, rng, 5))
    for x in range(x0 + 1, x1):
        put(px, x, y1 - 4, MOSS[0] if x % 3 else MOSS[1])
        if rng.random() < 0.25:
            put(px, x, y1 - 5, MOSS[1])


def draw_banner(px, box, rng):
    x0, y0, x1, y1 = box
    fill(px, (x0 + 5, y0, x1 - 5, y1), OUTLINE)
    fill(px, (x0 + 6, y0 + 1, x1 - 6, y1 - 1), WOOD, rng, 4)
    fill(px, (x0 + 6, y1 - 2, x1 - 6, y1 - 1), WOOD_DARK)
    for _ in range(5):
        x, y = rng.randint(x0 + 7, x1 - 14), rng.randint(y0 + 2, y1 - 3)
        for i in range(rng.randint(4, 9)):
            put(px, x + i, y, WOOD_DARK)
    for ex, sx in ((x0, 1), (x1, -1)):
        for i in range(6):
            for y in range(y0 + 1 + (i == 0), y1 - (i == 0)):
                c = OUTLINE if i == 0 or y in (y0 + 1, y1 - 1) else STONE[i % 3]
                put(px, ex + sx * i, y, c)
        put(px, ex + sx * 3, (y0 + y1) // 2, IRON)  # rivet
    for _ in range(4):
        put(px, rng.randint(x0 + 8, x1 - 8), y0 + 1, rng.choice(MOSS))


def make_panel():
    rng = random.Random(23)
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = img.load()
    draw_base(px, rng)
    draw_vines_and_moss(px, rng)
    for x, y in ARMOUR_SLOTS:
        recess(px, (x, y, x + SLOT - 1, y + SLOT - 1), rng, fill_c=WOOD_DARK, nails=True)
    draw_cat_well(px, rng)
    gx, gy = GRID_ORIGIN
    for row in range(ROWS):
        for col in range(COLS):
            x0, y0 = gx + col * (SLOT + GAP), gy + row * (SLOT + GAP)
            recess(px, (x0, y0, x0 + SLOT - 1, y0 + SLOT - 1), rng)
    draw_banner(px, TITLE_BANNER, rng)
    draw_banner(px, NAME_BANNER, rng)
    return img


def main():
    out_dir = os.path.join("assets", "ui", "inventory")
    os.makedirs(out_dir, exist_ok=True)
    make_panel().save(os.path.join(out_dir, "panel.png"))


if __name__ == "__main__":
    main()
