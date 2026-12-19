"""Generates the placeholder pixel art used until real assets replace it.

Run from the project root:  python3 assets/placeholder/generate_placeholder_art.py
Requires Pillow (development-time only; the game itself has no dependency on it).

Everything here is original, procedurally drawn work released under CC0, so it
can be replaced or deleted freely. Output files:
  assets/tilesets/forest_cave_tiles.png      4x2 atlas of 16x16 tiles
  assets/backgrounds/bg_far.png / bg_mid.png / bg_near.png   480x270, tile horizontally
  assets/sprites/cat_placeholder.png         16x16 cat facing right
"""
import math
import random

from PIL import Image

OUTLINE = (14, 22, 24, 255)

# Dirt / ground
DIRT = [(27, 58, 51), (31, 66, 57), (36, 75, 64), (24, 50, 44)]
ROOT = (107, 74, 50)
GRASS_DARK = (45, 106, 74)
GRASS_MID = (74, 154, 90)
GRASS_LIGHT = (134, 192, 108)
# Stone
STONE = [(44, 62, 63), (52, 76, 76), (62, 88, 86), (38, 54, 55)]
STONE_CRACK = (28, 40, 41)
# Decor
CAP_RED = (201, 64, 62)
CAP_DARK = (150, 44, 52)
SPOT = (241, 230, 208)
STEM = (232, 216, 192)
FLOWER = (232, 130, 160)
# Cat
CAT_ORANGE = (244, 162, 89)
CAT_STRIPE = (217, 128, 58)
CAT_BELLY = (251, 232, 200)
CAT_NOSE = (232, 130, 143)
CAT_EYE = (30, 31, 51)


def new_image(w, h):
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


def put(img, x, y, color):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), color if len(color) == 4 else (*color, 255))


def noise_fill(img, palette, rng, weights=(5, 3, 2, 1)):
    for y in range(img.height):
        for x in range(img.width):
            put(img, x, y, rng.choices(palette, weights)[0])


def add_outline(img, color=OUTLINE):
    """Surrounds every opaque pixel with an outline pixel (in transparent space)."""
    src = img.copy()
    for y in range(img.height):
        for x in range(img.width):
            if src.getpixel((x, y))[3] != 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < img.width and 0 <= ny < img.height and src.getpixel((nx, ny))[3] != 0:
                    put(img, x, y, color)
                    break


# ---------------------------------------------------------------- tiles

def dirt_tile(rng):
    tile = new_image(16, 16)
    noise_fill(tile, DIRT, rng)
    for _ in range(3):
        put(tile, rng.randrange(16), rng.randrange(16), ROOT)
    return tile


def grass_tile(rng):
    tile = dirt_tile(rng)
    for x in range(16):
        depth = 3 + (rng.random() < 0.45) + (rng.random() < 0.15)
        for y in range(depth):
            put(tile, x, y, GRASS_MID)
        put(tile, x, depth - 1, GRASS_DARK)
        if rng.random() < 0.6:
            put(tile, x, 0, GRASS_LIGHT)
    return tile


def stone_tile(rng):
    tile = new_image(16, 16)
    noise_fill(tile, STONE, rng)
    x, y = rng.randrange(4, 12), 0
    for y in range(0, 16, 2):
        put(tile, x, y, STONE_CRACK)
        put(tile, x, y + 1, STONE_CRACK)
        x = max(1, min(14, x + rng.choice((-1, 0, 1))))
    return tile


def moss_stone_tile(rng):
    tile = stone_tile(rng)
    for x in range(16):
        length = 2 + (rng.random() < 0.5) + (rng.random() < 0.25)
        for y in range(16 - length, 16):
            put(tile, x, y, GRASS_MID)
        put(tile, x, 15 - length + 1, GRASS_DARK)
        put(tile, x, 15, GRASS_LIGHT if rng.random() < 0.3 else GRASS_MID)
    return tile


def mushroom_tile():
    tile = new_image(16, 16)
    for x in range(6, 11):  # stem
        for y in range(12, 16):
            if 7 <= x <= 9:
                put(tile, x, y, STEM)
    cap = [(4, 11), (5, 10), (6, 9), (7, 9), (8, 9), (9, 9), (10, 9), (11, 10), (12, 11)]
    for cx, cy in cap:
        for y in range(cy, 12):
            put(tile, cx, y, CAP_RED)
    for x in range(4, 13):
        put(tile, x, 11, CAP_DARK)
    for x, y in ((6, 10), (9, 10), (8, 9)):
        put(tile, x, y, SPOT)
    add_outline(tile)
    return tile


def tuft_tile():
    tile = new_image(16, 16)
    for x, height in ((5, 3), (7, 5), (8, 4), (10, 3), (11, 2)):
        for y in range(15 - height, 16):
            put(tile, x, y, GRASS_MID if y > 15 - height else GRASS_LIGHT)
    return tile


def vine_tile(rng):
    tile = new_image(16, 16)
    x = 8
    for y in range(16):
        put(tile, x, y, GRASS_DARK)
        put(tile, x + 1, y, GRASS_MID)
        if y % 4 == 2:
            put(tile, x - 1, y, GRASS_MID)
            put(tile, x + 2, y + 1, GRASS_LIGHT)
        if y % 5 == 4:
            x += rng.choice((-1, 1))
    return tile


