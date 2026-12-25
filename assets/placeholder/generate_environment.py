"""Generates the placeholder environment art (tiles, animated decor, water, backgrounds).

Run from the project root:  python3 assets/placeholder/generate_environment.py
Requires Pillow (development-time only; the game does not depend on it).
Everything here is original, procedurally drawn work released under CC0, so it
can be replaced or deleted freely.

Tile atlas (assets/tilesets/forest_cave_tiles.png, 16 x 8 tiles of 16 px):
  rows 0-1  ground terrain, 16 side configurations x 2 variants (column = config)
  row  2    stone terrain, 16 configurations
  row  3    water: surface, body, lily_a, lily_b (4 animation frames each)
  row  4    tuft_a, tuft_b, tuft_c, fern          (4 frames each)
  row  5    flower_pink, flower_blue, glow_mushroom, red_mushroom
  row  6    vine_a, vine_b, reed_a, reed_b
  row  7    pebble_a, pebble_b, rock (static, 1 frame each)
A terrain configuration is a bit mask of the OPEN (non-connected) sides:
  1 = top, 2 = right, 4 = bottom, 8 = left.
Keep this layout in sync with resources/forest_cave_tileset.tres.
"""
import math
import random

from PIL import Image

T = 16
W, H = 480, 270

# ---------------------------------------------------------------- palette
DIRT = [(38, 52, 44), (44, 62, 50), (52, 74, 58), (32, 44, 38)]
DIRT_RIM = (20, 30, 28)
ROOT = (104, 72, 48)
PEBBLE = [(92, 108, 100), (118, 134, 122), (70, 82, 78)]
G0, G1, G2, G3 = (150, 214, 120), (86, 176, 96), (52, 134, 82), (34, 98, 66)
MOSS = (44, 112, 74)
STONE = [(52, 68, 70), (60, 78, 78), (70, 90, 88), (44, 58, 60)]
STONE_RIM, STONE_LIGHT = (24, 32, 34), (98, 122, 116)
WATER_SURFACE, WATER_FOAM = (60, 150, 165, 140), (190, 238, 236, 225)


def put(img, x, y, color):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), color if len(color) == 4 else (*color, 255))


def wput(img, x, y, color):
    """Put with horizontal wrap-around, so layers tile seamlessly."""
    if 0 <= y < img.height:
        img.putpixel((x % img.width, y), color if len(color) == 4 else (*color, 255))


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def h01(x, y, seed=0):
    n = (x * 73856093 ^ y * 19349663 ^ seed * 83492791) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


# ---------------------------------------------------------------- terrain tiles

def profile(seed, amp):
    """Random-walk edge profile; both ends are 0 so neighbouring tiles meet flush."""
    rng = random.Random(str(seed))
    values, v = [0] * T, 0
    for i in range(1, T - 1):
        v = max(0, min(amp, v + rng.choice((-1, 0, 0, 1))))
        values[i] = v
    values[1], values[T - 2] = min(values[1], 1), min(values[T - 2], 1)
    return values


def round_corner(solid, cx, cy, r, quadrant):
    x0, x1 = (0, r) if quadrant[0] < 0 else (T - r, T)
    y0, y1 = (0, r) if quadrant[1] < 0 else (T - r, T)
    for y in range(y0, y1):
        for x in range(x0, x1):
            if math.hypot(x + 0.5 - cx, y + 0.5 - cy) > r:
                solid[y][x] = False


def run_len(solid, x, y, dx, dy, edge_open):
    """Solid pixels between (x, y) and the nearest empty pixel in that direction (99 = none)."""
    k, cx, cy = 0, x + dx, y + dy
    while 0 <= cx < T and 0 <= cy < T:
        if not solid[cy][cx]:
            return k
        k, cx, cy = k + 1, cx + dx, cy + dy
    return k if edge_open else 99


