"""Generates the hub town art: backdrop layers and props.

bg_mountains.png / bg_town.png: 480 x 270 parallax layers (transparent above the art).
cottage_a/b.png, fence.png, lamp_post.png, well.png, signpost.png, barrel.png: props,
bottom edge = ground. Run from the project root: python3 assets/placeholder/generate_town.py
"""
import math
from PIL import Image

OUT = (24, 16, 12)
WOOD = [(70, 42, 24), (94, 58, 32), (122, 78, 42), (150, 100, 56)]
STONE = [(60, 70, 72), (82, 94, 94), (108, 120, 116), (140, 150, 140)]
ROOF = [[(120, 52, 40), (150, 70, 50), (176, 92, 62)], [(52, 70, 98), (70, 92, 124), (92, 116, 146)]]
PLASTER = [(196, 178, 146), (222, 206, 170)]
WINDOW = (255, 206, 120)


def h01(x, y, s=0):
    n = (x * 73856093 ^ y * 19349663 ^ s * 83492791) & 0xFFFFFFFF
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
                    0 <= x + dx < img.width and 0 <= y + dy < img.height and src.getpixel((x + dx, y + dy))[3] > 200
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                put(img, x, y, OUT)


def mountains():
    img = Image.new("RGBA", (480, 270), (0, 0, 0, 0))
    for layer, (base, col, snow, seed) in enumerate([(120, (92, 118, 132), (220, 232, 236), 1), (150, (70, 96, 106), (196, 214, 218), 2)]):
        for x in range(480):
            # Wrapping ridge so the layer tiles every 480 px.
            t = x / 480 * 2 * math.pi
            top = base - 40 * abs(math.sin(t * (2 + layer))) - 14 * math.sin(t * 7 + seed) - 6 * h01(x // 3, 0, seed)
            for y in range(int(top), 270):
                c = col
                if y < top + 10 and (base - top) > 30:
                    c = snow
                elif h01(x, y, seed) > 0.93:
                    c = tuple(v - 10 for v in col)
                put(img, x, y, c)
    return img


def town():
    img = Image.new("RGBA", (480, 270), (0, 0, 0, 0))
    sil = [(44, 58, 56), (52, 66, 62)]
    x = 0
    i = 0
    while x < 480:
        w = 26 + int(h01(i, 1) * 24)
        h = 30 + int(h01(i, 2) * 30)
        base = 200
        c = sil[i % 2]
        rect(img, x, base - h, x + w, 270, c)
        # Peaked roof.
        for k in range(w // 2 + 2):
            rect(img, x + k - 1, base - h - k // 1 + 0, x + w - k + 1, base - h - k, c) if k < w // 2 else None
        peak = base - h - w // 2
        if h01(i, 3) > 0.5:  # chimney with smoke
            cx = x + w // 4
            rect(img, cx, peak + w // 4 - 8, cx + 3, peak + w // 4, c)
        if i % 5 == 2:  # bell tower
            rect(img, x + w // 2 - 4, peak - 26, x + w // 2 + 4, peak, c)
            for k in range(8):
                rect(img, x + w // 2 - 4 + k // 2, peak - 26 - k, x + w // 2 + 4 - k // 2, peak - 26 - k, c)
        # Lit windows.
        for wy in range(base - h + 6, 196, 10):
            for wx in range(x + 4, x + w - 4, 8):
                if h01(wx, wy, i) > 0.45:
                    rect(img, wx, wy, wx + 2, wy + 3, (*WINDOW, 220))
        x += w + 2 + int(h01(i, 4) * 10)
        i += 1
    return img


def cottage(roof, seed):
    w, h = 72, 64
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    # Timber-framed walls.
    rect(img, 8, 30, 63, 63, PLASTER[0])
    rect(img, 9, 31, 62, 62, PLASTER[1])
    for bx in (8, 22, 49, 63):
        rect(img, bx, 30, bx + 1, 63, WOOD[1])
    rect(img, 8, 30, 63, 31, WOOD[1]); rect(img, 8, 46, 63, 47, WOOD[1])
    # Door and windows.
    rect(img, 31, 44, 40, 63, WOOD[0]); rect(img, 32, 45, 39, 63, WOOD[2]); put(img, 38, 54, (230, 200, 120))
    for wx in (12, 52):
        rect(img, wx, 35, wx + 7, 42, WOOD[0]); rect(img, wx + 1, 36, wx + 6, 41, WINDOW)
        put(img, wx + 3, 36, WOOD[0]); rect(img, wx + 1, 38, wx + 6, 38, WOOD[0])
        rect(img, wx - 1, 43, wx + 8, 44, WOOD[2])
        for fx in range(wx, wx + 8, 2):  # flower box
            put(img, fx, 42, [(220, 90, 110), (240, 200, 90), (150, 110, 220)][(fx + seed) % 3])
    # Roof with overhang and shingles.
    for k in range(26):
        y = 30 - k
        x0, x1 = 2 + k, 69 - k
        for x in range(x0, x1 + 1):
            c = roof[1] if (x + (y // 3) * 2) % 6 else roof[0]
            if y % 3 == 0:
                c = roof[0]
            if x <= x0 + 1:
                c = roof[2]
            put(img, x, y, c)
    # Chimney.
    rect(img, 50, 4, 56, 16, STONE[1]); rect(img, 49, 3, 57, 4, STONE[2])
    # Moss on the roof edge.
    for x in range(2, 70):
        if h01(x, seed) > 0.6:
            put(img, x, 30, (60, 130, 80))
    outline(img)
    return img


def fence():
    img = Image.new("RGBA", (32, 18), (0, 0, 0, 0))
    for px in (2, 17):
        rect(img, px, 2, px + 3, 17, WOOD[2]); rect(img, px, 2, px, 17, WOOD[3])
        put(img, px + 1, 1, WOOD[2]); put(img, px + 2, 1, WOOD[2])
    for ry in (5, 11):
        rect(img, 0, ry, 31, ry + 2, WOOD[1]); rect(img, 0, ry, 31, ry, WOOD[2])
    outline(img)
    return img


def lamp():
    img = Image.new("RGBA", (14, 44), (0, 0, 0, 0))
    rect(img, 6, 12, 7, 41, (40, 40, 46)); rect(img, 4, 41, 9, 43, (40, 40, 46))
    rect(img, 3, 3, 10, 11, (40, 40, 46)); rect(img, 4, 4, 9, 10, WINDOW)
    rect(img, 2, 2, 11, 2, (40, 40, 46)); rect(img, 5, 0, 8, 1, (40, 40, 46))
    outline(img)
    return img


def well():
    img = Image.new("RGBA", (36, 40), (0, 0, 0, 0))
    for y in range(26, 40):
        for x in range(4, 32):
            c = STONE[1 + ((x // 4 + y // 3) % 2)]
            if y % 3 == 0 or (x + (y // 3) * 2) % 4 == 0:
                c = STONE[0]
            put(img, x, y, c)
    rect(img, 6, 8, 7, 26, WOOD[1]); rect(img, 28, 8, 29, 26, WOOD[1])
    for k in range(8):
        rect(img, 2 + k, 8 - k, 33 - k, 8 - k, ROOF[0][1 + (k % 2)])
    rect(img, 8, 14, 27, 14, WOOD[0]); rect(img, 17, 15, 18, 20, (110, 90, 70)); rect(img, 15, 20, 20, 24, WOOD[2])
    outline(img)
    return img


def signpost():
    img = Image.new("RGBA", (28, 30), (0, 0, 0, 0))
    rect(img, 13, 4, 14, 29, WOOD[1])
    rect(img, 2, 5, 22, 10, WOOD[2]); put(img, 23, 7, WOOD[2]); put(img, 23, 8, WOOD[2]); put(img, 24, 7, WOOD[2])
    rect(img, 6, 13, 25, 18, WOOD[2]); put(img, 5, 15, WOOD[2]); put(img, 5, 16, WOOD[2]); put(img, 4, 15, WOOD[2])
    for x in range(4, 21, 3):
        put(img, x, 7, WOOD[0]); put(img, x + 4, 15, WOOD[0])
    outline(img)
    return img


def barrel():
    img = Image.new("RGBA", (14, 16), (0, 0, 0, 0))
    for y in range(1, 16):
        bulge = 1 if 4 <= y <= 11 else 0
        rect(img, 2 - bulge, y, 11 + bulge, y, WOOD[2] if (y % 5) else (60, 60, 66))
        put(img, 4, y, WOOD[1]); put(img, 8, y, WOOD[1])
    rect(img, 2, 0, 11, 1, WOOD[3])
    outline(img)
    return img


if __name__ == "__main__":
    mountains().save("assets/backgrounds/bg_mountains.png")
    town().save("assets/backgrounds/bg_town.png")
    for name, img in [("cottage_a", cottage(ROOF[0], 1)), ("cottage_b", cottage(ROOF[1], 2)), ("fence", fence()),
                      ("lamp_post", lamp()), ("well", well()), ("signpost", signpost()), ("barrel", barrel())]:
        img.save(f"assets/sprites/{name}.png")
