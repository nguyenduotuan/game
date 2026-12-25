"""Generates the combat effect sprites: claw slash, hit spark and X eyes.

Run from the project root:  python3 assets/placeholder/generate_combat.py
Requires Pillow (development-time only). Original work, released under CC0.
  assets/sprites/claw_slash.png   4 frames of 32 x 24, facing right
  assets/sprites/hit_spark.png    4 frames of 16 x 16, centred
  assets/sprites/x_eyes.png       one 5 x 5 "dead" eye mark
Keep frame counts in sync with scripts/combat/combat_fx.gd.
"""
import math

from PIL import Image

WHITE = (250, 252, 246, 255)
CREAM = (255, 240, 190, 255)
GOLD = (255, 206, 96, 255)
ORANGE = (244, 140, 70, 255)
DARK = (28, 22, 28, 255)


def new(w, h):
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


def put(img, x, y, color):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), color)


def claw_slash():
    """Three parallel claw marks sweeping down in an arc, growing then fading."""
    sheet = new(4 * 32, 24)
    for f in range(4):
        cell = new(32, 24)
        reach = (0.35, 0.75, 1.0, 1.0)[f]       # how far along the arc the stroke has drawn
        tail_cut = (0.0, 0.0, 0.25, 0.55)[f]     # the start of the stroke fades away
        for claw, (off_x, off_y) in enumerate(((0, 0), (3, 3), (6, 6))):
            for step in range(40):
                t = step / 39
                if t > reach or t < tail_cut:
                    continue
                ang = math.radians(-70 + 140 * t)
                x = 8 + off_x + 15 * math.sin(ang + 0.2) + 6 * t
                y = 11 + off_y * 0.8 - 12 * math.cos(ang) * 0.9 + 14 * t * 0.5
                color = WHITE if t > reach - 0.35 else CREAM if t > reach - 0.6 else GOLD
                put(cell, int(x), int(y), color)
                if f < 3 and t > reach - 0.3:
                    put(cell, int(x), int(y) + 1, color)
        sheet.paste(cell, (f * 32, 0))
    sheet.save("assets/sprites/claw_slash.png")


def hit_spark():
    sheet = new(4 * 16, 16)
    for f in range(4):
        cell = new(16, 16)
        size = (2, 5, 6, 7)[f]
        for k in range(8):
            ang = math.pi * k / 4 + (0.0 if f % 2 else math.pi / 8)
            length = size if k % 2 == 0 else size * 0.55
            for r in range(1, int(length) + 1):
                put(cell, round(8 + math.cos(ang) * r), round(8 + math.sin(ang) * r),
                    WHITE if r <= 2 and f < 3 else CREAM if f < 3 else GOLD)
        if f < 2:
            for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1)):
                put(cell, 7 + dx, 7 + dy, WHITE)
        sheet.paste(cell, (f * 16, 0))
    sheet.save("assets/sprites/hit_spark.png")


def x_eyes():
    img = new(5, 5)
    for i in range(5):
        put(img, i, i, DARK)
        put(img, 4 - i, i, DARK)
    img.save("assets/sprites/x_eyes.png")


if __name__ == "__main__":
    claw_slash()
    hit_spark()
    x_eyes()
    print("combat sprites generated")