def terrain_tile(cfg, variant, kind):
    open_t, open_r, open_b, open_l = (bool(cfg >> i & 1) for i in range(4))
    rng = random.Random(f"{kind}{cfg}{variant}")
    palette = DIRT if kind == "dirt" else STONE
    pb = profile((kind, "b", variant), 3 if kind == "dirt" else 4)
    pl, pr = profile((kind, "l", variant), 2), profile((kind, "r", variant), 2)

    solid = [[True] * T for _ in range(T)]
    for y in range(T):
        for x in range(T):
            if (open_b and y >= T - pb[x]) or (open_l and x < pl[y]) or (open_r and x >= T - pr[y]):
                solid[y][x] = False
    rt, rb = 4, 5
    if open_t and open_l:
        round_corner(solid, rt, rt, rt, (-1, -1))
    if open_t and open_r:
        round_corner(solid, T - rt, rt, rt, (1, -1))
    if open_b and open_l:
        round_corner(solid, rb, T - rb, rb, (-1, 1))
    if open_b and open_r:
        round_corner(solid, T - rb, T - rb, rb, (1, 1))

    img = Image.new("RGBA", (T, T), (0, 0, 0, 0))
    for y in range(T):
        for x in range(T):
            if solid[y][x]:
                put(img, x, y, rng.choices(palette, [5, 3, 2, 2])[0])

    def interior(x, y, margin=3):
        return all(run_len(solid, x, y, dx, dy, d) > margin
                   for dx, dy, d in ((0, -1, open_t), (0, 1, open_b), (-1, 0, open_l), (1, 0, open_r)))

    for _ in range(2):  # pebbles
        x, y = rng.randrange(2, T - 3), rng.randrange(2, T - 3)
        if interior(x, y, 4) and interior(x + 1, y + 1, 4):
            for ox, oy in ((0, 0), (1, 0), (0, 1), (1, 1)):
                put(img, x + ox, y + oy, PEBBLE[1] if (ox, oy) == (0, 0) else PEBBLE[0] if oy == 0 else PEBBLE[2])
    for _ in range(2):  # roots / dark specks
        x, y = rng.randrange(2, T - 6), rng.randrange(2, T - 3)
        for i in range(rng.randrange(3, 6)):
            if interior(x + i, y, 2):
                put(img, x + i, y + (i % 2 if rng.random() < 0.5 else 0), ROOT if kind == "dirt" else STONE_RIM)
    for _ in range(5):
        x, y = rng.randrange(T), rng.randrange(T)
        if solid[y][x] and interior(x, y, 2):
            put(img, x, y, palette[3])

    gd = [3 + rng.choice((0, 0, 1, 1, 2)) for _ in range(T)]
    gd[0] = gd[T - 1] = 3
    for x in rng.sample(range(2, T - 2), 3):
        gd[x] = min(6, gd[x] + 2)  # hanging blades
    moss = {x: rng.choice((1, 2, 3)) for x in range(T) if rng.random() < 0.45}

    for y in range(T):
        for x in range(T):
            if not solid[y][x]:
                continue
            du = run_len(solid, x, y, 0, -1, open_t)
            dd = run_len(solid, x, y, 0, 1, open_b)
            dl = run_len(solid, x, y, -1, 0, open_l)
            dr = run_len(solid, x, y, 1, 0, open_r)
            side = min(dl, dr)
            if kind == "dirt":
                if dd == 0:
                    put(img, x, y, DIRT_RIM)
                elif dd == 1:
                    put(img, x, y, DIRT[3])
                if side == 0:
                    put(img, x, y, MOSS if rng.random() < 0.6 else DIRT_RIM)
                elif side == 1:
                    put(img, x, y, DIRT[3])
                if du < gd[x]:
                    put(img, x, y, (G0 if rng.random() < 0.5 else G1) if du == 0 else G1 if du == 1 else G2 if du == 2 else G3)
                elif du == gd[x]:
                    put(img, x, y, DIRT[3])
                elif side < 2 and du < 99 and du < 9:
                    put(img, x, y, G2 if side == 0 else G3)
            else:
                if du == 0:
                    put(img, x, y, STONE_LIGHT)
                if dd == 0 or side == 0:
                    put(img, x, y, STONE_RIM)
                elif dd == 1 or side == 1:
                    put(img, x, y, STONE[3])
                if x in moss and dd < moss[x] and dd < 99:
                    put(img, x, y, G2 if dd == 0 else G3)

    if open_b and kind == "dirt":  # hanging roots
        for x in rng.sample(range(2, T - 2), 2):
            for y in range(T - pb[x] - 1, T - pb[x] + rng.choice((1, 2, 3))):
                put(img, x, min(y, T - 1), ROOT)
    return img


# ---------------------------------------------------------------- animated decor

def blade(img, x0, height, lean, sway, colors, base_y=15):
    for i in range(height + 1):
        t = i / max(height, 1)
        x = round(x0 + (lean + sway) * t * t)
        put(img, x, base_y - i, colors[min(len(colors) - 1, int(t * len(colors)))])


def sway_of(frame, phase, amount=1.0):
    return math.sin(2 * math.pi * (frame / 4 + phase)) * amount


def tuft(blades, phase):
    frames = []
    for f in range(4):
        img = Image.new("RGBA", (T, T), (0, 0, 0, 0))
        for x, height, lean in blades:
            blade(img, x, height, lean, sway_of(f, phase, 1.4), (G3, G2, G1, G0))
        frames.append(img)
    return frames


def fern(phase):
    frames = []
    for f in range(4):
        img = Image.new("RGBA", (T, T), (0, 0, 0, 0))
        for lean, height in ((-6, 9), (6, 10), (0, 13), (-3, 11), (3, 12)):
            s = sway_of(f, phase, 1.0)
            for i in range(height + 1):
                t = i / height
                x = round(8 + (lean + s) * math.sin(t * 1.4))
                y = 15 - round(height * math.sin(t * 1.2 + 0.1) * 0.9)
                put(img, x, y, G2 if i % 3 else G1)
                if i % 2 == 0 and i > 2:
                    put(img, x - 1, y + 1, G3)
                    put(img, x + 1, y + 1, G3)
        frames.append(img)
    return frames


def flower(petal, center, phase, stem_h=9):
    frames = []
    for f in range(4):
        img = Image.new("RGBA", (T, T), (0, 0, 0, 0))
        s = sway_of(f, phase, 1.2)
        blade(img, 8, stem_h, 0, s, (G3, G2, G2), 15)
        put(img, 6, 13, G2)
        put(img, 10, 12, G2)
        hx, hy = round(8 + s), 15 - stem_h
        for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            put(img, hx + ox, hy + oy, petal)
        put(img, hx, hy, center)
        frames.append(img)
    return frames


