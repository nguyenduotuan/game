"""Generates the PvP arena art: three themed backdrops, recoloured tile sheets and the
respawn balloon. Original work, released under CC0. Requires Pillow (development-time only).

Run from the project root:  python3 assets/placeholder/generate_arenas.py

  assets/backgrounds/bg_arena_forest.png      flattened forest backdrop (from the existing layers)
  assets/backgrounds/bg_arena_snow.png        snowy mountain backdrop
  assets/backgrounds/bg_arena_rooftops.png    sunset city skyline backdrop
  assets/tilesets/snow_tiles.png              forest tile sheet recoloured to snow and ice
  assets/tilesets/rooftop_tiles.png           forest tile sheet recoloured to roof tiles and slate
  assets/sprites/respawn_balloon.png          the balloon that carries a cat back into the arena

Backdrops are 480x270 (the whole screen: the PvP camera is fixed).
"""
import colorsys
import math
import random

from PIL import Image, ImageDraw

W, H = 480, 270


# ------------------------------------------------------------------ helpers

def lerp(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))


def gradient(top, bottom, size=(W, H)):
    img = Image.new("RGBA", size)
    d = ImageDraw.Draw(img)
    for y in range(size[1]):
        d.line([(0, y), (size[0], y)], fill=lerp(top, bottom, y / (size[1] - 1)) + (255,))
    return img


def recolor(img, mapper):
    out = img.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            h, s, v = mapper(h, s, v)
            nr, ng, nb = colorsys.hsv_to_rgb(h % 1.0, max(0.0, min(1.0, s)), max(0.0, min(1.0, v)))
            px[x, y] = (round(nr * 255), round(ng * 255), round(nb * 255), a)
    return out


def is_green(h, s):
    return 0.17 < h < 0.5 and s > 0.18


# ------------------------------------------------------------------ forest

def forest_backdrop():
    out = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    for name in ("far", "trees_far", "fog", "trees_mid", "bushes"):
        layer = Image.open(f"assets/backgrounds/bg_{name}.png").convert("RGBA")
        out.alpha_composite(layer)
    return out


# ------------------------------------------------------------------ snow

def mountain_layer(base_y, peak_min, peak_max, body, cap, seed, cap_depth):
    rng = random.Random(seed)
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    x = -20
    while x < W + 20:
        half = rng.randint(40, 80)
        peak = rng.randint(peak_min, peak_max)
        cx = x + half
        d.polygon([(x, base_y), (cx, peak), (x + 2 * half, base_y)], fill=body)
        for y in range(peak, peak + cap_depth):
            spread = (y - peak) * half / (base_y - peak)
            d.line([(cx - spread, y), (cx + spread, y)], fill=cap)
        x += rng.randint(int(half * 0.9), int(half * 1.5))
    d.rectangle([0, base_y, W, H], fill=body)
    return img


