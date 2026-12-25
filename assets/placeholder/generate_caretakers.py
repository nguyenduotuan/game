"""Generates the hub caretakers Pipi and Popo (assets/sprites/caretakers.png) and their
effects (assets/sprites/caretaker_fx.png).

Run from the project root:  python3 assets/placeholder/generate_caretakers.py
Requires Pillow (development-time only). Original work, released under CC0.

caretakers.png: CELL_W x CELL_H cells, COLUMNS faces per row. Rows: Pipi, Pipi breathing,
Popo, Popo breathing. Both stand front-on with their feet on the last row but one.
Pipi's right hand ends at x = HAND_X_PIPI and Popo's left hand at HAND_X_POPO, so the
sprites hold hands when placed PAIR_SPACING px apart. Keep COLUMNS in sync with
Caretaker.Face (scripts/hub/caretaker.gd).
caretaker_fx.png: 8 x 8 cells - heart, fart puff.
"""
import math

from PIL import Image

CELL_W, CELL_H = 32, 44
COLUMNS = ["front", "blink", "left", "right", "happy", "partner"]
HAND_Y = 33
HAND_X_PIPI, HAND_X_POPO = 28, 4
PAIR_SPACING = HAND_X_PIPI - HAND_X_POPO

OUTLINE = (40, 24, 28, 255)
SKIN = [(196, 128, 98), (236, 176, 138), (250, 206, 170)]  # shade, base, light
SKIN_POPO = [(186, 122, 86), (226, 168, 122), (242, 196, 152)]
CLOTH = [(30, 27, 34), (48, 43, 54), (70, 64, 78)]
HAIR_PIPI = [(92, 46, 30), (128, 70, 40), (164, 98, 56), (206, 140, 84)]
HAIR_POPO = [(14, 12, 18), (28, 26, 34), (48, 46, 60), (78, 76, 96)]
EYE = (44, 28, 30)
LIP = (196, 92, 96)
BLUSH = (240, 140, 140)
SILVER = (214, 220, 230)
GLASSES = (150, 120, 120)
STRING = (190, 184, 176)
SOLE = (226, 220, 210)
SHOE = (58, 52, 60)


def put(img, x, y, c):
    x, y = int(round(x)), int(round(y))
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), c if len(c) == 4 else (*c, 255))


def ellipse(img, cx, cy, rx, ry, pal):
    """Filled ellipse shaded from the top-left light to the lower-right shade."""
    for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
        for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
            dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
            if dx * dx + dy * dy <= 1.0:
                put(img, x, y, _shade(pal, dx, dy))


def _shade(pal, dx, dy):
    if dx > 0.55 or dy > 0.7:
        return pal[0]
    if dx < -0.35 and dy < 0.1:
        return pal[2]
    return pal[1]


def capsule(img, a, b, r, pal):
    for y in range(int(min(a[1], b[1]) - r) - 1, int(max(a[1], b[1]) + r) + 2):
        for x in range(int(min(a[0], b[0]) - r) - 1, int(max(a[0], b[0]) + r) + 2):
            px, py = x + 0.5, y + 0.5
            dx, dy = b[0] - a[0], b[1] - a[1]
            l2 = dx * dx + dy * dy or 1.0
            t = max(0.0, min(1.0, ((px - a[0]) * dx + (py - a[1]) * dy) / l2))
            cx, cy = a[0] + dx * t, a[1] + dy * t
            d = math.hypot(px - cx, py - cy)
            if d <= r:
                side = (px - cx) * (-dy) + (py - cy) * dx
                put(img, x, y, pal[0] if side > r * 0.35 * math.sqrt(l2) else pal[1])


def trapezoid(img, y0, y1, top, bottom, pal):
    """Rows y0..y1 whose (left, right) span runs from `top` to `bottom`."""
    for y in range(y0, y1 + 1):
        t = 0 if y1 == y0 else (y - y0) / (y1 - y0)
        left = round(top[0] + (bottom[0] - top[0]) * t)
        right = round(top[1] + (bottom[1] - top[1]) * t)
        for x in range(left, right + 1):
            if x >= right - 1:
                c = pal[0]
            elif x <= left and y < y0 + 3:
                c = pal[2]
            else:
                c = pal[1]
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


