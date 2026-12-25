"""Generates the wildlife sprite sheets: mouse, birds, fish and the burrow mound.

Run from the project root:  python3 assets/placeholder/generate_wildlife.py
Requires Pillow (development-time only). Original work, released under CC0.
Reuses the drawing helpers and outline colour of generate_cat_sheet.py so the
animals match the cat. Animation tables (rows, frame counts, speeds) must stay
in sync with scripts/wildlife/mouse.gd, bird.gd and fish.gd.

Every sprite faces right. Mice and the mound are anchored at the bottom row of
their cell (the ground); birds and fish are centred in their cell.
"""
import math
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generate_cat_sheet import bezier, capsule, outline, polygon, put  # noqa: E402

EYE = (20, 20, 30, 255)
WHITE = (240, 246, 244, 255)


def new(w, h):
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


def lerp(a, b, t):
    return a + (b - a) * t


def rim(img, base, light):
    src = img.copy()
    for y in range(1, img.height):
        for x in range(img.width):
            if src.getpixel((x, y)) == base and src.getpixel((x, y - 1))[3] == 0:
                img.putpixel((x, y), light)


def tail_line(img, points, color, thickness=1):
    for i in range(22):
        x, y = bezier(*points, i / 21)
        for k in range(thickness):
            put(img, int(x), int(y) + k, color)


# ------------------------------------------------------------------ mouse
MW, MH = 20, 12
M_FUR, M_LIGHT, M_SHADE = (158, 138, 124, 255), (200, 180, 162, 255), (112, 96, 90, 255)
M_BELLY, M_EAR, M_NOSE, M_TAIL = (230, 214, 194, 255), (238, 166, 178, 255), (242, 120, 142, 255), (228, 178, 178, 255)
GROUND_M = 11.9


def mouse_stand(dy=0.0, head_dy=0.0, nose=0, ear=0.0, feet=None, tail=None, stretch=0.0, arch=0.0, blink=False):
    feet = feet or {"fh": (4.6, GROUND_M), "nh": (6.6, GROUND_M), "ff": (11.4, GROUND_M), "nf": (13.0, GROUND_M)}
    return {"b": (5.2 - stretch, 8.0 + dy + arch), "c": (11.2 + stretch, 7.7 + dy), "rb": 2.7, "rc": 2.4,
            "head": (14.6 + stretch, 7.2 + dy + head_dy), "nose": nose, "ear": ear, "feet": feet, "blink": blink,
            "tail": tail or ((3.0, 8.6 + dy), (0.4, 9.4 + dy), (0.2, 5.8 + dy), (2.4, 4.4 + dy)), "sit": False}


def mouse_sit(dy=0.0, head_dx=0.0, nose=0, ear=0.0, blink=False, lift=0.0):
    """Upright on the hind legs. `lift` shifts the whole mouse down (for popping out of a hole)."""
    g = GROUND_M + lift
    return {"b": (7.0, 9.1 + lift), "c": (9.2, 5.6 + dy + lift), "rb": 3.0, "rc": 2.4,
            "head": (10.8 + head_dx, 3.5 + dy + lift), "nose": nose, "ear": ear, "blink": blink, "sit": True,
            "feet": {"fh": (7.4, g), "nh": (9.6, g), "ff": (11.0, 7.6 + dy + lift), "nf": (11.6, 7.4 + dy + lift)},
            "tail": ((4.2, 10.3 + lift), (1.6, 11.4 + lift), (0.6, 9.0 + lift), (1.6, 7.0 + lift))}


