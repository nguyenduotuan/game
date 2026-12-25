"""Generates the hub structures for classes and level progression.

class_shrine.png and rune_totem.png: three 48 x 64 cells in one row, bottom-centred
(base, additive glow, ground shadow) - the same layout as profile_statue.png.
teleporter_dais.png: the stone platform under the hub's game-mode rune (base, glow).
Run from the project root: python3 assets/placeholder/generate_hub_structures.py
"""
from PIL import Image

CW, CH = 48, 64
OUTLINE = (24, 16, 12)
WOOD = [(70, 42, 24), (94, 58, 32), (122, 78, 42), (150, 100, 56)]
STONE = [(44, 58, 60), (60, 78, 78), (78, 98, 94), (104, 126, 118)]
MOSS = [(44, 112, 74), (86, 176, 96)]
GLOW_WARM = (255, 200, 110)
GLOW_RUNE = (120, 255, 220)
MASKS = [(214, 140, 70), (120, 84, 60), (232, 214, 186), (210, 150, 60), (130, 140, 160)]


def h01(x, y, seed=0):
    n = (x * 73856093 ^ y * 19349663 ^ seed * 83492791) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return (n & 0xFFFF) / 0xFFFF


def put(img, x, y, c):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), c if len(c) == 4 else (*c, 255))


def rect(img, x0, y0, x1, y1, c):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            put(img, x, y, c)