def legs(img, y0, left, right, flare):
    """Baggy black sweatpants with a drawstring, and sneakers."""
    mid = (left + right) / 2
    trapezoid(img, y0, 39, (left, right), (left - flare, right + flare), CLOTH)
    for y in range(y0 + 4, 40):
        put(img, mid, y, CLOTH[0])  # gap between the legs
    for y in range(37, 40):
        put(img, left - flare + 1, y, CLOTH[0])  # cuff folds
        put(img, mid + 2, y, CLOTH[0])
    put(img, mid - 1, y0 + 1, STRING)
    put(img, mid - 1, y0 + 2, STRING)
    put(img, mid + 1, y0 + 1, STRING)
    put(img, mid + 1, y0 + 2, STRING)
    put(img, mid + 1, y0 + 3, STRING)
    for x0 in (left - flare, mid + 1):
        w = int(mid - left + flare)
        for x in range(int(x0), int(x0) + w):
            put(img, x, 40, SHOE)
            put(img, x, 41, SHOE if x > x0 else (90, 84, 92))
            put(img, x, 42, SOLE)


def hand(img, x, y, pal):
    ellipse(img, x, y, 1.8, 1.8, pal)


def eyes(img, kind, xs, y, d, shine=True):
    for x in xs:
        x += d
        if kind == "blink":
            put(img, x, y + 1, EYE)
            put(img, x + 1, y + 1, EYE)
        elif kind == "happy":
            put(img, x - 1, y + 1, EYE)
            put(img, x, y, EYE)
            put(img, x + 1, y + 1, EYE)
        else:
            put(img, x, y, EYE)
            put(img, x, y + 1, EYE)
            if shine:
                put(img, x + 1, y, (250, 246, 240))
                put(img, x + 1, y + 1, EYE)


def face_state(column, partner_dir):
    d = {"left": -1, "right": 1, "partner": partner_dir}.get(column, 0)
    eye = {"blink": "blink", "happy": "happy"}.get(column, "open")
    smile = column in ("happy", "partner")
    blush = column in ("happy", "partner")
    return d, eye, smile, blush


def mouth(img, x, y, smile):
    if smile:
        put(img, x - 1, y - 1, EYE)
        put(img, x, y, LIP)
        put(img, x + 1, y, LIP)
        put(img, x + 2, y - 1, EYE)
    else:
        put(img, x, y, LIP)
        put(img, x + 1, y, LIP)


# ------------------------------------------------------------------ Pipi

def wavy_hair(img, cx, top, bottom, half, b, back):
    """Long wavy hair: the back mass behind the body or the front locks over it."""
    for y in range(top, bottom + 1):
        t = (y - top) / (bottom - top)
        wave = math.sin(y * 0.9) * 1.1
        w = half + 2.2 * min(t * 3, 1.0) - 1.4 * max(t - 0.75, 0) * 4
        for x in range(int(cx - w + wave) - 1, int(cx + w + wave) + 2):
            fx = x + 0.5 - cx - wave
            if abs(fx) > w:
                continue
            if back and y > bottom - 3 and int(x * 7.3) % 3 == 0:
                continue  # uneven strand tips
            if not back and abs(fx) < w - 2.6:
                continue  # front locks only frame the face and fall over the shoulders
            stripe = math.sin(x * 1.7 + y * 0.6 + (2 if fx > 0 else 0))
            if fx > w - 1.5 or y > bottom - 2:
                c = HAIR_PIPI[0]
            elif stripe > 0.65:
                c = HAIR_PIPI[3] if fx < 0 else HAIR_PIPI[2]
            elif stripe < -0.55:
                c = HAIR_PIPI[1] if fx < 0 else HAIR_PIPI[0]
            else:
                c = HAIR_PIPI[2] if fx < -1 else HAIR_PIPI[1]
            put(img, x, y + b, c)