def glow_mushroom():
    frames = []
    for f in range(4):
        glow = (0.55, 0.85, 1.0, 0.8)[f]
        img = Image.new("RGBA", (T, T), (0, 0, 0, 0))
        cap = mix((36, 128, 150), (130, 255, 235), glow)
        cap_dark = mix((24, 90, 120), (70, 190, 205), glow)
        for cx, cy, rx, ry, stem in ((6.5, 10.0, 4.2, 3.2, 13), (11.5, 12.6, 2.6, 2.0, 15)):
            for y in range(16):
                for x in range(16):
                    d = math.hypot((x + 0.5 - cx) / (rx + 3.2), (y + 0.5 - cy) / (ry + 3.2))
                    if 0 < d < 1 and img.getpixel((x, y))[3] == 0:
                        put(img, x, y, (80, 255, 225, int(70 * glow * (1 - d) ** 1.3)))
            for y in range(int(cy), stem + 1):
                put(img, int(cx), y, (196, 228, 226))
                put(img, int(cx) - 1, y, (150, 190, 192))
            for y in range(int(cy - ry) - 1, int(cy) + 1):
                for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                    d = ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2
                    if d <= 1.0 and y + 0.5 <= cy + 0.8:
                        put(img, x, y, cap if y + 0.5 < cy else cap_dark)
            put(img, int(cx) - 1, int(cy) - 2, (230, 255, 250))
            put(img, int(cx) + 1, int(cy) - 1, (230, 255, 250))
        frames.append(img)
    return frames


def red_mushroom():
    frames = []
    for f in range(4):
        img = Image.new("RGBA", (T, T), (0, 0, 0, 0))
        for cx, cy, rx, ry, stem in ((6.0, 11.0, 3.6, 2.8, 15), (11.0, 13.0, 2.4, 1.8, 15)):
            for y in range(int(cy), stem + 1):
                put(img, int(cx), y, (232, 216, 192))
            for y in range(int(cy - ry) - 1, int(cy) + 1):
                for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                    d = ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2
                    if d <= 1.0 and y + 0.5 <= cy + 0.8:
                        put(img, x, y, (201, 64, 62) if y + 0.5 < cy else (150, 44, 52))
            put(img, int(cx) - 1, int(cy) - 1, (241, 230, 208))
        frames.append(img)
    return frames


def vine(length, phase):
    frames = []
    for f in range(4):
        img = Image.new("RGBA", (T, T), (0, 0, 0, 0))
        s = sway_of(f, phase, 1.6)
        for y in range(length):
            t = y / max(length - 1, 1)
            x = round(8 + math.sin(y * 0.7) * 0.9 + s * t * t * 1.5)
            put(img, x, y, G3)
            put(img, x + 1, y, G2)
            if y % 4 == 2:
                put(img, x - 1, y, G2)
                put(img, x - 2, y + 1, G1)
            if y % 4 == 0 and y > 0:
                put(img, x + 2, y, G1)
                put(img, x + 3, y + 1, G2)
        frames.append(img)
    return frames


def reed(phase, tall):
    frames = []
    for f in range(4):
        img = Image.new("RGBA", (T, T), (0, 0, 0, 0))
        s = sway_of(f, phase, 1.3)
        for x0, h, lean in ((5, tall, -1), (9, tall - 3, 1), (12, tall - 5, 2)):
            blade(img, x0, h, lean, s, (G3, G2, G2, G1), 15)
        hx, hy = round(9 + 1 + s), 15 - (tall - 3)
        for dy in (0, 1, 2):
            put(img, hx, hy + dy, (104, 72, 48))
            put(img, hx + 1, hy + dy, (70, 48, 36))
        frames.append(img)
    return frames


def water_frames():
    surface, body, lily_a, lily_b = [], [], [], []
    for f in range(4):
        shift = f * 4
        s = Image.new("RGBA", (T, T), (0, 0, 0, 0))
        for y in range(T):
            for x in range(T):
                put(s, x, y, WATER_SURFACE if y > 1 else (WATER_SURFACE[0], WATER_SURFACE[1], WATER_SURFACE[2], 125))
        for x in range(T):
            if (x + shift) % 8 < 5:
                put(s, x, 0, WATER_FOAM)
        for x in ((2 + shift) % 16, (3 + shift) % 16, (9 + shift) % 16):
            put(s, x, 2, (120, 205, 210, 230))
        surface.append(s)

        b = Image.new("RGBA", (T, T), (0, 0, 0, 0))
        for y in range(T):
            for x in range(T):
                put(b, x, y, (22, 80, 100, 120))
        for i in range(5):
            x, y = (i * 7 + 3) % 16, (i * 5 + f * 3) % 16
            put(b, x, y, (70, 160, 176, 170))
            put(b, (x + 1) % 16, y, (70, 160, 176, 170))
        body.append(b)

        for target, flower in ((lily_a, False), (lily_b, True)):
            img = s.copy()
            dy = 0 if f % 2 == 0 else 1
            for x in range(3, 12):
                for y in range(dy, dy + 3):
                    if (x - 7.5) ** 2 / 20 + (y - dy - 1) ** 2 / 2.2 <= 1:
                        put(img, x, y, G1 if y == dy else G2)
            put(img, 8, dy + 1, WATER_SURFACE)
            put(img, 9, dy + 1, WATER_SURFACE)
            if flower:
                for ox, oy in ((0, -1), (-1, 0), (1, 0), (0, 0)):
                    put(img, 6 + ox, dy + oy, (242, 150, 178) if (ox, oy) != (0, 0) else (250, 220, 120))
            target.append(img)
    return surface, body, lily_a, lily_b