def pine_row(y, seed, color, size):
    rng = random.Random(seed)
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    x = rng.randint(0, 14)
    while x < W:
        h = rng.randint(size, size + 10)
        for tier in range(4):
            top = y - h + tier * h // 4
            half = 3 + tier * 3
            d.polygon([(x, top), (x - half, top + h // 3), (x + half, top + h // 3)], fill=color)
        d.rectangle([x - 1, y - 2, x, y], fill=color)
        x += rng.randint(14, 26)
    return img


def snow_backdrop():
    out = gradient((150, 190, 226), (226, 240, 250))
    rng = random.Random(7)
    d = ImageDraw.Draw(out)
    for _ in range(40):  # faint stars of light in the haze
        d.point((rng.randint(0, W - 1), rng.randint(0, 120)), fill=(255, 255, 255, 255))
    out.alpha_composite(mountain_layer(200, 70, 110, (146, 170, 204, 255), (236, 244, 252, 255), 3, 26))
    out.alpha_composite(mountain_layer(226, 110, 150, (104, 130, 170, 255), (222, 234, 248, 255), 11, 20))
    out.alpha_composite(pine_row(250, 5, (60, 86, 112, 255), 34))
    out.alpha_composite(pine_row(274, 9, (38, 60, 84, 255), 40))
    return out


def snow_tiles(img):
    def mapper(h, s, v):
        if is_green(h, s):  # grass and moss become snow
            return 0.56, 0.10 + 0.18 * s, min(1.0, v * 1.15 + 0.22)
        return 0.6, s * 0.35, min(1.0, v * 1.05 + 0.05)  # earth and stone become cold rock
    return recolor(img, mapper)


# ------------------------------------------------------------------ rooftops

def skyline(base_y, min_h, max_h, color, window, seed, lit_ratio):
    rng = random.Random(seed)
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    x = -4
    while x < W:
        w = rng.randint(22, 44)
        h = rng.randint(min_h, max_h)
        d.rectangle([x, base_y - h, x + w, H], fill=color)
        if rng.random() < 0.4:  # a small tower on top
            d.rectangle([x + w // 3, base_y - h - 8, x + w // 3 + 4, base_y - h], fill=color)
        for wy in range(base_y - h + 5, base_y - 4, 8):
            for wx in range(x + 4, x + w - 4, 7):
                if rng.random() < lit_ratio:
                    d.rectangle([wx, wy, wx + 2, wy + 3], fill=window)
        x += w + rng.randint(0, 6)
    return img


def rooftop_backdrop():
    out = Image.new("RGBA", (W, H))
    d = ImageDraw.Draw(out)
    stops = [(0, (70, 50, 110)), (90, (186, 84, 120)), (170, (244, 140, 84)), (H - 1, (252, 196, 120))]
    for y in range(H):
        for (y0, c0), (y1, c1) in zip(stops, stops[1:]):
            if y0 <= y <= y1:
                d.line([(0, y), (W, y)], fill=lerp(c0, c1, (y - y0) / (y1 - y0)) + (255,))
    sun = (W // 2 + 60, 150)
    for r, color in ((46, (255, 214, 140)), (36, (255, 232, 170)), (28, (255, 246, 206))):
        d.ellipse([sun[0] - r, sun[1] - r, sun[0] + r, sun[1] + r], fill=color + (255,))
    rng = random.Random(4)
    for _ in range(50):
        d.point((rng.randint(0, W - 1), rng.randint(0, 70)), fill=(255, 236, 220, 255))
    out.alpha_composite(skyline(226, 40, 90, (112, 66, 112, 255), (255, 200, 120, 255), 2, 0.25))
    out.alpha_composite(skyline(250, 40, 100, (76, 44, 86, 255), (255, 214, 140, 255), 6, 0.35))
    return out


def rooftop_tiles(img):
    def mapper(h, s, v):
        if is_green(h, s):  # grass and moss become terracotta roof tiles
            return 0.03 + (h - 0.17) * 0.08, 0.55 + 0.2 * s, v * 0.95
        return 0.66, s * 0.45, v * 0.85  # earth and stone become slate
    return recolor(img, mapper)


# ------------------------------------------------------------------ balloon

def balloon():
    """A 24x40 hot-air balloon with ropes ending in a hook ring, facing the viewer."""
    img = Image.new("RGBA", (24, 40), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    outline = (45, 28, 30, 255)
    stripes = [(232, 84, 72, 255), (252, 214, 120, 255), (232, 84, 72, 255), (252, 214, 120, 255), (232, 84, 72, 255)]
    d.ellipse([1, 0, 22, 25], fill=outline)
    d.ellipse([2, 1, 21, 24], fill=stripes[0])
    for i, color in enumerate(stripes):
        x0 = 3 + i * 4
        d.rectangle([x0, 4, x0 + 3, 22], fill=color)
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).ellipse([2, 1, 21, 24], fill=255)
    body = img.copy()
    img = Image.new("RGBA", img.size, (0, 0, 0, 0))
    img.paste(body, (0, 0), mask)
    d = ImageDraw.Draw(img)
    d.ellipse([1, 0, 22, 25], outline=outline)
    d.arc([5, 2, 12, 12], 200, 290, fill=(255, 255, 255, 200))
    d.polygon([(8, 24), (16, 24), (14, 27), (10, 27)], fill=outline)
    d.line([(9, 27), (10, 33)], fill=outline)
    d.line([(14, 27), (13, 33)], fill=outline)
    d.rectangle([9, 33, 14, 36], outline=(204, 152, 72, 255))
    return img


def main():
    forest_backdrop().save("assets/backgrounds/bg_arena_forest.png")
    snow_backdrop().save("assets/backgrounds/bg_arena_snow.png")
    rooftop_backdrop().save("assets/backgrounds/bg_arena_rooftops.png")
    tiles = Image.open("assets/tilesets/forest_cave_tiles.png").convert("RGBA")
    snow_tiles(tiles).save("assets/tilesets/snow_tiles.png")
    rooftop_tiles(tiles).save("assets/tilesets/rooftop_tiles.png")
    balloon().save("assets/sprites/respawn_balloon.png")
    print("arena art generated")


if __name__ == "__main__":
    main()