def pipi(column, b):
    img = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    d, eye, smile, blush = face_state(column, 1)
    cx = 16
    wavy_hair(img, cx, 9, 31, 6.5, b, True)
    capsule(img, (11, 23 + b), (12, 29), 1.4, SKIN)  # left arm, hand behind her back
    legs(img, 30, 12, 20, 1)
    trapezoid(img, 28, 29, (13, 19), (12, 20), SKIN)  # midriff
    put(img, 16, 29, SKIN[0])
    trapezoid(img, 21 + b, 27, (11, 21), (12, 20), CLOTH)  # crop tee
    trapezoid(img, 21 + b, 24 + b, (9, 11), (9, 11), CLOTH)
    trapezoid(img, 21 + b, 24 + b, (21, 23), (21, 23), CLOTH)
    capsule(img, (22.5, 25 + b), (HAND_X_PIPI - 1, HAND_Y - 1), 1.3, SKIN)
    hand(img, HAND_X_PIPI, HAND_Y, SKIN)
    trapezoid(img, 19 + b, 21 + b, (15, 17), (15, 17), SKIN)
    put(img, 16, 23 + b, SILVER)  # necklace pendant
    put(img, 15, 22 + b, (150, 150, 160))
    put(img, 17, 22 + b, (150, 150, 160))
    ellipse(img, cx + 0.5, 15.5 + b, 4.6, 5.0, SKIN)
    # glasses and eyes
    ey = 15 + b
    # thin wire glasses: rim above and beside each eye, a bridge and a glint
    for gx in (13 + d, 17 + d):
        for x in range(gx, gx + 3):
            put(img, x, ey - 1, GLASSES)
        put(img, gx - 1 if gx < 16 else gx + 3, ey, GLASSES)
        put(img, gx - 1 if gx < 16 else gx + 3, ey + 1, GLASSES)
    put(img, 16 + d, ey, GLASSES)
    eyes(img, eye, (14, 18), ey, d, False)
    if eye == "open":
        put(img, 13 + d, ey + 1, (236, 228, 236))
    if blush:
        put(img, 13 + d, ey + 3, BLUSH)
        put(img, 19 + d, ey + 3, BLUSH)
    mouth(img, 15 + d, 19 + b, smile)
    wavy_hair(img, cx, 9, 29, 6.5, b, False)
    # crown and curtain bangs parted to one side
    for y in range(8, 13):
        for x in range(10, 23):
            dx = (x + 0.5 - 16.5) / 6.2
            dy = (y + 0.5 - 13) / 5
            if dx * dx + dy * dy > 1:
                continue
            part = 16 + d
            if y >= 11 and abs(x - part) <= (y - 10):
                continue
            c = HAIR_PIPI[3] if (x + y) % 5 == 0 and x < part else HAIR_PIPI[2 if x < part else 1]
            put(img, x, y + b, c)
    for x, y in ((11, 13), (21, 13), (11, 14), (21, 14)):
        put(img, x, y + b, HAIR_PIPI[1])
    outline(img)
    return img


# ------------------------------------------------------------------ Popo

