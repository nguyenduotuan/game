"""Generates the hub koi pond decorations.

stone_lantern.png: 18 x 34 stone toro (body, additive glow) - two cells in one row.
koi_maple.png: 72 x 64 Japanese maple, bottom-centred on the ground.
koi_pond_rim.png: RIM_W x RIM_H rocks on both banks and lily pads with lotus flowers on
the water line; the water surface is row WATER_ROW. Its left edge is one tile left of
the pond's left bank column.
Run from the project root: python3 assets/placeholder/generate_koi_pond.py
Requires Pillow (development-time only). Original work, released under CC0.
"""
import math

from PIL import Image

OUTLINE = (32, 24, 28, 255)
STONE = [(70, 78, 80), (98, 108, 106), (128, 138, 132), (160, 168, 158)]
MOSS = [(54, 104, 62), (88, 150, 80)]
LIGHT = (255, 206, 120)
BARK = [(52, 34, 30), (80, 52, 40), (108, 72, 52)]
LEAVES = [(128, 26, 34), (178, 40, 40), (220, 72, 48), (246, 128, 70)]
PAD = [(40, 98, 58), (62, 140, 72), (98, 178, 92)]
LOTUS = [(226, 120, 150), (248, 178, 198), (255, 236, 160)]
RIM_W, RIM_H, WATER_ROW = 160, 20, 14


def h01(x, y, seed=0):
    n = (x * 73856093 ^ y * 19349663 ^ seed * 83492791) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return (n & 0xFFFF) / 0xFFFF


def put(img, x, y, c):
    x, y = int(x), int(y)
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), c if len(c) == 4 else (*c, 255))


def rect(img, x0, y0, x1, y1, c):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            put(img, x, y, c)


def shaded_rect(img, x0, y0, x1, y1, pal=STONE):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            c = pal[1]
            if x == x1 or y == y1:
                c = pal[0]
            elif x == x0 or y == y0:
                c = pal[3] if y == y0 else pal[2]
            elif h01(x, y, 3) > 0.86:
                c = pal[0]
            put(img, x, y, c)


def outline(img):
    src = img.copy()
    for y in range(img.height):
        for x in range(img.width):
            if src.getpixel((x, y))[3]:
                continue
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if 0 <= nx < img.width and 0 <= ny < img.height and src.getpixel((nx, ny))[3]:
                    img.putpixel((x, y), OUTLINE)
                    break


def rock(img, cx, base, rx, ry, seed):
    for y in range(int(base - 2 * ry), base + 1):
        for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
            dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - base) / (2 * ry)
            if dx * dx + dy * dy > 1.0 or y > base:
                continue
            c = STONE[1]
            if dx > 0.45 or dy > -0.25:
                c = STONE[0]
            elif dx < -0.2 and dy < -0.55:
                c = STONE[3]
            elif h01(x, y, seed) > 0.8:
                c = STONE[2]
            if dy < -0.75 and h01(x, y, seed + 5) > 0.45:
                c = MOSS[1] if dx < 0 else MOSS[0]
            put(img, x, y, c)


# ------------------------------------------------------------------ stone lantern

def lantern(glow):
    img = Image.new("RGBA", (18, 34), (0, 0, 0, 0))
    if glow:
        for y in range(16, 22):
            for x in range(6, 12):
                put(img, x, y, LIGHT)
        return img
    shaded_rect(img, 3, 30, 14, 32)  # base
    shaded_rect(img, 5, 27, 12, 29)
    shaded_rect(img, 7, 21, 10, 26)  # pillar
    shaded_rect(img, 4, 21, 13, 22)  # platform
    shaded_rect(img, 5, 15, 12, 20)  # fire box
    rect(img, 7, 16, 10, 19, (255, 196, 96))
    rect(img, 8, 16, 9, 19, (255, 236, 170))
    put(img, 7, 16, STONE[0])
    put(img, 10, 16, STONE[0])
    # roof with upturned eaves
    for i, (x0, x1) in enumerate([(7, 10), (5, 12), (3, 14), (1, 16)]):
        rect(img, x0, 10 + i, x1, 10 + i, STONE[3] if i == 0 else STONE[2])
    put(img, 0, 12, STONE[2])
    put(img, 17, 12, STONE[2])
    rect(img, 2, 14, 15, 14, STONE[0])
    rect(img, 8, 6, 9, 9, STONE[2])  # finial
    rect(img, 7, 7, 10, 8, STONE[2])
    put(img, 8, 5, STONE[3])
    for x in range(3, 15):
        if h01(x, 0, 9) > 0.55:
            put(img, x, 11 if 5 <= x <= 12 else 12, MOSS[1])
    put(img, 4, 30, MOSS[1])
    put(img, 5, 30, MOSS[0])
    outline(img)
    return img