def static_tile(kind):
    img = Image.new("RGBA", (T, T), (0, 0, 0, 0))
    rng = random.Random(kind)
    if kind == "pebble_a":
        for x, y in ((4, 14), (5, 14), (6, 14), (5, 13), (9, 14), (10, 14)):
            put(img, x, y, PEBBLE[1] if y == 13 else PEBBLE[0])
        put(img, 4, 15, PEBBLE[2]); put(img, 5, 15, PEBBLE[2]); put(img, 6, 15, PEBBLE[2])
        put(img, 9, 15, PEBBLE[2]); put(img, 10, 15, PEBBLE[2])
    elif kind == "pebble_b":
        for x in range(3, 8):
            for y in (13, 14, 15):
                put(img, x, y, PEBBLE[0] if y < 15 else PEBBLE[2])
        put(img, 4, 13, PEBBLE[1]); put(img, 5, 13, PEBBLE[1])
        put(img, 11, 15, PEBBLE[0]); put(img, 12, 15, PEBBLE[2])
    else:
        for y in range(9, 16):
            for x in range(2, 14):
                if ((x - 7.5) / 6.2) ** 2 + ((y - 15.5) / 6.8) ** 2 <= 1:
                    put(img, x, y, STONE[2] if y < 12 else STONE[1] if y < 14 else STONE[3])
        for x in range(4, 9):
            put(img, x, 10, STONE_LIGHT)
        for x in range(2, 9):
            put(img, x, 11, G2) if rng.random() < 0.5 else None
        for x in range(2, 14):
            for y in range(8, 16):
                if img.getpixel((x, y))[3] and (img.getpixel((x, y - 1))[3] == 0 or img.getpixel((x - 1, y))[3] == 0 and y > 12):
                    put(img, x, y, STONE_RIM) if y < 13 else None
    return [img]


def make_tileset():
    atlas = Image.new("RGBA", (16 * T, 8 * T), (0, 0, 0, 0))

    def place(col, row, frames):
        for i, frame in enumerate(frames):
            atlas.paste(frame, ((col + i) * T, row * T))

    for variant in range(2):
        for cfg in range(16):
            place(cfg, variant, [terrain_tile(cfg, variant, "dirt")])
    for cfg in range(16):
        place(cfg, 2, [terrain_tile(cfg, 0, "stone")])
    surface, body, lily_a, lily_b = water_frames()
    place(0, 3, surface); place(4, 3, body); place(8, 3, lily_a); place(12, 3, lily_b)
    place(0, 4, tuft([(4, 5, -1), (6, 7, 0), (8, 4, 1), (10, 6, 1), (12, 3, 1)], 0.0))
    place(4, 4, tuft([(3, 4, -1), (5, 8, -1), (8, 6, 0), (11, 9, 1), (13, 4, 1)], 0.35))
    place(8, 4, tuft([(5, 3, 0), (7, 5, -1), (9, 4, 1), (11, 3, 0)], 0.7))
    place(12, 4, fern(0.15))
    place(0, 5, flower((242, 150, 178), (250, 220, 120), 0.1))
    place(4, 5, flower((150, 190, 255), (255, 244, 190), 0.55, 7))
    place(8, 5, glow_mushroom())
    place(12, 5, red_mushroom())
    place(0, 6, vine(11, 0.0)); place(4, 6, vine(15, 0.5))
    place(8, 6, reed(0.0, 14)); place(12, 6, reed(0.5, 12))
    for i, name in enumerate(("pebble_a", "pebble_b", "rock")):
        place(i, 7, static_tile(name))
    atlas.save("assets/tilesets/forest_cave_tiles.png")


# ---------------------------------------------------------------- backgrounds

BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
FOG_COLOR = (78, 132, 118)


def wrap_dx(a, b):
    d = abs(a - b) % W
    return min(d, W - d)


def make_far():
    img = Image.new("RGBA", (W, H))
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