def draw_mouse(pose, crop_y=None):
    img = new(MW, MH)
    feet = pose["feet"]
    b, c, head = pose["b"], pose["c"], pose["head"]
    for key, color in (("fh", M_SHADE), ("ff", M_SHADE)):
        hip = (b[0] + 0.5, b[1] + 1.2) if key == "fh" else (c[0] - 0.4, c[1] + 1.2)
        capsule(img, hip, feet[key], 0.9, 0.7, color)
    capsule(img, b, c, pose["rb"], pose["rc"], lambda t, s: M_BELLY if s < -0.65 and t > 0.3 else M_SHADE if s < -0.2 else M_FUR)
    for key in ("nh", "nf"):
        hip = (b[0] + 0.8, b[1] + 1.4) if key == "nh" else (c[0] - 0.2, c[1] + 1.4)
        capsule(img, hip, feet[key], 1.0, 0.8, M_FUR)
        put(img, int(feet[key][0]) + 1, int(feet[key][1]), M_EAR)
    hx, hy = head
    capsule(img, c, (hx, hy), pose["rc"] - 0.4, 1.9, M_FUR)
    capsule(img, (hx + 0.6, hy + 0.2), (hx + 3.2, hy + 0.9), 1.9, 0.8, lambda t, s: M_LIGHT if s > 0.6 else M_FUR)
    capsule(img, (hx - 1.0, hy - 2.2 + pose["ear"]), (hx - 1.0, hy - 2.2 + pose["ear"]), 1.9, 1.9, M_SHADE)  # far ear
    capsule(img, (hx - 0.2, hy - 2.5 + pose["ear"]), (hx - 0.2, hy - 2.5 + pose["ear"]), 2.1, 2.1, M_FUR)
    capsule(img, (hx - 0.2, hy - 2.4 + pose["ear"]), (hx - 0.2, hy - 2.4 + pose["ear"]), 1.2, 1.2, M_EAR)
    nx, ny = int(hx + 3.6), int(hy + 0.9 + pose["nose"] * 0.5)
    put(img, nx, ny, M_NOSE)
    ex, ey = int(hx + 1.2), int(hy - 0.4)
    if pose["blink"]:
        put(img, ex, ey + 1, EYE)
    else:
        put(img, ex, ey, EYE)
        put(img, ex, ey + 1, EYE)
    rim(img, M_FUR, M_LIGHT)
    if crop_y is not None:
        for y in range(int(crop_y), MH):
            for x in range(MW):
                img.putpixel((x, y), (0, 0, 0, 0))
    out = img.copy()
    outline_pass(out, img)
    if not pose.get("no_tail"):
        tail_line(out, pose["tail"], M_TAIL)
    if crop_y is not None:
        for y in range(int(crop_y), MH):
            for x in range(MW):
                out.putpixel((x, y), (0, 0, 0, 0))
    return out


