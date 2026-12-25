"""Generates the card game art: rustic playing cards, the dealer cat and the old wooden table.

Outputs:
  assets/cardgames/cards.png              13 x 5 grid of 32x44 cells: rows are spades, hearts, diamonds, clubs
                                          (columns Ace, 2 ... 10, Jack, Queen, King); row 4 column 0 is the card back
  assets/cardgames/uno_cards.png          13 x 5 grid of 32x44 cells: rows red, yellow, green, blue; columns 0-9 digits,
                                          10 Skip, 11 Reverse, 12 Draw Two; row 4: Wild, Wild Draw Four, card back
  assets/cardgames/dealer_cat.png         4 frames of 56x64: idle, blink, smug, shocked (the dealer cat seen from the front)
  assets/cardgames/table_blackjack.png    480x170 worn plank table with carved arcs, drawn from y = 100 on screen
  assets/cardgames/table_round.png        480x170 plank table with a faint round scuffed circle for the draw and discard piles
  assets/cardgames/table_pond.png         480x170 plank table with a small painted pond and carved fish (Go Fish)
  assets/ui/mode_menu/emblem_cards.png    32x32 white emblem of the "Cards" mode
  assets/ui/mode_menu/emblem_spade.png    32x32 white emblem of Blackjack

Keep CARD_SIZE and the layout in sync with scripts/cardgames/card_art.gd and DealerCat.
Run from the project root:  python3 assets/placeholder/generate_cardgames.py
Requires Pillow (development-time only). Original work, released under CC0.
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter

CARD_W, CARD_H = 32, 44
DEALER_W, DEALER_H = 56, 64
TABLE_W, TABLE_H = 480, 170

OUTLINE = (45, 28, 30, 255)
PAPER = (226, 206, 160, 255)
PAPER_DARK = (210, 186, 138, 255)
PAPER_LIGHT = (238, 222, 180, 255)
PAPER_EDGE = (190, 162, 116, 255)
INK_BLACK = (50, 38, 40, 255)
INK_RED = (176, 56, 48, 255)
GOLD = (222, 170, 60, 255)
GOLD_DARK = (160, 108, 40, 255)

# ---------------------------------------------------------------- pixel font and suits

FONT = {
    "A": ("###", "#.#", "###", "#.#", "#.#"),
    "2": ("###", "..#", "###", "#..", "###"),
    "3": ("###", "..#", "###", "..#", "###"),
    "4": ("#.#", "#.#", "###", "..#", "..#"),
    "5": ("###", "#..", "###", "..#", "###"),
    "6": ("###", "#..", "###", "#.#", "###"),
    "7": ("###", "..#", "..#", "..#", "..#"),
    "8": ("###", "#.#", "###", "#.#", "###"),
    "9": ("###", "#.#", "###", "..#", "###"),
    "0": ("###", "#.#", "#.#", "#.#", "###"),
    "1": ("#.", "#.", "#.", "#.", "#."),
    "J": ("..#", "..#", "..#", "#.#", "###"),
    "Q": ("###", "#.#", "#.#", "###", "..#"),
    "K": ("#.#", "#.#", "##.", "#.#", "#.#"),
    "+": ("...", ".#.", "###", ".#.", "..."),
}
RANKS = ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]

SUIT_BITMAPS = {
    "spades": ("..#..", ".###.", "#####", "#####", "..#..", ".###."),
    "hearts": (".#.#.", "#####", "#####", ".###.", "..#..", "....."),
    "diamonds": ("..#..", ".###.", "#####", ".###.", "..#..", "....."),
    "clubs": (".###.", ".###.", "#.#.#", "#####", "..#..", ".###."),
}
SUITS = ["spades", "hearts", "diamonds", "clubs"]


def ink(suit):
    return INK_RED if suit in ("hearts", "diamonds") else INK_BLACK


def put(img, x, y, color):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), color)


def draw_bitmap(img, rows, x0, y0, color, scale=1, flip=False):
    if flip:
        rows = rows[::-1]
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch == "#":
                for dy in range(scale):
                    for dx in range(scale):
                        put(img, x0 + x * scale + dx, y0 + y * scale + dy, color)


def draw_text(img, text, x0, y0, color):
    x = x0
    for ch in text:
        draw_bitmap(img, FONT[ch], x, y0, color)
        x += len(FONT[ch][0]) + 1


# ---------------------------------------------------------------- the cards

def make_paper(rng, heavy_wear):
    img = Image.new("RGBA", (CARD_W, CARD_H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, CARD_W - 1, CARD_H - 1], fill=OUTLINE)
    d.rectangle([1, 1, CARD_W - 2, CARD_H - 2], fill=PAPER)
    for y in range(1, CARD_H - 1):
        for x in range(1, CARD_W - 1):
            roll = rng.random()
            if roll < 0.10:
                img.putpixel((x, y), PAPER_DARK)
            elif roll < 0.15:
                img.putpixel((x, y), PAPER_LIGHT)
    for x in range(1, CARD_W - 1):  # tea-coloured worn rim, with gaps
        for y in (1, CARD_H - 2):
            if rng.random() < 0.7:
                img.putpixel((x, y), PAPER_EDGE)
    for y in range(1, CARD_H - 1):
        for x in (1, CARD_W - 2):
            if rng.random() < 0.7:
                img.putpixel((x, y), PAPER_EDGE)
    for _ in range(2 + (3 if heavy_wear else 0)):  # stains
        cx, cy, r = rng.randrange(5, CARD_W - 5), rng.randrange(8, CARD_H - 8), rng.randrange(2, 4)
        for y in range(cy - r, cy + r + 1):
            for x in range(cx - r, cx + r + 1):
                if (x - cx) ** 2 + (y - cy) ** 2 <= r * r and rng.random() < 0.55:
                    put(img, x, y, PAPER_DARK)
    if heavy_wear:  # a crease
        y = rng.randrange(12, CARD_H - 12)
        for x in range(2, CARD_W - 2):
            if rng.random() < 0.8:
                put(img, x, y + (x // 9) % 2, PAPER_EDGE)
    for x, y in ((0, 0), (CARD_W - 1, 0), (0, CARD_H - 1), (CARD_W - 1, CARD_H - 1)):  # rounded corners
        img.putpixel((x, y), (0, 0, 0, 0))
    for x, y in ((1, 1), (CARD_W - 2, 1), (1, CARD_H - 2), (CARD_W - 2, CARD_H - 2)):
        img.putpixel((x, y), OUTLINE)
    if heavy_wear:  # a chipped corner
        corner = rng.choice([(1, 0), (CARD_W - 2, 0), (1, CARD_H - 1), (CARD_W - 2, CARD_H - 1)])
        img.putpixel(corner, (0, 0, 0, 0))
    return img


PIP_X = {"L": 9, "C": 14, "R": 19}
ROWS3 = (5, 19, 33)
ROWS4 = (5, 15, 24, 33)
PIP_LAYOUTS = {
    2: [("C", 5), ("C", 33)],
    3: [("C", 5), ("C", 19), ("C", 33)],
    4: [("L", 5), ("R", 5), ("L", 33), ("R", 33)],
    5: [("L", 5), ("R", 5), ("C", 19), ("L", 33), ("R", 33)],
    6: [("L", 5), ("R", 5), ("L", 19), ("R", 19), ("L", 33), ("R", 33)],
    7: [("L", 5), ("R", 5), ("C", 12), ("L", 19), ("R", 19), ("L", 33), ("R", 33)],
    8: [("L", 5), ("R", 5), ("C", 12), ("L", 19), ("R", 19), ("C", 26), ("L", 33), ("R", 33)],
    9: [("L", 5), ("R", 5), ("L", 15), ("R", 15), ("C", 19), ("L", 24), ("R", 24), ("L", 33), ("R", 33)],
    10: [("L", 5), ("R", 5), ("C", 10), ("L", 15), ("R", 15), ("L", 24), ("R", 24), ("C", 28), ("L", 33), ("R", 33)],
}


def heart_mask(x, y):
    x, y = x * 1.15, y * 1.15
    return (x * x + y * y - 1) ** 3 - x * x * y ** 3 <= 0


def large_suit(suit, w, h):
    """Rows of '#' for an ace: heart/spade from the implicit heart curve, diamond and club from shapes."""
    rows = []
    head_h = round(h * 0.72)
    for py in range(h):
        row = ""
        for px in range(w):
            nx = (px + 0.5 - w / 2) / (w / 2)
            on = False
            if suit == "hearts":
                on = heart_mask(nx, (h / 2 - (py + 0.5)) / (h / 2) + 0.05)
            elif suit == "diamonds":
                on = abs(nx) + abs((py + 0.5 - h / 2) / (h / 2)) <= 1
            elif suit == "spades":
                if py < head_h:
                    on = heart_mask(nx, -((head_h * 0.55 - py) / (head_h * 0.55)) + 0.1) and py >= 0
                else:
                    on = abs(nx) <= 0.12 + 0.55 * (py - head_h) / max(1, h - head_h)
            else:
                r = w * 0.27
                for cx, cy in ((w / 2, r + 0.5), (w / 2 - r * 1.05, head_h - r * 0.9), (w / 2 + r * 1.05, head_h - r * 0.9)):
                    if (px + 0.5 - cx) ** 2 + (py + 0.5 - cy) ** 2 <= r * r:
                        on = True
                if py >= head_h - 2:
                    on = on or abs(nx) <= 0.12 + 0.55 * max(0, py - head_h) / max(1, h - head_h)
            row += "#" if on else "."
        rows.append(row)
    return rows


def draw_pips(img, rank_index, suit):
    color = ink(suit)
    bitmap = SUIT_BITMAPS[suit]
    count = rank_index + 1
    if count == 1:
        draw_bitmap(img, large_suit(suit, 15, 17), 8, 13, color)
        return
    for column, y in PIP_LAYOUTS[count]:
        draw_bitmap(img, bitmap, PIP_X[column], y, color, flip=y > 20)


# Cat portraits for the face cards: the left half of the 16 columns, mirrored, 17 rows.
# o outline, f fur, l light fur, s stripe, e eye, n nose, p inner ear, w ruff, a suit colour,
# g gold, h hat shade, c feather.
PORTRAIT_HEAD = (
    "........", "........", "........", "........", "........",
    "..oo....", "..opo...", "..ofooo.", "..offfff", "..offfff", "..ofeeff", "..offfff",
    "..oflnnl", "...ofllo", "..owwwww", ".oaawwaa", "oaaaaaag",
)
PORTRAIT_HATS = {
    "J": {  # a green forest cap with a feather
        1: "......cc", 2: ".....ccc", 3: "...hhhhh", 4: "..hhhhhh", 5: "..hhhhhh", 6: "..hhhhhh", 7: "..hhhhhh",
    },
    "Q": {  # a small gold crown between the ears
        3: "....g..g", 4: "....gggg", 5: "..oogggg", 6: "..opgGgg",
    },
    "K": {  # a tall crown
        2: "..g..g.g", 3: "..gggggg", 4: "..gGgGgg", 5: "..gggggg", 6: "..opggGg",
    },
}
PORTRAIT_FUR = {"J": ((236, 150, 78, 255), (190, 98, 46, 255)), "Q": ((246, 232, 206, 255), (214, 190, 150, 255)),
                "K": ((150, 150, 164, 255), (104, 104, 120, 255))}


def make_portrait(letter, suit):
    fur, stripe = PORTRAIT_FUR[letter]
    suit_colour = ink(suit)
    colours = {
        "o": OUTLINE, "f": fur, "l": PAPER_LIGHT, "s": stripe, "e": (96, 190, 100, 255), "n": (222, 100, 120, 255),
        "p": (230, 140, 150, 255), "w": (244, 236, 218, 255), "a": suit_colour, "g": GOLD, "G": GOLD_DARK,
        "h": (58, 112, 70, 255), "c": INK_RED,
    }
    img = Image.new("RGBA", (16, 17), (0, 0, 0, 0))
    hat = PORTRAIT_HATS[letter]
    for y, head_row in enumerate(PORTRAIT_HEAD):
        row = hat.get(y, head_row)
        for x, ch in enumerate(row):
            if ch != ".":
                put(img, x, y, colours[ch])
                put(img, 15 - x, y, colours[ch])
    for x, y in ((5, 8), (10, 8), (4, 9), (11, 9)):  # forehead stripes
        if letter != "J" and img.getpixel((x, y))[3]:
            put(img, x, y, stripe)
    return img


def draw_face(img, letter, suit):
    d = ImageDraw.Draw(img)
    d.rectangle([8, 4, 23, 39], fill=(214, 192, 146, 255), outline=PAPER_EDGE)
    portrait = make_portrait(letter, suit)
    img.alpha_composite(portrait, (8, 5))
    img.alpha_composite(portrait.rotate(180), (8, 22))
    d.line([(9, 21), (22, 21)], fill=PAPER_EDGE)


def make_card(rank_index, suit, seed):
    rng = random.Random(seed)
    img = make_paper(rng, heavy_wear=seed % 3 == 0)
    rank = RANKS[rank_index]
    color = ink(suit)
    if rank in ("J", "Q", "K"):
        draw_face(img, rank, suit)
    else:
        draw_pips(img, rank_index, suit)
    index_x = 3 if len(rank) == 1 else 2
    corner = Image.new("RGBA", (CARD_W, CARD_H), (0, 0, 0, 0))
    draw_text(corner, rank, index_x, 3, color)
    draw_bitmap(corner, SUIT_BITMAPS[suit], 2, 10, color)
    img.alpha_composite(corner)
    img.alpha_composite(corner.rotate(180))
    return img


PAW_BITMAP = (
    "...##...##...",
    "...##...##...",
    "##.##...##.##",
    "##.........##",
    ".............",
    "....#####....",
    "...#######...",
    "..#########..",
    "..#########..",
    "..###...###..",
    "...##...##...",
)


def make_back(rng):
    img = make_paper(rng, heavy_wear=True)
    d = ImageDraw.Draw(img)
    d.rectangle([3, 3, CARD_W - 4, CARD_H - 4], fill=(40, 82, 62, 255), outline=PAPER)
    d.rectangle([5, 5, CARD_W - 6, CARD_H - 6], outline=(26, 58, 44, 255))
    for y in range(6, CARD_H - 6):
        for x in range(6, CARD_W - 6):
            if (x + y) % 6 == 0 or (x - y) % 6 == 0:
                img.putpixel((x, y), (58, 106, 78, 255))
    d.rectangle([8, 15, 24, 29], fill=(40, 82, 62, 255))
    draw_bitmap(img, PAW_BITMAP, 9, 17, PAPER)
    for _ in range(18):  # worn speckles over the print
        x, y = rng.randrange(4, CARD_W - 4), rng.randrange(4, CARD_H - 4)
        img.putpixel((x, y), (74, 118, 86, 255))
    return img


def make_cards():
    sheet = Image.new("RGBA", (CARD_W * 13, CARD_H * 5), (0, 0, 0, 0))
    for row, suit in enumerate(SUITS):
        for column in range(13):
            sheet.alpha_composite(make_card(column, suit, row * 13 + column + 1), (column * CARD_W, row * CARD_H))
    sheet.alpha_composite(make_back(random.Random(99)), (0, CARD_H * 4))
    return sheet


# ---------------------------------------------------------------- the Uno cards

UNO_COLORS = ((176, 56, 48), (222, 170, 60), (86, 140, 70), (64, 104, 150))  # red, yellow, green, blue
UNO_FIELD = (3, 3, CARD_W - 4, CARD_H - 4)
UNO_OVAL = (6, 7, 25, 36)
UNO_BACK = (52, 40, 40)
UNO_INK = (30, 22, 24, 255)
UNO_LIGHT = (244, 234, 205, 255)
PAPER_TONES = {PAPER: 1.0, PAPER_DARK: 0.9, PAPER_LIGHT: 1.08, PAPER_EDGE: 0.78}
SMALL_PAW = (".#.#.", "#...#", ".###.", ".###.")
LEAF = ("..##.", ".###.", "####.", ".##..", "#....")
SMALL_SKIP = (".###.", "#..##", "#.#.#", "##..#", ".###.")
_ARROW_UP = (".#.", "###", ".#.", ".#.", ".#.")
SMALL_REVERSE = tuple(up + "." + down for up, down in zip(_ARROW_UP, _ARROW_UP[::-1]))


def recolor_paper(img, box, color):
    """Turns the worn paper pixels inside box into the card colour, keeping the wear."""
    for y in range(box[1], box[3] + 1):
        for x in range(box[0], box[2] + 1):
            factor = PAPER_TONES.get(img.getpixel((x, y)))
            if factor is not None:
                img.putpixel((x, y), shade(color, factor))


def new_mask():
    return Image.new("L", (CARD_W, CARD_H), 0)


def stamp(img, mask, fill, outline):
    """Draws a 1-bit mask in fill with a one pixel outline."""
    img.paste(outline, (0, 0), mask.filter(ImageFilter.MaxFilter(3)))
    img.paste(fill, (0, 0), mask)


def corner_index(img, fill, outline, bitmap=None, text=None):
    """A small index in the top left and, turned around, in the bottom right."""
    mask = new_mask()
    if bitmap is not None:
        draw_bitmap(mask, bitmap, 4, 4, 255)
    else:
        draw_text(mask, text, 4, 4, 255)
    corner = Image.new("RGBA", (CARD_W, CARD_H), (0, 0, 0, 0))
    stamp(corner, mask, fill, outline)
    img.alpha_composite(corner)
    img.alpha_composite(corner.rotate(180))


def paper_oval(img, source, outline):
    """Pastes the centre oval of source (worn paper or recoloured paper) with an outline."""
    mask = new_mask()
    ImageDraw.Draw(mask).ellipse(UNO_OVAL, fill=255)
    img.paste(outline, (0, 0), mask.filter(ImageFilter.MaxFilter(3)))
    img.paste(source, (0, 0), mask)


def uno_card(column, color_index, seed):
    rng = random.Random(seed)
    img = make_paper(rng, heavy_wear=seed % 3 == 0)
    paper = img.copy()
    color = UNO_COLORS[color_index] + (255,)
    dark = shade(color, 0.4)
    recolor_paper(img, UNO_FIELD, color)
    paper_oval(img, paper, shade(color, 0.6))
    glyph = new_mask()
    gd = ImageDraw.Draw(glyph)
    if column <= 9:
        digit = str(column)
        scale = 3
        draw_bitmap(glyph, FONT[digit], (CARD_W - len(FONT[digit][0]) * scale) // 2, 10, 255, scale=scale)
        stamp(img, glyph, color, dark)
        paw = new_mask()
        draw_bitmap(paw, SMALL_PAW, 14, 29, 255)  # a small paw print under the number
        img.paste(shade(color, 0.85), (0, 0), paw)
        corner_index(img, UNO_LIGHT, dark, text=digit)
    elif column == 10:  # Skip: a ring with a slash
        gd.ellipse([8, 14, 23, 29], fill=255)
        gd.ellipse([11, 17, 20, 26], fill=0)
        gd.line([(10, 27), (21, 16)], fill=255, width=3)
        stamp(img, glyph, color, dark)
        corner_index(img, UNO_LIGHT, dark, bitmap=SMALL_SKIP)
    elif column == 11:  # Reverse: two opposing arrows
        gd.polygon([(7, 18), (11, 11), (15, 18)], fill=255)
        gd.rectangle([10, 17, 12, 31], fill=255)
        gd.polygon([(17, 24), (21, 31), (25, 24)], fill=255)
        gd.rectangle([20, 11, 22, 25], fill=255)
        stamp(img, glyph, color, dark)
        corner_index(img, UNO_LIGHT, dark, bitmap=SMALL_REVERSE)
    else:  # Draw Two: two small stacked cards above +2
        for x, y, tone in ((11, 9, 0.75), (15, 11, 1.0)):
            card = new_mask()
            ImageDraw.Draw(card).rectangle([x, y, x + 4, y + 6], fill=255)
            stamp(img, card, shade(color, tone), dark)
        draw_bitmap(glyph, FONT["+"], 10, 22, 255, scale=2)
        draw_bitmap(glyph, FONT["2"], 17, 22, 255, scale=2)
        stamp(img, glyph, color, dark)
        corner_index(img, UNO_LIGHT, dark, text="+2")
    return img


def uno_wild(plus_four, seed):
    img = make_paper(random.Random(seed), heavy_wear=seed % 3 == 0)
    paper = img.copy()
    recolor_paper(img, UNO_FIELD, UNO_BACK)
    mid_x, mid_y = 16, 22
    quadrants = paper.copy()
    boxes = ((0, 0, mid_x, mid_y), (mid_x, 0, CARD_W, mid_y), (0, mid_y, mid_x, CARD_H), (mid_x, mid_y, CARD_W, CARD_H))
    for color, box in zip(UNO_COLORS, boxes):
        part = paper.crop(box)
        recolor_paper(part, (0, 0, part.width - 1, part.height - 1), color)
        quadrants.paste(part, box[:2])
    paper_oval(img, quadrants, UNO_INK)
    d = ImageDraw.Draw(img)
    d.line([(mid_x, UNO_OVAL[1]), (mid_x, UNO_OVAL[3])], fill=UNO_INK)
    d.line([(UNO_OVAL[0], mid_y), (UNO_OVAL[2], mid_y)], fill=UNO_INK)
    if plus_four:
        glyph = new_mask()
        draw_bitmap(glyph, FONT["+"], 10, 17, 255, scale=2)
        draw_bitmap(glyph, FONT["4"], 17, 17, 255, scale=2)
        stamp(img, glyph, UNO_LIGHT, UNO_INK)
        corner_index(img, UNO_LIGHT, UNO_INK, text="+4")
    return img


def uno_back(rng):
    img = make_paper(rng, heavy_wear=True)
    recolor_paper(img, UNO_FIELD, UNO_BACK)
    ImageDraw.Draw(img).rectangle([5, 5, CARD_W - 6, CARD_H - 6], outline=UNO_INK)
    oval = new_mask()
    ImageDraw.Draw(oval).ellipse(UNO_OVAL, fill=255)
    stamp(img, oval, (150, 54, 44, 255), UNO_INK)
    draw_bitmap(img, PAW_BITMAP, 9, 16, GOLD)
    leaf = new_mask()
    draw_bitmap(leaf, LEAF, 6, 6, 255)
    leaves = Image.new("RGBA", (CARD_W, CARD_H), (0, 0, 0, 0))
    leaves.paste((74, 118, 86, 255), (0, 0), leaf)
    img.alpha_composite(leaves)
    img.alpha_composite(leaves.rotate(180))
    for _ in range(18):  # worn speckles
        x, y = rng.randrange(4, CARD_W - 4), rng.randrange(4, CARD_H - 4)
        if img.getpixel((x, y))[:3] == UNO_BACK:
            img.putpixel((x, y), (74, 56, 52, 255))
    return img


def make_uno_cards():
    sheet = Image.new("RGBA", (CARD_W * 13, CARD_H * 5), (0, 0, 0, 0))
    for row in range(4):
        for column in range(13):
            sheet.alpha_composite(uno_card(column, row, 200 + row * 13 + column + 1), (column * CARD_W, row * CARD_H))
    sheet.alpha_composite(uno_wild(False, 301), (0, CARD_H * 4))
    sheet.alpha_composite(uno_wild(True, 302), (CARD_W, CARD_H * 4))
    sheet.alpha_composite(uno_back(random.Random(299)), (CARD_W * 2, CARD_H * 4))
    return sheet


# ---------------------------------------------------------------- the dealer cat

FUR = (52, 50, 66, 255)
FUR_LIGHT = (84, 80, 102, 255)
FUR_DARK = (36, 34, 48, 255)
WHITE = (240, 236, 226, 255)
WHITE_SHADE = (206, 200, 190, 255)
PINK = (232, 130, 143, 255)
AMBER = (240, 190, 70, 255)
VEST = (122, 78, 44, 255)
VEST_DARK = (88, 54, 30, 255)
VEST_LIGHT = (150, 100, 58, 255)
VISOR = (58, 128, 78, 255)
VISOR_DARK = (34, 84, 52, 255)
BOW = (176, 56, 48, 255)
BAND = (176, 56, 48, 255)


def outline_pass(img):
    src = img.copy()
    for y in range(img.height):
        for x in range(img.width):
            if src.getpixel((x, y))[3] == 0:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < img.width and 0 <= ny < img.height and src.getpixel((nx, ny))[3] > 0:
                        img.putpixel((x, y), OUTLINE)
                        break


def dealer_frame(mood):
    img = Image.new("RGBA", (DEALER_W, DEALER_H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # torso: white shirt with a brown leather vest, flat at row 54 where the table's far edge is
    d.rectangle([12, 34, 43, 54], fill=WHITE)
    d.polygon([(12, 36), (22, 33), (24, 54), (12, 54)], fill=VEST)
    d.polygon([(43, 36), (33, 33), (31, 54), (43, 54)], fill=VEST)
    d.line([(12, 38), (12, 54)], fill=VEST_LIGHT)
    d.line([(43, 38), (43, 54)], fill=VEST_DARK)
    d.line([(23, 40), (23, 54)], fill=VEST_DARK)
    d.line([(32, 40), (32, 54)], fill=VEST_DARK)
    for y in (44, 49):  # vest buttons
        d.rectangle([21, y, 22, y + 1], fill=GOLD)
        d.rectangle([33, y, 34, y + 1], fill=GOLD)
    d.polygon([(24, 33), (32, 33), (28, 44)], fill=WHITE_SHADE)
    # bow tie
    d.polygon([(21, 35), (28, 38), (21, 41)], fill=BOW)
    d.polygon([(35, 35), (28, 38), (35, 41)], fill=BOW)
    d.rectangle([27, 37, 28, 39], fill=(130, 38, 34, 255))
    # head
    d.ellipse([14, 12, 41, 36], fill=FUR)
    d.polygon([(14, 22), (14, 6), (24, 14)], fill=FUR)  # ears
    d.polygon([(41, 22), (41, 6), (31, 14)], fill=FUR)
    d.polygon([(16, 17), (16, 10), (21, 15)], fill=PINK)
    d.polygon([(39, 17), (39, 10), (34, 15)], fill=PINK)
    d.ellipse([18, 26, 37, 37], fill=WHITE)  # white muzzle
    d.polygon([(27, 18), (28, 18), (28, 30), (27, 30)], fill=WHITE)  # blaze
    d.ellipse([15, 14, 22, 20], fill=FUR_LIGHT)
    # eyeshade visor
    d.polygon([(13, 19), (42, 19), (44, 25), (11, 25)], fill=VISOR)
    d.line([(13, 19), (42, 19)], fill=VISOR_DARK)
    d.line([(11, 25), (44, 25)], fill=VISOR_DARK)
    d.line([(14, 20), (24, 20)], fill=(110, 180, 120, 255))
    d.rectangle([10, 21, 11, 24], fill=FUR_DARK)
    d.rectangle([44, 21, 45, 24], fill=FUR_DARK)
    # eyes sit below the visor
    if mood == "blink":
        d.line([(19, 28), (23, 28)], fill=OUTLINE)
        d.line([(32, 28), (36, 28)], fill=OUTLINE)
    elif mood == "smug":
        for ex in (19, 32):
            d.line([(ex, 29), (ex + 1, 28)], fill=OUTLINE)
            d.line([(ex + 2, 28), (ex + 4, 28)], fill=OUTLINE)
    elif mood == "shocked":
        for ex in (19, 32):
            d.rectangle([ex, 26, ex + 4, 30], fill=WHITE)
            d.rectangle([ex + 1, 27, ex + 3, 29], fill=AMBER)
            d.rectangle([ex + 2, 27, ex + 2, 29], fill=OUTLINE)
    else:
        for ex in (19, 32):
            d.rectangle([ex, 27, ex + 4, 30], fill=AMBER)
            d.rectangle([ex + 2, 27, ex + 2, 30], fill=OUTLINE)
            d.point((ex + 4, 27), fill=WHITE)
    d.polygon([(26, 31), (30, 31), (28, 33)], fill=PINK)  # nose
    if mood == "shocked":
        d.rectangle([26, 34, 30, 36], fill=OUTLINE)
        d.rectangle([27, 35, 29, 36], fill=PINK)
    elif mood == "smug":
        d.line([(23, 34), (26, 35)], fill=OUTLINE)
        d.line([(30, 35), (33, 34)], fill=OUTLINE)
        d.point((34, 33), fill=OUTLINE)
    else:
        d.line([(24, 34), (27, 35)], fill=OUTLINE)
        d.line([(29, 35), (32, 34)], fill=OUTLINE)
    for side in (-1, 1):  # whiskers
        x0 = 20 if side < 0 else 35
        for dy in (0, 2):
            d.line([(x0, 32 + dy), (x0 + side * 9, 31 + dy * 2)], fill=WHITE_SHADE)
    # arms resting on the table, with red garters
    for x0 in (6, 38):
        d.polygon([(x0 + 3, 37), (x0 + 10, 37), (x0 + 11, 57), (x0 + 2, 57)], fill=WHITE)
        d.line([(x0 + 3, 40), (x0 + 3, 56)], fill=WHITE_SHADE)
        d.rectangle([x0 + 2, 44, x0 + 11, 45], fill=BAND)
        d.ellipse([x0, 55, x0 + 12, 63], fill=FUR)
        d.line([(x0 + 4, 59), (x0 + 4, 62)], fill=FUR_DARK)
        d.line([(x0 + 8, 59), (x0 + 8, 62)], fill=FUR_DARK)
    outline_pass(img)
    return img


def make_dealer():
    sheet = Image.new("RGBA", (DEALER_W * 4, DEALER_H), (0, 0, 0, 0))
    for index, mood in enumerate(("idle", "blink", "smug", "shocked")):
        sheet.alpha_composite(dealer_frame(mood), (index * DEALER_W, 0))
    return sheet


# ---------------------------------------------------------------- the wooden table

PLANKS = ((122, 82, 48), (110, 72, 42), (132, 90, 54), (116, 78, 46))


def shade(color, factor):
    return tuple(max(0, min(255, round(c * factor))) for c in color[:3]) + (255,)


def make_plank_area(rng, width, height, top_y, rows):
    """Horizontal planks with grain, knots, nails, stains and scratches."""
    img = Image.new("RGBA", (width, height), (0, 0, 0, 255))
    px = img.load()
    y = top_y
    index = 0
    while y < height:
        thickness = rng.randrange(17, 23)
        base = PLANKS[index % len(PLANKS)]
        for yy in range(y, min(height, y + thickness)):
            edge = yy - y
            for x in range(width):
                factor = (0.86 + 0.2 * yy / height) + (rng.random() - 0.5) * 0.08
                if edge == 0:
                    factor *= 0.45
                elif edge == 1:
                    factor *= 1.12
                elif edge >= thickness - 2:
                    factor *= 0.85
                px[x, yy] = shade(base, factor)
        for _ in range(26):  # grain streaks
            gx, gy, length = rng.randrange(width), rng.randrange(y + 2, min(height, y + thickness - 1)), rng.randrange(6, 34)
            tone = 0.82 if rng.random() < 0.65 else 1.14
            for x in range(gx, min(width, gx + length)):
                px[x, gy] = shade(px[x, gy], tone)
        for _ in range(rng.randrange(0, 3)):  # knots
            kx, ky = rng.randrange(20, width - 20), y + thickness // 2
            for ring, tone in ((5, 0.7), (3, 0.55), (1, 0.4)):
                for yy in range(ky - ring // 2 - 1, ky + ring // 2 + 2):
                    for xx in range(kx - ring - 1, kx + ring + 2):
                        if ((xx - kx) / (ring + 1)) ** 2 + ((yy - ky) / (ring / 2 + 1)) ** 2 <= 1 and 0 <= yy < height:
                            px[xx, yy] = shade(base, tone)
        for nail_x in (rng.randrange(6, 14), width - rng.randrange(6, 14)):  # nails
            ny = y + thickness // 2
            for dx, dy, tone in ((0, 0, 0.35), (1, 0, 0.5), (0, 1, 0.5), (1, 1, 0.8)):
                if ny + dy < height:
                    px[nail_x + dx, ny + dy] = shade((150, 150, 150), tone)
        y += thickness
        index += 1
    for _ in range(60):  # long scratches
        sx, sy = rng.randrange(width), rng.randrange(top_y, height)
        length, slope = rng.randrange(6, 28), rng.choice((-1, 0, 0, 1))
        for i in range(length):
            if 0 <= sx + i < width and 0 <= sy + (i * slope) // 4 < height:
                px[sx + i, sy + (i * slope) // 4] = shade(px[sx + i, sy + (i * slope) // 4], 1.25)
    d = ImageDraw.Draw(img)
    for _ in range(3):  # mug rings
        cx, cy, r = rng.randrange(50, width - 50), rng.randrange(top_y + 20, height - 20), rng.randrange(6, 9)
        for angle in range(0, 360, 6):
            if rng.random() < 0.85:
                x, y2 = round(cx + r * math.cos(math.radians(angle))), round(cy + r * 0.5 * math.sin(math.radians(angle)))
                if 0 <= x < width and 0 <= y2 < height:
                    px[x, y2] = shade(px[x, y2], 0.68)
    bx, by = rng.randrange(60, width - 60), rng.randrange(top_y + 40, height - 20)  # a burn mark
    for yy in range(by - 4, by + 5):
        for xx in range(bx - 7, bx + 8):
            if ((xx - bx) / 7.0) ** 2 + ((yy - by) / 4.0) ** 2 <= 1 and rng.random() < 0.85 and 0 <= yy < height:
                px[xx, yy] = shade(px[xx, yy], 0.45)
    crack_x, crack_y = rng.randrange(80, width - 80), top_y + 4  # one long crack
    while crack_y < height - 4:
        px[crack_x, crack_y] = shade((60, 36, 20), 0.5)
        if rng.random() < 0.7:
            crack_y += 1
        crack_x += rng.choice((-1, 0, 1))
        if rng.random() < 0.1:
            break
    return img


def make_table(rng, surface_art=None):
    """The blackjack table carves player arcs; other tables pass surface_art(img, rng) instead."""
    img = Image.new("RGBA", (TABLE_W, TABLE_H), (0, 0, 0, 0))
    surface_h = 150
    top_left, top_right = 96, TABLE_W - 96
    planks = make_plank_area(rng, TABLE_W, TABLE_H, 4, 0)
    mask = Image.new("L", (TABLE_W, TABLE_H), 0)
    md = ImageDraw.Draw(mask)
    md.polygon([(top_left, 4), (top_right, 4), (TABLE_W - 1, surface_h), (0, surface_h)], fill=255)
    img.paste(planks, (0, 0), mask)
    d = ImageDraw.Draw(img)
    if surface_art is not None:
        surface_art(img, rng)
    # carved arcs for the players, with a pale lip below each cut
    for radius_x, radius_y in (((200, 112), (168, 90)) if surface_art is None else ()):
        previous = None
        for angle in range(6, 175, 3):
            point = (round(240 + radius_x * math.cos(math.radians(angle))), round(8 + radius_y * math.sin(math.radians(angle))))
            if previous is not None and rng.random() < 0.93 and img.getpixel(point)[3] > 0 and img.getpixel(previous)[3] > 0:
                d.line([previous, point], fill=(52, 30, 18, 255))
                d.line([(previous[0], previous[1] + 1), (point[0], point[1] + 1)], fill=(150, 106, 66, 255))
            previous = point
    # table edge: a bevel and a darker front apron
    d.line([(top_left, 3), (top_right, 3)], fill=(164, 118, 74, 255))
    d.line([(top_left, 4), (top_right, 4)], fill=(60, 36, 22, 255))
    for y in range(surface_h):
        t = y / surface_h
        left = round(top_left * (1 - t))
        right = round(top_right + (TABLE_W - 1 - top_right) * t)
        for x in (left, right):
            img.putpixel((min(max(x, 0), TABLE_W - 1), y), (60, 36, 22, 255))
        for x in (left + 1, right - 1):
            img.putpixel((min(max(x, 0), TABLE_W - 1), y), (168, 120, 76, 255))
    apron = Image.new("RGBA", (TABLE_W, TABLE_H - surface_h), (0, 0, 0, 255))
    ap = apron.load()
    for y in range(apron.height):
        for x in range(TABLE_W):
            factor = 0.62 + (rng.random() - 0.5) * 0.06
            if y == 0:
                factor = 0.32
            elif y == 1:
                factor = 0.95
            elif y >= apron.height - 2:
                factor = 0.4
            ap[x, y] = shade(PLANKS[(x // 53) % len(PLANKS)], factor)
    for _ in range(80):  # vertical grain on the apron
        gx, gy, length = rng.randrange(TABLE_W), rng.randrange(2, apron.height - 2), rng.randrange(3, 9)
        for i in range(length):
            if gy + i < apron.height:
                ap[gx, gy + i] = shade(ap[gx, gy + i], 0.8)
    for x in range(53, TABLE_W, 53):  # board seams
        for y in range(2, apron.height):
            ap[x, y] = shade(ap[x, y], 0.5)
    img.paste(apron, (0, surface_h))
    # chips along the back and the front edge
    for _ in range(14):
        x = rng.randrange(top_left + 4, top_right - 4)
        for dx in range(rng.randrange(2, 5)):
            img.putpixel((x + dx, 4), (46, 26, 16, 255))
            img.putpixel((x + dx, 3), (0, 0, 0, 0))
    for _ in range(10):
        x = rng.randrange(4, TABLE_W - 4)
        for dx in range(rng.randrange(2, 6)):
            img.putpixel((x + dx, surface_h + 1), (40, 22, 14, 255))
    return img


FISH = ("..###...#", ".#####.##", "########.", ".#####.##", "..###...#")
CARVE_DARK = (52, 30, 18, 255)
CARVE_LIP = (150, 106, 66, 255)


def round_table_art(img, rng):
    """A faint, scuffed and stained circle where the draw and discard piles go."""
    cx, cy, rx, ry = 240, 70, 60, 55
    px = img.load()
    for y in range(cy - ry - 3, cy + ry + 4):
        for x in range(cx - rx - 3, cx + rx + 4):
            if px[x, y][3] == 0:
                continue
            dist = math.hypot((x - cx) / rx, (y - cy) / ry)
            if dist <= 0.93:
                roll = rng.random()
                if roll < 0.12:
                    px[x, y] = shade(px[x, y], 0.93)
                elif roll < 0.2:
                    px[x, y] = shade(px[x, y], 1.06)
                else:
                    px[x, y] = shade(px[x, y], 1.03)
            elif dist <= 1.0 and rng.random() < 0.75:  # stained ring
                px[x, y] = shade(px[x, y], 0.86)
            elif dist <= 1.04 and rng.random() < 0.4:  # pale lip outside the ring
                px[x, y] = shade(px[x, y], 1.08)
    for radius in (0.78, 0.6, 0.42):  # broken scuff rings
        start = rng.randrange(0, 360)
        for angle in range(start, start + rng.randrange(110, 230), 2):
            x = round(cx + rx * radius * math.cos(math.radians(angle)))
            y = round(cy + ry * radius * math.sin(math.radians(angle)))
            if px[x, y][3] and rng.random() < 0.8:
                px[x, y] = shade(px[x, y], 0.92)


def carve_fish(img, x0, y0, facing_left):
    rows = tuple(row[::-1] for row in FISH) if facing_left else FISH
    mask = Image.new("L", img.size, 0)
    lip = Image.new("L", img.size, 0)
    draw_bitmap(mask, rows, x0, y0, 255)
    draw_bitmap(lip, rows, x0, y0 + 1, 255)
    img.paste(CARVE_LIP, (0, 0), lip)
    img.paste(CARVE_DARK, (0, 0), mask)
    img.putpixel((x0 + (1 if facing_left else 7), y0 + 1), CARVE_LIP)  # the eye


def pond_table_art(img, rng):
    """A small painted pond with pale ripples, and a few carved fish around it."""
    cx, cy, rx, ry = 240, 70, 65, 30
    px = img.load()
    for y in range(cy - ry - 8, cy + ry + 9):
        for x in range(cx - rx - 8, cx + rx + 9):
            if px[x, y][3] == 0:
                continue
            nx, ny = (x - cx) / rx, (y - cy) / ry
            wobble = 1 + 0.04 * math.sin(3 * math.atan2(ny, nx) + 1) + 0.03 * math.sin(5 * math.atan2(ny, nx) + 2)
            dist = math.hypot(nx, ny) / wobble
            if dist <= 1.0:
                tone = 0.9 + 0.18 * (y - (cy - ry)) / (2 * ry) + (rng.random() - 0.5) * 0.08
                px[x, y] = shade((52, 112, 116), tone)
            elif dist <= 1.09 and rng.random() < 0.92:  # carved shore
                px[x, y] = CARVE_DARK
            elif dist <= 1.15 and y > cy and rng.random() < 0.5:  # pale lip along the bottom
                px[x, y] = CARVE_LIP
    ripples = ((228, 62, 13, 4), (262, 78, 10, 3), (246, 70, 20, 7), (212, 80, 6, 2), (275, 60, 6, 2))
    for ox, oy, rrx, rry in ripples:
        start = rng.randrange(0, 360)
        for angle in range(start, start + rng.randrange(150, 260), 4):
            x = round(ox + rrx * math.cos(math.radians(angle)))
            y = round(oy + rry * math.sin(math.radians(angle)))
            if math.hypot((x - cx) / rx, (y - cy) / ry) < 0.9:
                px[x, y] = (176, 218, 210, 255)
    for x, y, facing_left in ((126, 58, False), (336, 52, True), (152, 100, True), (318, 104, False), (170, 30, False)):
        carve_fish(img, x, y, facing_left)
    carve_fish(img, 232, 84, False)
    for x in range(232, 241):  # the fish inside the pond is only dimly cut into the water
        for y in range(84, 90):
            if px[x, y] == CARVE_DARK:
                px[x, y] = (30, 70, 80, 255)
            elif px[x, y] == CARVE_LIP:
                px[x, y] = (96, 160, 160, 255)


# ---------------------------------------------------------------- mode menu emblems

WHITE_PX = (255, 255, 255, 255)


def emblem_spade():
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    draw_bitmap(img, SUIT_BITMAPS["spades"], 1, 1, WHITE_PX, scale=5)
    return img


def emblem_cards():
    """Two overlapping cards: a plain outline behind, a solid one in front with a heart cut out."""
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle([2, 1, 18, 23], outline=WHITE_PX)
    d.rectangle([3, 2, 17, 22], outline=WHITE_PX)
    d.rectangle([11, 7, 29, 30], fill=(0, 0, 0, 0))
    d.rectangle([11, 7, 29, 30], fill=WHITE_PX)
    heart = [(x, y) for y, row in enumerate(SUIT_BITMAPS["hearts"][:5]) for x, ch in enumerate(row) if ch == "#"]
    for x, y in heart:
        for dx in range(2):
            for dy in range(2):
                img.putpixel((15 + x * 2 + dx, 14 + y * 2 + dy), (0, 0, 0, 0))
    return img


if __name__ == "__main__":
    os.makedirs("assets/cardgames", exist_ok=True)
    make_cards().save("assets/cardgames/cards.png")
    make_dealer().save("assets/cardgames/dealer_cat.png")
    make_table(random.Random(11)).save("assets/cardgames/table_blackjack.png")
    make_uno_cards().save("assets/cardgames/uno_cards.png")
    make_table(random.Random(21), round_table_art).save("assets/cardgames/table_round.png")
    make_table(random.Random(31), pond_table_art).save("assets/cardgames/table_pond.png")
    emblem_cards().save("assets/ui/mode_menu/emblem_cards.png")
    emblem_spade().save("assets/ui/mode_menu/emblem_spade.png")
    print("card game art generated")