def popo(column, b):
    img = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    d, eye, smile, blush = face_state(column, -1)
    cx = 16
    capsule(img, (22.5, 23 + b), (22, 30), 1.6, SKIN_POPO)  # right hand in his pocket
    legs(img, 29, 11, 21, 1)
    put(img, 21, 31, CLOTH[0])  # pocket
    put(img, 21, 32, CLOTH[0])
    trapezoid(img, 18 + b, 28, (9, 22), (10, 21), CLOTH)  # tee
    trapezoid(img, 19 + b, 23 + b, (7, 9), (6, 9), CLOTH)
    trapezoid(img, 19 + b, 23 + b, (22, 24), (22, 25), CLOTH)
    for x in range(14, 19):
        put(img, x, 18 + b, CLOTH[2])  # crew neck
    capsule(img, (7.5, 24 + b), (HAND_X_POPO + 1, HAND_Y - 1), 1.5, SKIN_POPO)
    capsule(img, (24, 24 + b), (24, 27 + b), 1.4, SKIN_POPO)
    hand(img, HAND_X_POPO, HAND_Y, SKIN_POPO)
    trapezoid(img, 15 + b, 17 + b, (14, 17), (14, 17), SKIN_POPO)
    # ears, the one he turns towards is hidden
    if d >= 0:
        put(img, 10, 12 + b, SKIN_POPO[1])
        put(img, 10, 13 + b, SKIN_POPO[0])
    if d <= 0:
        put(img, 22, 12 + b, SKIN_POPO[1])
        put(img, 22, 13 + b, SKIN_POPO[0])
        put(img, 22, 14 + b, SILVER)  # earring
    ellipse(img, cx + 0.5, 11.5 + b, 5.6, 5.6, SKIN_POPO)
    ey = 11 + b
    for x in (13, 18):
        put(img, x + d, ey - 1, HAIR_POPO[1])  # brows
        put(img, x + d + 1, ey - 1, HAIR_POPO[1])
    eyes(img, eye, (13, 18), ey, d)
    put(img, 16 + d, ey + 2, SKIN_POPO[0])  # nose
    if blush:
        put(img, 12 + d, ey + 3, BLUSH)
        put(img, 20 + d, ey + 3, BLUSH)
    mouth(img, 15 + d, 15 + b, smile)
    # messy hair: a full cap with spiky tufts and a ragged fringe
    for y in range(2, 11):
        for x in range(9, 24):
            dx = (x + 0.5 - 16.5) / 7.0
            dy = (y + 0.5 - 9) / 6.5
            if dx * dx + dy * dy > 1:
                continue
            if y >= 8 and (x + d * 2 + y) % 3 != 0 and 11 <= x <= 21:
                continue  # ragged fringe over the forehead
            shine = (x - 12) * 0.6 + (y - 5)
            c = HAIR_POPO[3] if abs(shine) < 0.6 and y < 7 else HAIR_POPO[2] if x < 15 and y < 6 else HAIR_POPO[1]
            if x > 20:
                c = HAIR_POPO[0]
            put(img, x, y + b, c)
    for x, y in ((11, 2), (14, 1), (17, 1), (20, 2), (22, 4), (9, 5)):
        put(img, x, y + b, HAIR_POPO[1])
    for x in (10, 22):
        put(img, x, 10 + b, HAIR_POPO[1])  # sideburns
        put(img, x, 11 + b, HAIR_POPO[0])
    outline(img)
    return img


# ------------------------------------------------------------------ effects

def fx():
    img = Image.new("RGBA", (16, 8), (0, 0, 0, 0))
    heart = ["0110110", "1221111", "1211111", "1111111", "0111110", "0011100", "0001000"]
    for y, row in enumerate(heart):
        for x, ch in enumerate(row):
            if ch != "0":
                put(img, x, y, (255, 170, 180) if ch == "2" else (226, 44, 70))
    puff = ["0011100", "0122210", "1221221", "1222221", "0122210", "0011100"]
    for y, row in enumerate(puff):
        for x, ch in enumerate(row):
            if ch != "0":
                put(img, 8 + x, y + 1, (180, 196, 96) if ch == "2" else (132, 150, 64))
    return img


def main():
    sheet = Image.new("RGBA", (CELL_W * len(COLUMNS), CELL_H * 4), (0, 0, 0, 0))
    for row, (draw, b) in enumerate([(pipi, 0), (pipi, 1), (popo, 0), (popo, 1)]):
        for col, name in enumerate(COLUMNS):
            sheet.paste(draw(name, b), (col * CELL_W, row * CELL_H))
    sheet.save("assets/sprites/caretakers.png")
    fx().save("assets/sprites/caretaker_fx.png")


if __name__ == "__main__":
    main()