def outline_pass(canvas, body):
    """Dark outline around the body only (so the thin tail stays light and delicate)."""
    from generate_cat_sheet import OUTLINE
    src = body
    for y in range(MH):
        for x in range(MW):
            if src.getpixel((x, y))[3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < MW and 0 <= ny < MH and src.getpixel((nx, ny))[3]:
                    canvas.putpixel((x, y), OUTLINE)
                    break
    return canvas


def mouse_walk(i, n=6, run=False):
    p = i / n
    amp, lift = (3.4, 2.0) if run else (1.7, 1.1)
    stance = 0.5

    def foot(base, off):
        u = (p + off) % 1.0
        if u < stance:
            return (base + amp - 2 * amp * u / stance, GROUND_M)
        v = (u - stance) / (1 - stance)
        return (base - amp + 2 * amp * v, GROUND_M - lift * math.sin(math.pi * v))

    feet = {"nh": foot(6.4, 0.5), "fh": foot(4.8, 0.0), "nf": foot(13.0, 0.0), "ff": foot(11.2, 0.5)}
    if run:  # gallop: the spine stretches and gathers
        s = math.sin(2 * math.pi * p)
        return mouse_stand(dy=-0.5 * abs(s), stretch=0.9 * s, arch=-0.6 * (1 - s) * 0.5, feet=feet,
                           head_dy=0.3 * s, ear=0.6, nose=0,
                           tail=((2.6, 8.4), (0.2, 7.4 + s), (0.2, 6.0), (1.4, 5.2 + s * 0.5)))
    bob = 0.25 * math.sin(4 * math.pi * p)
    return mouse_stand(dy=bob, feet=feet, nose=int(i % 2), head_dy=0.2 * math.sin(2 * math.pi * p),
                       tail=((3.0, 8.6), (0.6, 9.8 + math.sin(2 * math.pi * p)), (0.4, 7), (1.6, 6.2)))


def mouse_idle(i):
    return mouse_stand(head_dy=(0.0, 0.35, 0.0, -0.2)[i], nose=(0, 1, 0, -1)[i], ear=(0, 0, 0.8, 0)[i],
                       blink=(i == 3), dy=0.0)


MOUSE_ROWS = [  # name, fps, loops, frames
    ("idle", 5.0, True, [mouse_idle(i) for i in range(4)]),
    ("walk", 12.0, True, [mouse_walk(i) for i in range(6)]),
    ("run", 20.0, True, [mouse_walk(i, run=True) for i in range(6)]),
    ("sit", 4.0, True, [mouse_sit(0.0, 0.0, 0, 0.0), mouse_sit(0.15, 0.6, 1, 0.0), mouse_sit(0.0, 0.6, 0, 0.8),
                        mouse_sit(0.0, 0.0, -1, 0.0, blink=True)]),
]
# The mound sprite is drawn in front of the mouse, so a mouse shifted down is hidden behind it.
MOUSE_EMERGE = [draw_mouse({**mouse_sit(lift=l, ear=0.4), "no_tail": l > 3}) for l in (9.0, 6.5, 4.0, 1.8, 0.0)]
MOUSE_DUCK = [draw_mouse({**mouse_stand(dy=d, ear=0.4), "no_tail": d > 4}) for d in (0.0, 2.5, 5.0, 8.0, 10.5)]


def make_mouse():
    rows = [(n, f, l, [draw_mouse(p) for p in frames]) for n, f, l, frames in MOUSE_ROWS]
    rows.append(("emerge", 9.0, False, MOUSE_EMERGE))
    rows.append(("duck", 12.0, False, MOUSE_DUCK))
    sheet = new(6 * MW, len(rows) * MH)
    for r, (name, fps, loops, frames) in enumerate(rows):
        for c, frame in enumerate(frames):
            sheet.paste(frame, (c * MW, r * MH))
        print(f"mouse row {r}: {name:7s} frames={len(frames)} fps={fps} loop={loops}")
    sheet.save("assets/sprites/mouse_sheet.png")


def make_mound():
    img = new(16, 8)
    dirt, dark, light = (58, 74, 56, 255), (12, 16, 18, 255), (86, 104, 70, 255)
    for y in range(2, 8):
        for x in range(16):
            dx, dy = (x - 7.5) / 7.8, (y - 8.0) / 5.6
            if dx * dx + dy * dy <= 1.0:
                put(img, x, y, dirt if (x + y) % 5 else (70, 88, 62, 255))
    for x in range(5, 11):  # the dark opening
        for y in range(4, 8):
            if ((x - 7.5) / 3.2) ** 2 + ((y - 7.5) / 3.4) ** 2 <= 1.0:
                put(img, x, y, dark)
    for x in range(3, 13):
        put(img, x, 2 + (abs(x - 7.5) > 3.5) + (abs(x - 7.5) > 5), light)
    for x, y in ((2, 6), (13, 6), (4, 7), (12, 7)):
        put(img, x, y, (96, 112, 100, 255))
    img.save("assets/sprites/mouse_hole.png")


# ------------------------------------------------------------------ bird
BW, BH = 24, 16
BIRDS = [  # back, belly, wing, beak
    ((76, 130, 212, 255), (250, 226, 122, 255), (48, 92, 172, 255), (250, 182, 70, 255)),
    ((206, 62, 66, 255), (236, 128, 104, 255), (150, 38, 54, 255), (252, 170, 60, 255)),
    ((156, 110, 74, 255), (230, 210, 180, 255), (108, 74, 54, 255), (232, 200, 120, 255)),
]


def wing_poly(shoulder, angle_deg, length, front=2.2, rear=4.2):
    a = math.radians(angle_deg)
    tip = (shoulder[0] + length * math.cos(a) * 0.9 - 1.0, shoulder[1] - length * math.sin(a))
    return [(shoulder[0] + front, shoulder[1]), tip, (shoulder[0] - rear, shoulder[1] + 1.2)]


def draw_bird(species, wing_angle, tuck=False, pitch=0.0):
    back, belly, wing, beak = BIRDS[species]
    dark = tuple(int(c * 0.72) for c in wing[:3]) + (255,)
    img = new(BW, BH)
    cy = 8.5 + pitch * 0.4
    sh = (12.6, cy - 1.0)
    length = 4.0 if tuck else 8.4
    angle = 168 if tuck else wing_angle
    polygon(img, wing_poly((sh[0] + 0.8, sh[1] - 0.4), angle - 12, length * 0.92), dark)  # far wing
    polygon(img, [(7.4, cy - 0.4), (1.8, cy + 1.2 + pitch * 0.2), (1.8, cy - 1.2 + pitch * 0.2), (7.4, cy - 1.4)], wing)  # tail
    capsule(img, (9.0, cy), (15.0, cy - 0.4), 3.2, 2.9, lambda t, s: belly if s < -0.35 else back)
    capsule(img, (16.6, cy - 1.6 - pitch * 0.2), (16.6, cy - 1.6 - pitch * 0.2), 2.6, 2.6, lambda t, s: back)
    polygon(img, [(18.6, cy - 2.4 - pitch * 0.2), (22.4, cy - 1.2 - pitch * 0.2), (18.6, cy - 0.2 - pitch * 0.2)], beak)
    put(img, 17, int(cy - 2.6), EYE)
    polygon(img, wing_poly(sh, angle, length), wing)  # near wing
    if not tuck:
        tip = wing_poly(sh, angle, length)[1]
        put(img, int(tip[0]), int(tip[1]), dark)
    rim(img, back, tuple(min(255, int(c * 1.25)) for c in back[:3]) + (255,))
    outline(img)
    return img


FLAP_ANGLES = [100, 62, 18, -30, -62, 8]


def make_birds():
    sheet = new(8 * BW, len(BIRDS) * BH)
    for s in range(len(BIRDS)):
        frames = [draw_bird(s, a, pitch=-0.6 if a > 30 else 0.4) for a in FLAP_ANGLES]
        frames.append(draw_bird(s, 14, pitch=0.0))      # glide
        frames.append(draw_bird(s, 0, tuck=True, pitch=1.0))  # tucked
        for c, frame in enumerate(frames):
            sheet.paste(frame, (c * BW, s * BH))
    sheet.save("assets/sprites/bird_sheet.png")
    print("bird sheet: 3 species x [flap x6, glide, tuck]")


# ------------------------------------------------------------------ fish
FW, FH = 18, 10
FISH = [  # body, belly, fin, accent
    ((244, 140, 56, 255), (255, 214, 150, 255), (226, 96, 48, 255), (250, 246, 236, 255)),
    ((126, 176, 170, 255), (214, 232, 226, 255), (84, 132, 138, 255), (60, 100, 116, 255)),
    ((236, 206, 84, 255), (252, 240, 176, 255), (212, 160, 60, 255), (200, 120, 50, 255)),
    # koi (hub pond): kohaku (white with red), showa (orange with black)
    ((246, 242, 234, 255), (255, 252, 246, 255), (236, 226, 214, 255), (222, 58, 40, 255)),
    ((242, 128, 40, 255), (252, 214, 170, 255), (250, 236, 220, 255), (36, 30, 34, 255)),
]
KOI_PATCHES = {3: [(5, 8), (10, 13)], 4: [(6, 7), (11, 12)]}


def draw_fish(species, phase):
    body, belly, fin, accent = FISH[species]
    img = new(FW, FH)
    yc, nose, base = 5.0, 16.6, 5.0
    span = nose - base

    def offset(u):  # undulation grows toward the tail
        return 1.1 * math.sin(phase - 2.6 * u) * (0.15 + 0.85 * u)

    columns = []
    for x in range(int(base), int(nose) + 1):
        u = 1 - (x + 0.5 - base) / span
        h = 2.6 * math.sin(math.pi * (0.08 + 0.78 * (1 - u))) * (1 - 0.45 * u) + 0.3
        columns.append((x, yc + offset(u), h, u))
    tail_c = yc + offset(1.0)
    swing = 2.0 * math.sin(phase - 2.6 + 0.9)
    polygon(img, [(base + 0.5, tail_c), (0.8, tail_c - 2.7 + swing), (1.6, tail_c + swing * 0.3), (0.8, tail_c + 2.7 + swing)], fin)
    dorsal_c = yc + offset(0.55)
    polygon(img, [(8.0, dorsal_c - 2.2), (11.2, dorsal_c - 4.3 + 0.3 * math.sin(phase)), (12.4, dorsal_c - 2.2)], fin)
    for x, c, h, u in columns:
        for y in range(int(c - h), int(c + h) + 1):
            s = (c - (y + 0.5)) / max(h, 0.1)
            color = belly if s < -0.45 else body
            if s > 0.55:
                color = tuple(int(v * 0.86) for v in body[:3]) + (255,)
            put(img, x, y, color)
        if species == 0 and 7 <= x <= 9 and int(c - h) < int(c):
            put(img, x, int(c - h) + 1, accent)
        for x0, x1 in KOI_PATCHES.get(species, []):
            if x0 <= x <= x1:
                for y in range(int(c - h), int(c) + (1 if species == 3 else 0)):
                    put(img, x, y, accent)
    polygon(img, [(11.0, yc + 1.5), (8.6, yc + 3.2 + 0.4 * math.sin(phase + 1)), (10.0, yc + 2.0)], fin)
    put(img, int(nose - 3.0), int(yc - 0.8 + offset(0.9)), EYE)
    if species == 2:
        put(img, int(nose - 3.0) + 1, int(yc - 1.6), WHITE)
    outline(img)
    return img


def make_fish():
    sheet = new(6 * FW, len(FISH) * FH)
    for s in range(len(FISH)):
        for c in range(6):
            sheet.paste(draw_fish(s, 2 * math.pi * c / 6), (c * FW, s * FH))
    sheet.save("assets/sprites/fish_sheet.png")
    print("fish sheet: %d species x 6 swim frames" % len(FISH))


if __name__ == "__main__":
    make_mouse()
    make_mound()
    make_birds()
    make_fish()
    print("wildlife art generated")