# ------------------------------------------------------------------ maple

def maple():
    w, h = 72, 64
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    # curving trunk and two branches
    trunk = [(36 + 3 * math.sin(t * 2.2), 63 - t * 34) for t in [i / 30 for i in range(31)]]
    for i, (x, y) in enumerate(trunk):
        r = 3.2 - i * 0.06
        for xx in range(int(x - r), int(x + r) + 1):
            put(img, xx, y, BARK[2] if xx < x - 1 else BARK[1] if xx < x + 1.5 else BARK[0])
    for (x0, y0), (x1, y1) in [((36, 40), (20, 28)), ((38, 36), (54, 26)), ((36, 32), (34, 18))]:
        for t in [i / 20 for i in range(21)]:
            x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
            put(img, x, y, BARK[1])
            put(img, x + 1, y, BARK[0])
    # layered leaf clouds, flat-bottomed like a pruned garden maple
    clouds = [(18, 24, 14, 8), (54, 22, 14, 8), (36, 13, 17, 10), (28, 30, 12, 6), (46, 30, 12, 6), (36, 24, 14, 7)]
    for cx, cy, rx, ry in clouds:
        for y in range(cy - ry, cy + ry + 1):
            for x in range(cx - rx, cx + rx + 1):
                dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
                d = dx * dx + dy * dy
                if d > 1.0 - 0.25 * h01(x, y, 1):
                    continue
                n = h01(x // 2, y // 2, 2)
                if dy > 0.45:
                    c = LEAVES[0]
                elif dx < -0.1 and dy < -0.1:
                    c = LEAVES[3] if n > 0.55 else LEAVES[2]
                else:
                    c = LEAVES[1] if n > 0.35 else LEAVES[0]
                put(img, x, y, c)
    for x, y in [(12, 40), (58, 38), (44, 46), (24, 48), (52, 52)]:
        put(img, x, y, LEAVES[2])  # falling leaves
    outline(img)
    return img


# ------------------------------------------------------------------ rim

def rim():
    img = Image.new("RGBA", (RIM_W, RIM_H), (0, 0, 0, 0))
    base = WATER_ROW + 1
    for cx, rx, ry, seed in [(6, 6, 4, 1), (15, 7, 6, 2), (24, 4, 3, 3)]:
        rock(img, cx, base, rx, ry, seed)
    for cx, rx, ry, seed in [(RIM_W - 26, 5, 3, 4), (RIM_W - 16, 8, 7, 5), (RIM_W - 6, 5, 4, 6)]:
        rock(img, cx, base, rx, ry, seed)
    # lily pads (notched ellipses) and two lotus flowers on the surface
    for cx, rx in [(46, 5), (64, 4), (98, 6), (117, 4)]:
        for y in range(WATER_ROW - 1, WATER_ROW + 2):
            for x in range(cx - rx, cx + rx + 1):
                dx = (x + 0.5 - cx) / rx
                if abs(dx) > 1 or (y == WATER_ROW - 1 and abs(dx) > 0.7) or (x == cx + 1 and y == WATER_ROW - 1):
                    continue
                put(img, x, y, PAD[2] if y == WATER_ROW - 1 else PAD[1] if dx < 0.4 else PAD[0])
    for cx in (48, 100):
        y = WATER_ROW - 2
        put(img, cx - 2, y, LOTUS[0])
        put(img, cx + 2, y, LOTUS[0])
        put(img, cx - 1, y, LOTUS[1])
        put(img, cx + 1, y, LOTUS[1])
        put(img, cx, y, LOTUS[2])
        put(img, cx - 1, y - 1, LOTUS[1])
        put(img, cx + 1, y - 1, LOTUS[1])
        put(img, cx, y - 2, LOTUS[1])
        put(img, cx, y - 1, LOTUS[0])
    outline(img)
    return img


def main():
    sheet = Image.new("RGBA", (36, 34), (0, 0, 0, 0))
    sheet.paste(lantern(False), (0, 0))
    sheet.paste(lantern(True), (18, 0))
    sheet.save("assets/sprites/stone_lantern.png")
    maple().save("assets/sprites/koi_maple.png")
    rim().save("assets/sprites/koi_pond_rim.png")


if __name__ == "__main__":
    main()