def foliage(img, cx, cy, rx, ry, tones, seed, rough=0.4):
    """Leafy blob lit from the upper left; tones = (highlight, mid, dark, deepest)."""
    for y in range(int(cy - ry) - 2, int(cy + ry) + 3):
        for x in range(int(cx - rx) - 2, int(cx + rx) + 3):
            dx, dy = (x - cx) / rx, (y - cy) / ry
            if dx * dx + dy * dy + (h01(x // 2, y // 2, seed) * 2 - 1) * rough < 1.0:
                shade = dx * 0.45 + dy * 0.55 + (h01(x, y, seed + 1) - 0.5) * 0.35
                index = 0 if shade < -0.35 else 1 if shade < 0.15 else 2 if shade < 0.55 else 3
                wput(img, x, y, tones[index])


def tree(img, tx, base_y, top_y, trunk_w, pal, seed, crown_rx, crown_ry, crowns=4):
    span = max(base_y - top_y, 1)
    for y in range(top_y, base_y + 1):
        t = (y - top_y) / span
        w = int(trunk_w * (1 + 0.9 * max(0.0, (t - 0.82) / 0.18)))
        for dx in range(-(w // 2), w // 2 + 1):
            color = pal["trunk_rim"] if dx <= -(w // 2) + 1 else pal["trunk_dark"] if dx >= w // 2 - 1 else pal["trunk"]
            if h01(tx + dx, y // 3, seed) > 0.86:
                color = pal["trunk_dark"]
            wput(img, tx + dx, y, color)
    rng = random.Random(seed)
    for _ in range(2):  # branches
        by = rng.randrange(top_y + 8, top_y + span // 2)
        side = rng.choice((-1, 1))
        for i in range(10):
            wput(img, tx + side * (trunk_w // 2 + i), by - i // 2, pal["trunk"])
            wput(img, tx + side * (trunk_w // 2 + i), by - i // 2 + 1, pal["trunk_dark"])
    for i in range(crowns):
        foliage(img, tx + rng.randint(-crown_rx // 2, crown_rx // 2), top_y + rng.randint(-crown_ry // 2, crown_ry // 3),
                crown_rx * rng.uniform(0.7, 1.0), crown_ry * rng.uniform(0.7, 1.0), pal["leaf"], seed + i * 7)


def palette(fog, trunk, leaf, fog_color=FOG_COLOR):
    return {
        "trunk": mix(trunk[0], fog_color, fog), "trunk_rim": mix(trunk[1], fog_color, fog), "trunk_dark": mix(trunk[2], fog_color, fog),
        "leaf": tuple(mix(c, fog_color, fog) for c in leaf),
    }


LEAF_TONES = ((64, 150, 108), (40, 108, 84), (28, 78, 66), (20, 58, 52))
TRUNK_TONES = ((32, 66, 58), (62, 108, 90), (20, 46, 42))


def make_trees_far():
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    pal = palette(0.62, TRUNK_TONES, LEAF_TONES)
    for i, tx in enumerate(range(20, W, 62)):
        top = 78 + int(h01(i, 1) * 40)
        tree(img, tx + int(h01(i, 2) * 20), 214, top, 5, pal, 100 + i, 18, 15, 3)
    for y in range(206, H):  # misty floor
        for x in range(W):
            put(img, x, y, mix(FOG_COLOR, (30, 72, 64), min(1.0, (y - 206) / 40)))
    img.save("assets/backgrounds/bg_trees_far.png")


def make_trees_mid():
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    pal = palette(0.28, TRUNK_TONES, LEAF_TONES)
    for i, tx in enumerate((40, 150, 262, 372, 455)):
        tree(img, tx + int(h01(i, 5) * 14), 238, 70 + int(h01(i, 6) * 30), 12, pal, 200 + i * 11, 30, 22, 5)
    for y in range(232, H):
        for x in range(W):
            put(img, x, y, (24, 62, 54))
    img.save("assets/backgrounds/bg_trees_mid.png")


def make_bushes():
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    tones = tuple(mix(c, FOG_COLOR, 0.12) for c in ((70, 158, 110), (44, 118, 88), (30, 86, 70), (20, 62, 54)))
    rng = random.Random(5)
    for k in range(10):
        bx = k * 48 + rng.randint(0, 14)
        width, height = rng.randint(18, 30), rng.randint(12, 22)
        for _ in range(3):
            foliage(img, bx + rng.randint(-width // 2, width // 2), 232 - height // 2 - rng.randint(0, 6),
                    width * rng.uniform(0.55, 0.9), height * rng.uniform(0.7, 1.0), tones, 300 + k * 13 + _)
        for _ in range(5):  # ferns
            fx = bx + rng.randint(-width, width)
            lean = rng.choice((-1, 1))
            for i in range(rng.randint(9, 16)):
                wput(img, fx + int(lean * i * 0.55), 230 - int(i * 1.15 - i * i * 0.02), tones[1] if i % 3 else tones[0])
    for y in range(228, H):
        for x in range(W):
            put(img, x, y, (22, 64, 54))
    img.save("assets/backgrounds/bg_bushes.png")


def make_near():
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    rng = random.Random(11)
    pal = {"trunk": (16, 44, 40), "trunk_rim": (34, 84, 70), "trunk_dark": (10, 30, 28)}
    for i, tx in enumerate((40, 150, 250, 370, 440)):
        tree(img, tx, 262, 20, rng.choice((14, 16, 18)), {**pal, "leaf": ((24, 70, 58), (16, 50, 44), (12, 38, 36), (8, 28, 28))},
             500 + i * 9, 1, 1, 0)
    parts = [(10, 3, 0.5), (6, 7, 1.7), (3, 13, 0.2)]
    for x in range(W):  # ragged canopy
        bottom = int(34 + sum(a * math.sin(2 * math.pi * k * x / W + p) for a, k, p in parts)) + rng.randrange(-2, 3)
        for y in range(bottom):
            wput(img, x, y, (14, 44, 38) if y < bottom - 4 else (22, 70, 58))
    for _ in range(30):  # hanging vines
        vx = rng.randrange(W)
        for y in range(rng.randrange(40, 130)):
            wput(img, vx, y, (20, 70, 56))
            if y % 6 == 3:
                wput(img, vx + 1, y, (45, 106, 74))
    img.save("assets/backgrounds/bg_near.png")


def make_fog():
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for y in range(120, 250):
        for x in range(W):
            band = math.exp(-((y - 205) / 24) ** 2) * (0.55 + 0.45 * math.sin(2 * math.pi * 3 * x / W + 1.3))
            band += 0.6 * math.exp(-((y - 160) / 16) ** 2) * (0.5 + 0.5 * math.sin(2 * math.pi * 2 * x / W))
            if band * 0.9 > (BAYER[y % 4][x % 4] + 0.5) / 16:
                put(img, x, y, (170, 218, 205, 70))
    img.save("assets/backgrounds/bg_fog.png")


def make_rays():
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for x0, width, strength in ((50, 30, 0.9), (170, 22, 0.7), (285, 34, 1.0), (395, 26, 0.8)):
        for y in range(0, 210):
            center = x0 + y * 0.35
            half = width / 2 + y * 0.12
            fall = (1 - y / 210) ** 1.1
            for x in range(int(center - half) - 1, int(center + half) + 2):
                v = strength * fall * max(0.0, 1 - abs(x - center) / half)
                if v > (BAYER[y % 4][x % 4] + 0.5) / 16 * 0.8:
                    wput(img, x, y, (200, 240, 210, 46))
    img.save("assets/backgrounds/bg_rays.png")


def make_leaf():
    rows = [".ll..", "lLLl.", ".lLLl", "..ll."]
    img = Image.new("RGBA", (5, 4), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x, c in enumerate(row):
            if c != ".":
                put(img, x, y, (118, 196, 120) if c == "L" else (70, 150, 92))
    img.save("assets/sprites/leaf.png")


def make_splash():
    """water_splash.png: 6 frames per row, 32 x 24 cells, row 0 small / row 1 big.
    The water surface is the bottom pixel row, centred horizontally."""
    foam, light, mid = (214, 246, 244, 255), (150, 220, 224, 255), (80, 170, 188, 255)
    heights, widths = [3, 8, 12, 9, 5, 2], [5, 9, 13, 17, 21, 24]
    sheet = Image.new("RGBA", (6 * 32, 2 * 24), (0, 0, 0, 0))
    for row, scale in enumerate((0.85, 1.3)):
        for f in range(6):
            cell = Image.new("RGBA", (32, 24), (0, 0, 0, 0))
            h, w = round(heights[f] * scale), round(widths[f] * scale)
            for x in range(-(w // 2), w // 2 + 1):
                t = abs(x) / max(w / 2, 1)
                col = h * (1 - t ** 1.6)
                if f >= 3:
                    col *= 0.55 + 0.45 * t  # the crown collapses in the middle
                col = int(col + h01(x, f, row) * 1.5)
                for k in range(col):
                    put(cell, 16 + x, 22 - k, foam if k >= col - 1 else light if k >= col - 3 else mid)
            for x in range(-(w // 2) - 3, w // 2 + 4):  # surface ripple line
                if f >= 1 and (x + f) % 3 != 0:
                    put(cell, 16 + x, 23, foam if abs(x) > w // 3 else light)
            for i in range(4):  # flying droplets
                if 1 <= f <= 4:
                    vx = (i - 1.5) * 2.2 * scale
                    put(cell, round(16 + vx * f * 1.5), round(22 - h - (3.2 * f - 0.8 * f * f) * scale - i % 2), foam)
            sheet.paste(cell, (f * 32, row * 24))
    sheet.save("assets/sprites/water_splash.png")


RUNE_GLYPH = [
    "....#....",
    "...#.#...",
    "..#...#..",
    "...#.#...",
    "....#....",
    "....#....",
    ".#..#..#.",
    "..#.#.#..",
    "...###...",
    "....#....",
    "....#....",
    "..#####..",
]


def make_teleporter():
    """teleporter.png: three 32 x 32 cells in one row, all bottom-centred.
    0 = standing rune stone with the glyph carved in, 1 = the glyph alone in
    glowing cyan (drawn additively and faded by the game), 2 = ground shadow."""
    bright, white = (96, 232, 222), (226, 255, 250)
    glyph_x, glyph_y = 12, 13
    glyph = {(glyph_x + x, glyph_y + y): x == 4
             for y, row in enumerate(RUNE_GLYPH) for x, c in enumerate(row) if c == "#"}
    sheet = Image.new("RGBA", (3 * 32, 32), (0, 0, 0, 0))

    stone = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    for y in range(2, 32):
        if y < 12:
            half = 0.8 + (y - 2) * 0.8
        elif y < 24:
            half = 8.8
        else:
            half = 8.8 - (y - 24) * 0.55
        for x in range(32):
            dx = x - 15.5
            if abs(dx) > half:
                continue
            edge = abs(dx) > half - 1 or y == 31
            shade = STONE_LIGHT if dx < -half + 2.5 and y > 6 else STONE[int(h01(x, y, 3) * 3)]
            put(stone, x, y, STONE_RIM if edge else shade)
    for pos in glyph:
        put(stone, *pos, STONE_RIM)
    sheet.paste(stone, (0, 0))

    glow = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    for (x, y) in glyph:
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if (nx, ny) not in glyph:
                put(glow, nx, ny, (*bright, 110))
    for (x, y), is_axis in glyph.items():
        put(glow, x, y, white if is_axis else bright)
    sheet.paste(glow, (32, 0))

    shadow = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    for y in range(32):
        for x in range(32):
            if ((x - 15.5) / 11.0) ** 2 + ((y - 29.5) / 2.5) ** 2 <= 1.0:
                put(shadow, x, y, (0, 0, 0, 90))
    sheet.paste(shadow, (64, 0))
    sheet.save("assets/sprites/teleporter.png")


def make_profile_statue():
    """profile_statue.png: three 48 x 48 cells in one row, all bottom-centred.
    0 = mossy stone cat sitting on a pedestal, 1 = its eyes and the paw print carved
    into the pedestal in glowing amber (drawn additively and faded by the game),
    2 = ground shadow."""
    cx = 23.5
    bright, white = (255, 196, 104), (255, 240, 200)
    solid = {}

    def fill(part, y0, y1, half_at):
        for y in range(y0, y1 + 1):
            for x in range(48):
                if abs(x - cx) <= half_at(y):
                    solid[(x, y)] = part

    def inside(p, a, b, c):
        def side(p1, p2, p3):
            return (p1[0] - p3[0]) * (p2[1] - p3[1]) - (p2[0] - p3[0]) * (p1[1] - p3[1])
        d1, d2, d3 = side(p, a, b), side(p, b, c), side(p, c, a)
        return not ((d1 < 0 or d2 < 0 or d3 < 0) and (d1 > 0 or d2 > 0 or d3 > 0))

    fill("ped", 43, 47, lambda y: 12.5)  # plinth
    fill("ped", 37, 42, lambda y: 9.5)  # shaft
    fill("ped", 35, 36, lambda y: 11.5)  # cap
    fill("cat", 22, 34, lambda y: 5.5 + (y - 22) * 0.35)  # sitting body
    for y in range(5, 24):  # head
        for x in range(48):
            if ((x - cx) / 9.5) ** 2 + ((y - 14.5) / 8.5) ** 2 <= 1.0:
                solid[(x, y)] = "cat"
    ears = []
    for side in (-1, 1):
        ear = ((cx + side * 9.0, 12.0), (cx + side * 8.0, 0.5), (cx + side * 2.5, 6.5))
        inner = ((cx + side * 7.6, 8.5), (cx + side * 7.2, 3.0), (cx + side * 4.3, 6.8))
        ears.append(inner)
        for y in range(0, 10):
            for x in range(48):
                if inside((x + 0.5, y + 0.5), *ear):
                    solid[(x, y)] = "cat"
    for i in range(0, 41):  # tail curling up the right side
        t = i / 40
        tx, ty = cx + 10.0 + 4.0 * math.sin(t * 2.6), 33.0 - 13.0 * t
        for y in range(int(ty) - 1, int(ty) + 3):
            for x in range(int(tx) - 1, int(tx) + 3):
                if math.hypot(x + 0.5 - tx, y + 0.5 - ty) <= 1.7:
                    solid[(x, y)] = "cat"

    sheet = Image.new("RGBA", (3 * 48, 48), (0, 0, 0, 0))
    stone = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    for (x, y), part in solid.items():
        edge = any((x + dx, y + dy) not in solid for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
        if edge:
            color = STONE_RIM
        elif (x - 2, y) not in solid:
            color = STONE_LIGHT
        elif (x + 2, y) not in solid:
            color = STONE[3]
        else:
            color = STONE[int(h01(x, y, 5) * 3)]
        top_edge = (x, y - 1) not in solid
        weathered = (part == "ped" and (y >= 44 or y == 35)) or (part == "cat" and top_edge)
        if not edge and weathered and h01(x, y, 9) < 0.4:
            color = (MOSS, G2, G3)[int(h01(x, y, 11) * 3)]
        put(stone, x, y, color)
    for x in (8, 9, 10, 37, 38, 39):  # grass blades beside the plinth
        top = 47 - 2 - int(h01(x, 3, 13) * 3)
        for y in range(top, 48):
            put(stone, x, y, G1 if y == top else G2)
    for inner in ears:
        for y in range(0, 10):
            for x in range(48):
                if inside((x + 0.5, y + 0.5), *inner) and (x, y) in solid:
                    put(stone, x, y, STONE[3])
    eyes = [(x, y) for x in (20, 21, 26, 27) for y in (13, 14)]
    nose_mouth = [(23, 16), (24, 16), (22, 17), (25, 17), (23, 18), (24, 18)]
    print_toes = [(21, 39), (23, 38), (24, 38), (26, 39)]
    print_pad = [(23, 40), (24, 40), (22, 41), (23, 41), (24, 41), (25, 41), (23, 42), (24, 42)]
    for pos in eyes + nose_mouth + print_toes + print_pad:
        put(stone, *pos, STONE_RIM)
    for y in range(31, 35):  # gap between the front paws
        for x in (23, 24):
            put(stone, x, y, STONE_RIM if y > 32 else STONE[3])
    sheet.paste(stone, (0, 0))

    glow = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    lit = eyes + print_toes + print_pad
    for (x, y) in lit:
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if (nx, ny) not in lit:
                put(glow, nx, ny, (*bright, 110))
    for (x, y) in lit:
        put(glow, x, y, white if (x, y) in ((20, 13), (26, 13)) else bright)
    sheet.paste(glow, (48, 0))

    shadow = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    for y in range(48):
        for x in range(48):
            if ((x - 23.5) / 15.0) ** 2 + ((y - 45.5) / 2.5) ** 2 <= 1.0:
                put(shadow, x, y, (0, 0, 0, 90))
    sheet.paste(shadow, (96, 0))
    sheet.save("assets/sprites/profile_statue.png")


HUB_LEAF_TONES = ((98, 192, 124), (60, 148, 98), (38, 104, 78), (24, 72, 62))
HUB_TRUNK_TONES = ((52, 96, 74), (96, 146, 108), (30, 62, 52))
BUSH_TONES = ((112, 208, 132), (66, 160, 100), (40, 112, 82), (26, 78, 64))


def make_hub_trees():
    """tree_a/b/c.png: 128 x 220 trunk-and-crown sprites for the hub's mid layer.
    The trunk base is the bottom edge, centred horizontally."""
    pal = palette(0.04, HUB_TRUNK_TONES, HUB_LEAF_TONES)
    for name, trunk_w, top, rx, ry, crowns, seed in (
        ("tree_a", 16, 64, 34, 24, 5, 21), ("tree_b", 20, 50, 38, 26, 5, 37), ("tree_c", 12, 80, 28, 20, 4, 53),
    ):
        img = Image.new("RGBA", (128, 220), (0, 0, 0, 0))
        tree(img, 64, 218, top, trunk_w, pal, seed, rx, ry, crowns)
        img.save("assets/sprites/%s.png" % name)


def make_hub_bushes():
    """bush_a/b/c.png: leafy bushes, bottom-centred; c carries berries."""
    for name, w, h, blobs, seed in (("bush_a", 56, 34, 4, 61), ("bush_b", 40, 26, 3, 67), ("bush_c", 72, 42, 5, 73)):
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        rng = random.Random(seed)
        for i in range(blobs):
            rx, ry = w * rng.uniform(0.2, 0.32), h * rng.uniform(0.26, 0.38)
            foliage(img, rx + (w - 2 * rx) * i / max(blobs - 1, 1), h - ry - rng.randint(0, 4), rx, ry, BUSH_TONES, seed + i * 5)
        for _ in range(4):  # fern tips
            fx = rng.randint(4, w - 5)
            lean = rng.choice((-1, 1))
            for i in range(rng.randint(8, 13)):
                put(img, fx + int(lean * i * 0.5), h - 3 - i, BUSH_TONES[1] if i % 3 else BUSH_TONES[0])
        if name == "bush_c":
            for _ in range(9):
                bx, by = rng.randint(10, w - 11), rng.randint(h // 3, h - 8)
                if img.getpixel((bx, by))[3]:
                    put(img, bx, by, (226, 72, 82))
                    put(img, bx + 1, by, (150, 40, 60))
        img.save("assets/sprites/%s.png" % name)


def make_forest_edge():
    """forest_edge.png: 120 x 228 thicket for the left edge of the hub (flip it
    for the right edge). Solid at the map edge, dithered into transparency toward
    the playable area, with a ragged bush hem along the bottom."""
    w, h = 120, 228
    rng = random.Random(9)
    img = Image.new("RGBA", (w, h), (10, 32, 30, 255))
    dark = palette(0.1, TRUNK_TONES, LEAF_TONES)
    bright = palette(0.04, HUB_TRUNK_TONES, HUB_LEAF_TONES)
    for x, top, tw, pal, seed in ((14, 8, 22, dark, 301), (46, 20, 18, dark, 307), (72, 14, 20, bright, 311), (96, 30, 14, bright, 313)):
        tree(img, x, h - 2, top, tw, pal, seed, 26, 20, 4)
    for _ in range(70):  # leaf mass, brighter toward the playable side
        x, y = rng.randint(0, 104), rng.randint(10, h - 14)
        tones = HUB_LEAF_TONES if x > 54 and rng.random() < 0.55 else LEAF_TONES
        foliage(img, x, y, rng.randint(9, 16), rng.randint(8, 14), tones, rng.randint(0, 999))
    reach = lambda y: 74 + 10 * math.sin(y * 0.09) + 6 * math.sin(y * 0.31 + 1)
    for y in range(h):  # dithered inner edge
        for x in range(w):
            t = (x - reach(y)) / 40.0
            if t > 0 and (t >= 1 or 1 - t <= (BAYER[y % 4][x % 4] + 0.5) / 16):
                img.putpixel((x, y), (0, 0, 0, 0))
    for _ in range(36):  # bush hem
        foliage(img, rng.randint(0, 72), h - rng.randint(5, 20), rng.randint(8, 14), rng.randint(7, 12), BUSH_TONES, rng.randint(0, 999))
    for _ in range(22):  # hanging vines
        vx = rng.randint(3, 104)
        for y in range(rng.randint(30, 110)):
            put(img, vx, y, (24, 84, 62))
            if y % 5 == 2:
                put(img, vx + 1, y, (96, 170, 100))
    img.save("assets/sprites/forest_edge.png")


if __name__ == "__main__":
    make_tileset()
    make_far()
    make_trees_far()
    make_trees_mid()
    make_bushes()
    make_near()
    make_fog()
    make_rays()
    make_leaf()
    make_splash()
    make_teleporter()
    make_profile_statue()
    make_hub_trees()
    make_hub_bushes()
    make_forest_edge()
    print("environment art generated")