def outline(img):
    src = img.copy()
    for y in range(img.height):
        for x in range(img.width):
            if src.getpixel((x, y))[3] == 0 and any(
                    0 <= x + dx < img.width and 0 <= y + dy < img.height and src.getpixel((x + dx, y + dy))[3] > 0
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                put(img, x, y, OUTLINE)


def shadow():
    img = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
    for x in range(6, 42):
        d = abs(x - 24) / 18
        for y in range(61, 64):
            put(img, x, y, (0, 0, 0, int(110 * (1 - d * d))))
    return img


def mask(img, cx, cy, col, glow=None):
    """A small cat mask: face 7 wide with two ear points; eyes glow on the glow layer."""
    if glow is None:
        rect(img, cx - 3, cy, cx + 3, cy + 4, col)
        put(img, cx - 3, cy - 1, col); put(img, cx + 3, cy - 1, col)
        put(img, cx - 3, cy - 2, col); put(img, cx + 3, cy - 2, col)
        dark = tuple(max(0, v - 70) for v in col)
        put(img, cx - 1, cy + 2, dark); put(img, cx + 1, cy + 2, dark)
        put(img, cx, cy + 3, (200, 110, 110))
    else:
        put(glow, cx - 1, cy + 2, (*GLOW_WARM, 255)); put(glow, cx + 1, cy + 2, (*GLOW_WARM, 255))
        for dx, dy in ((-2, 2), (2, 2), (-1, 1), (1, 1)):
            put(glow, cx + dx, cy + dy, (*GLOW_WARM, 90))


def make_shrine():
    base = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
    glow = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
    # Cabinet body with plank texture.
    for y in range(22, 62):
        for x in range(10, 38):
            plank = WOOD[1 + ((x - 10) // 5) % 2]
            if h01(x, y, 3) > 0.9:
                plank = WOOD[0]
            put(base, x, y, plank)
    # Dark open interior.
    rect(base, 14, 27, 33, 55, (34, 22, 16))
    # Open doors on the sides.
    rect(base, 6, 26, 9, 57, WOOD[2]); rect(base, 38, 26, 41, 57, WOOD[2])
    put(base, 8, 41, WOOD[3]); put(base, 39, 41, WOOD[3])
    # Peaked roof with eaves.
    for i in range(12):
        rect(base, 24 - i * 2 - 2, 10 + i, 24 + i * 2 + 1, 10 + i, WOOD[3] if i % 3 else WOOD[2])
    rect(base, 4, 21, 43, 22, WOOD[0])
    # Base step.
    rect(base, 8, 58, 39, 61, STONE[1]); rect(base, 8, 58, 39, 58, STONE[3])
    # Moss on the roof.
    for x in range(4, 44):
        if h01(x, 1, 7) > 0.55:
            put(base, x, 20, MOSS[h01(x, 2, 7) > 0.5])
    # Cat masks on pegs: two rows.
    spots = [(18, 31), (24, 31), (30, 31), (20, 44), (28, 44)]
    for (cx, cy), col in zip(spots, MASKS):
        put(base, cx, cy - 3, WOOD[3])
        mask(base, cx, cy, col)
        mask(base, cx, cy, col, glow)
    # Roof gem.
    rect(base, 23, 13, 24, 14, (255, 220, 140))
    for dx in range(-2, 4):
        for dy in range(-2, 4):
            a = 255 if 0 <= dx <= 1 and 0 <= dy <= 1 else 70
            put(glow, 23 + dx, 13 + dy, (*GLOW_WARM, a))
    outline(base)
    return base, glow


def make_totem():
    base = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
    glow = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
    # Tall carved pillar.
    for y in range(8, 60):
        for x in range(16, 32):
            shade = STONE[1] if x < 20 else STONE[2] if x < 29 else STONE[0]
            if h01(x, y, 11) > 0.88:
                shade = STONE[0]
            put(base, x, y, shade)
    # Three stacked cat heads carved out (ears stick out).
    for hy in (10, 26, 42):
        rect(base, 14, hy, 33, hy + 12, STONE[2])
        rect(base, 14, hy, 33, hy, STONE[3])
        for ex in (15, 16, 31, 32):
            put(base, ex, hy - 1, STONE[2]); put(base, ex, hy - 2, STONE[2] if ex in (15, 32) else (0, 0, 0, 0))
        rect(base, 18, hy + 4, 20, hy + 5, STONE[0]); rect(base, 27, hy + 4, 29, hy + 5, STONE[0])
        put(base, 23, hy + 8, STONE[0]); put(base, 24, hy + 8, STONE[0])
        for gx, gy in ((19, hy + 4), (28, hy + 4)):
            put(glow, gx, gy, (*GLOW_RUNE, 255)); put(glow, gx, gy + 1, (*GLOW_RUNE, 200))
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 2)):
                put(glow, gx + dx, gy + dy, (*GLOW_RUNE, 80))
        # Rune band under each head.
        for x in range(17, 31):
            if (x + hy) % 3:
                put(base, x, hy + 11, STONE[0])
                put(glow, x, hy + 11, (*GLOW_RUNE, 220 if (x + hy) % 3 == 1 else 140))
    # Wide plinth.
    rect(base, 10, 56, 37, 61, STONE[1]); rect(base, 10, 56, 37, 56, STONE[3])
    # Moss and vines.
    for y in range(10, 60):
        if h01(1, y, 5) > 0.7:
            put(base, 16 + int(h01(2, y, 5) * 3), y, MOSS[0])
    for x in range(10, 38):
        if h01(x, 3, 9) > 0.5:
            put(base, x, 55, MOSS[h01(x, 4, 9) > 0.5])
    outline(base)
    return base, glow


def save(name, base_glow):
    sheet = Image.new("RGBA", (CW * 3, CH), (0, 0, 0, 0))
    sheet.paste(base_glow[0], (0, 0))
    sheet.paste(base_glow[1], (CW, 0))
    sheet.paste(shadow(), (CW * 2, 0))
    sheet.save(f"assets/sprites/{name}.png")


def make_dais():
    """teleporter_dais.png: a 112 x 16 three-tier stone platform for the game-mode rune
    (base and additive rune-glow cells stacked vertically), bottom row on the ground."""
    w, h = 112, 16
    base = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    tiers = [(1, 110, 10, 14), (10, 101, 5, 9), (22, 89, 1, 4)]
    for i, (x0, x1, y0, y1) in enumerate(tiers):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                c = STONE[1]
                if y == y0:
                    c = STONE[3]
                elif y == y1 or x == x1:
                    c = STONE[0]
                elif x == x0:
                    c = STONE[2]
                elif (x - x0) % 12 == 0 or h01(x, y, 4 + i) > 0.88:
                    c = STONE[0]  # block joints and wear
                put(base, x, y, c)
        for x in range(x0, x1 + 1):
            if h01(x, i, 11) > 0.6:
                put(base, x, y0, MOSS[1] if h01(x, i, 12) > 0.5 else MOSS[0])
    # rune inlays on the riser of each tier
    for i, (x0, x1, y0, y1) in enumerate(tiers):
        y = y0 + 2 if i < 2 else y0 + 2
        for k, x in enumerate(range(x0 + 6, x1 - 4, 10)):
            for dx, dy in ((0, 0), (1, 0), (2, 0), (1, -1), (1, 1)) if k % 2 else ((0, 0), (2, 0), (1, 1), (0, -1), (2, -1)):
                put(base, x + dx, y + dy, (40, 90, 86))
                put(glow, x + dx, y + dy, GLOW_RUNE)
    outline(base)
    sheet = Image.new("RGBA", (w, h * 2), (0, 0, 0, 0))
    sheet.paste(base, (0, 0))
    sheet.paste(glow, (0, h))
    sheet.save("assets/sprites/teleporter_dais.png")


if __name__ == "__main__":
    save("class_shrine", make_shrine())
    save("rune_totem", make_totem())
    make_dais()
