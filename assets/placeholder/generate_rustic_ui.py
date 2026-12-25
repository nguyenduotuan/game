"""Generates the rustic wooden UI kit used by the global theme and the party/lobby screens.

Outputs:
  assets/backgrounds/bg_tavern.png      480x270 wooden tavern wall lit by a warm lantern glow
  assets/ui/rustic/panel.png            32x32 nine-patch (margin 8): dark wood board with iron-nail corners
  assets/ui/rustic/button_*.png         24x20 nine-patch (margin 5): wooden plank (normal/hover/pressed)
  assets/ui/rustic/focus.png            24x20 nine-patch (margin 5): ember outline, transparent centre
  assets/ui/rustic/input.png            16x16 nine-patch (margin 3): dark carved text field

Run from the project root:  python3 assets/placeholder/generate_rustic_ui.py
Requires Pillow (development-time only). Original work, released under CC0.
"""
import math
import os
import random
from PIL import Image

BAYER = ((0, 8, 2, 10), (12, 4, 14, 6), (3, 11, 1, 9), (15, 7, 13, 5))
OUTLINE = (20, 12, 8, 255)


def mul(color, factor):
    return tuple(max(0, min(255, round(c * factor))) for c in color[:3]) + (255,)


def border(img, outline, light, dark, fill, rng, grain=0.06):
    """Fills the image with grained wood and a bevelled outline."""
    w, h = img.size
    px = img.load()
    for y in range(h):
        row_shift = 1.0 + (rng.random() - 0.5) * grain * 2 if y % 3 == 0 else 1.0
        for x in range(w):
            px[x, y] = mul(fill, row_shift * (1.0 + (rng.random() - 0.5) * grain))
    for x in range(w):
        px[x, 0] = px[x, h - 1] = outline
        px[x, 1] = light
        px[x, h - 2] = dark
    for y in range(h):
        px[0, y] = px[w - 1, y] = outline
        px[1, y] = light
        px[w - 2, y] = dark
    for x, y in ((0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)):
        px[x, y] = (0, 0, 0, 0)


def make_panel():
    rng = random.Random(3)
    img = Image.new("RGBA", (32, 32))
    border(img, OUTLINE, (122, 74, 38, 255), (30, 18, 11, 255), (64, 40, 24, 255), rng)
    px = img.load()
    for x, y in ((4, 4), (27, 4), (4, 27), (27, 27)):
        px[x, y] = (200, 155, 90, 255)
        px[x + 1, y + 1] = (30, 18, 11, 255)
    return img


def make_button(fill, light, dark, seed):
    img = Image.new("RGBA", (24, 20))
    rng = random.Random(seed)
    border(img, OUTLINE, light, dark, fill, rng, grain=0.1)
    px = img.load()
    for _ in range(5):
        y = rng.randrange(4, 16)
        x0 = rng.randrange(4, 12)
        for x in range(x0, x0 + rng.randrange(4, 9)):
            px[x, y] = mul(fill, 0.8)
    return img


def make_focus():
    img = Image.new("RGBA", (24, 20), (0, 0, 0, 0))
    px = img.load()
    ember = (232, 140, 70, 255)
    for x in range(24):
        for y in (0, 1, 18, 19):
            px[x, y] = ember if y in (0, 19) else (150, 80, 36, 255)
    for y in range(20):
        for x in (0, 1, 22, 23):
            px[x, y] = ember if x in (0, 23) else (150, 80, 36, 255)
    return img


def make_input():
    rng = random.Random(11)
    img = Image.new("RGBA", (16, 16))
    border(img, OUTLINE, (52, 32, 19, 255), (12, 7, 5, 255), (30, 18, 11, 255), rng, grain=0.05)
    return img


def make_tavern():
    w, h = 480, 270
    rng = random.Random(21)
    plank_w = 40
    tones = [rng.uniform(0.82, 1.1) for _ in range(w // plank_w + 1)]
    base = (74, 46, 27)
    img = Image.new("RGBA", (w, h))
    px = img.load()
    grain = {}
    for y in range(h):
        for x in range(w):
            plank = x // plank_w
            local = x % plank_w
            wave = math.sin((y + plank * 37) / 9.0 + math.sin(x * 0.7) * 0.6)
            shade = tones[plank] * (1.0 + 0.07 * wave)
            if local == 0:
                shade *= 0.35
            elif local == 1:
                shade *= 1.15
            if (y + plank * 53) % 90 == 0:
                shade *= 0.6
            dx, dy = (x - 240) / 260.0, (y - 120) / 190.0
            dist = math.sqrt(dx * dx + dy * dy)
            light = max(0.0, 1.0 - dist) ** 1.5
            vignette = 0.28 + 0.95 * light
            level = shade * vignette
            level += (BAYER[y % 4][x % 4] - 7.5) / 16.0 * 0.05
            px[x, y] = mul(base, level)
    for plank in range(w // plank_w + 1):
        for y in (14, h - 14):
            x = plank * plank_w + 5
            for ox, oy in ((0, 0), (plank_w - 11, 0)):
                if 0 <= x + ox < w and 0 <= y + oy < h:
                    px[x + ox, y + oy] = (150, 110, 66, 255)
    for _ in range(45):
        x, y = rng.randrange(40, w - 40), rng.randrange(40, h - 20)
        px[x, y] = (232, 150, 70, 255) if rng.random() < 0.6 else (250, 200, 120, 255)
    return img


def main():
    ui_dir = "assets/ui/rustic"
    os.makedirs(ui_dir, exist_ok=True)
    make_tavern().save("assets/backgrounds/bg_tavern.png")
    make_panel().save(f"{ui_dir}/panel.png")
    make_button((112, 70, 40), (162, 108, 62, 255), (58, 34, 20, 255), 5).save(f"{ui_dir}/button_normal.png")
    make_button((140, 88, 48), (196, 140, 80, 255), (74, 44, 24, 255), 6).save(f"{ui_dir}/button_hover.png")
    make_button((78, 48, 28), (110, 70, 40, 255), (40, 24, 14, 255), 7).save(f"{ui_dir}/button_pressed.png")
    make_focus().save(f"{ui_dir}/focus.png")
    make_input().save(f"{ui_dir}/input.png")


if __name__ == "__main__":
    main()