def flower_tile():
    tile = new_image(16, 16)
    for y in range(11, 16):
        put(tile, 8, y, GRASS_MID)
    put(tile, 7, 13, GRASS_MID)
    for x, y in ((8, 9), (7, 10), (9, 10), (8, 11)):
        put(tile, x, y, FLOWER)
    put(tile, 8, 10, SPOT)
    return tile


def make_tileset():
    rng = random.Random(7)
    atlas = new_image(64, 32)
    tiles = [
        (0, 0, grass_tile(rng)), (1, 0, dirt_tile(rng)),
        (2, 0, stone_tile(rng)), (3, 0, moss_stone_tile(rng)),
        (0, 1, mushroom_tile()), (1, 1, tuft_tile()),
        (2, 1, vine_tile(rng)), (3, 1, flower_tile()),
    ]
    for col, row, tile in tiles:
        atlas.paste(tile, (col * 16, row * 16))
    atlas.save("assets/tilesets/forest_cave_tiles.png")


# ---------------------------------------------------------------- backgrounds

W, H = 480, 270
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def wrap_dx(a, b):
    d = abs(a - b) % W
    return min(d, W - d)


def make_far():
    img = new_image(W, H)
    top, bottom = (13, 36, 35), (29, 74, 66)
    blobs = [(90, 70, 70, 34), (300, 40, 90, 28), (420, 110, 55, 22)]
    for y in range(H):
        t = y / (H - 1)
        base = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
        for x in range(W):
            level = sum(math.exp(-((wrap_dx(x, bx) / rx) ** 2 + ((y - by) / ry) ** 2)) for bx, by, rx, ry in blobs)
            threshold = (BAYER[y % 4][x % 4] + 0.5) / 16
            if level > 0.55 + threshold * 0.3:
                put(img, x, y, (169, 212, 180))
            elif level > 0.3 + threshold * 0.3:
                put(img, x, y, (79, 128, 112))
            else:
                put(img, x, y, base)
    img.save("assets/backgrounds/bg_far.png")


def ridge(x, base, parts):
    return base + sum(a * math.sin(2 * math.pi * k * x / W + p) for a, k, p in parts)


def make_mid():
    img = new_image(W, H)
    back = [(14, 3, 2.2), (7, 6, 0.4), (3, 13, 1.1)]
    for x in range(W):  # farther, lighter ridge
        for y in range(int(ridge(x, 118, back)), H):
            put(img, x, y, (33, 78, 68))
    parts = [(16, 2, 0.3), (9, 5, 1.0), (4, 11, 2.0)]
    for x in range(W):
        top = int(ridge(x, 160, parts))
        for y in range(top, H):
            put(img, x, y, (37, 86, 74))
        put(img, x, top, (58, 118, 96))
        put(img, x, top + 1, (47, 102, 85))
    img.save("assets/backgrounds/bg_mid.png")


def make_near():
    img = new_image(W, H)
    rng = random.Random(11)
    trunk_xs = [40, 150, 250, 370, 440]
    for tx in trunk_xs:
        width = rng.choice((12, 14, 16))
        for y in range(H):
            for dx in range(width):
                shade = (16, 48, 42) if dx < width - 4 else (24, 66, 56)
                if rng.random() < 0.08:
                    shade = (12, 36, 32)
                put(img, (tx + dx) % W, y, shade)
    parts = [(10, 3, 0.5), (6, 7, 1.7), (3, 13, 0.2)]
    for x in range(W):  # ragged canopy along the top edge
        bottom = int(ridge(x, 34, parts)) + rng.randrange(-2, 3)
        for y in range(bottom):
            put(img, x, y, (14, 44, 38) if y < bottom - 4 else (22, 70, 58))
    for _ in range(26):  # hanging vines
        vx = rng.randrange(W)
        for y in range(rng.randrange(40, 120)):
            put(img, vx % W, y, (20, 70, 56))
            if y % 6 == 3:
                put(img, (vx + 1) % W, y, (45, 106, 74))
    img.save("assets/backgrounds/bg_near.png")


# ---------------------------------------------------------------- cat

def make_cat():
    cat = new_image(16, 16)

    def rect(x0, y0, x1, y1, color):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                put(cat, x, y, color)

    rect(4, 7, 11, 11, CAT_ORANGE)        # body
    rect(5, 12, 10, 12, CAT_BELLY)        # belly
    rect(9, 4, 14, 9, CAT_ORANGE)         # head
    for x, y in ((9, 3), (9, 2), (10, 3), (13, 3), (13, 2), (12, 3)):
        put(cat, x, y, CAT_ORANGE)        # ears
    rect(4, 12, 5, 14, CAT_ORANGE)        # back leg
    rect(10, 12, 11, 14, CAT_ORANGE)      # front leg
    rect(7, 12, 8, 14, CAT_STRIPE)        # far legs
    for x, y in ((2, 11), (1, 10), (1, 9), (1, 8), (2, 7), (3, 6)):
        put(cat, x, y, CAT_ORANGE)        # tail
    put(cat, 3, 6, CAT_STRIPE)
    for x, y in ((5, 7), (7, 7), (9, 7), (6, 8), (10, 5), (12, 5)):
        put(cat, x, y, CAT_STRIPE)        # stripes
    put(cat, 12, 6, CAT_EYE)
    put(cat, 14, 7, CAT_NOSE)
    add_outline(cat)
    cat.save("assets/sprites/cat_placeholder.png")


if __name__ == "__main__":
    make_tileset()
    make_far()
    make_mid()
    make_near()
    make_cat()
    print("placeholder art generated")
