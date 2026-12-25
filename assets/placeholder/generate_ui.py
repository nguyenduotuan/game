"""Generates the HUD icons (assets/ui/icon_heart.png, icon_fish.png, icon_star.png).

Run from the project root:  python3 assets/placeholder/generate_ui.py
Requires Pillow (development-time only). Original work, released under CC0.
"""
from PIL import Image, ImageDraw

OUTLINE = (14, 22, 24, 255)


def outline(img):
    src = img.copy()
    big = Image.new("RGBA", (img.width + 2, img.height + 2), (0, 0, 0, 0))
    big.paste(img, (1, 1))
    src = big.copy()
    for y in range(big.height):
        for x in range(big.width):
            if src.getpixel((x, y))[3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < big.width and 0 <= ny < big.height and src.getpixel((nx, ny))[3]:
                    big.putpixel((x, y), OUTLINE)
                    break
    return big


def heart():
    img = Image.new("RGBA", (11, 10), (0, 0, 0, 0))
    mask = Image.new("L", img.size, 0)
    d = ImageDraw.Draw(mask)
    d.ellipse((0, 0, 5, 5), fill=255)
    d.ellipse((5, 0, 10, 5), fill=255)
    d.polygon([(0, 4), (10, 4), (5, 9)], fill=255)
    fill = Image.new("RGBA", img.size, (222, 72, 86, 255))
    img.paste(fill, mask=mask)
    for x, y in ((2, 1), (3, 1), (1, 2)):
        img.putpixel((x, y), (255, 168, 168, 255))
    for x, y in ((7, 5), (6, 6), (5, 7)):
        img.putpixel((x, y), (170, 44, 66, 255))
    return outline(img)


def fish():
    img = Image.new("RGBA", (13, 8), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse((0, 1, 9, 6), fill=(132, 196, 220, 255))
    d.polygon([(9, 3), (12, 0), (12, 7), (9, 4)], fill=(86, 150, 186, 255))
    for x in range(2, 8):
        img.putpixel((x, 5), (214, 238, 240, 255))
    img.putpixel((2, 3), OUTLINE)
    for x, y in ((5, 2), (5, 3), (6, 4)):
        img.putpixel((x, y), (86, 150, 186, 255))
    return outline(img)


def star():
    img = Image.new("RGBA", (11, 11), (0, 0, 0, 0))
    ImageDraw.Draw(img).polygon([(5, 0), (6, 4), (10, 4), (7, 6), (8, 10), (5, 8), (2, 10), (3, 6), (0, 4), (4, 4)],
                                fill=(246, 204, 84, 255))
    for x, y in ((5, 2), (4, 4)):
        img.putpixel((x, y), (255, 240, 170, 255))
    return outline(img)


def fish_body(palette):
    body, belly, fin, scale, eye = palette
    img = Image.new("RGBA", (8, 4), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse((0, 0, 5, 3), fill=body)
    d.polygon([(5, 1), (7, 0), (7, 3)], fill=fin)
    for x in range(1, 5):
        img.putpixel((x, 3), belly)
    img.putpixel((3, 1), scale)
    img.putpixel((1, 1), eye)
    return outline(img)


FULL = ((92, 170, 214, 255), (206, 236, 240, 255), (58, 118, 176, 255), (130, 196, 230, 255), (14, 22, 24, 255))
EMPTY = ((44, 62, 70, 200), (58, 78, 86, 200), (36, 50, 58, 200), (52, 72, 80, 200), (30, 42, 48, 200))


def fish_state(kind):
    full, empty = fish_body(FULL), fish_body(EMPTY)
    if kind == "full":
        return full
    if kind == "empty":
        return empty
    half = empty.copy()
    half.paste(full.crop((0, 0, 5, full.height)), (0, 0))
    return half


if __name__ == "__main__":
    for name, make in (("heart", heart), ("fish", fish), ("star", star)):
        make().save(f"assets/ui/icon_{name}.png")
    for kind in ("full", "half", "empty"):
        fish_state(kind).save(f"assets/ui/fish_{kind}.png")
    print("hud icons generated")
