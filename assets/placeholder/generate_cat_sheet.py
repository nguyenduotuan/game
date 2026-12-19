"""Generates the animated cat sprite sheet (assets/sprites/cat_sheet.png).

Run from the project root:  python3 assets/placeholder/generate_cat_sheet.py
Requires Pillow (development-time only). Original work, released under CC0.

Every frame is rendered from a "pose" (body, head, two-bone legs, tail) so
motion is smooth and new animations only need new poses. The sheet has one row
per animation; cells are CELL_W x CELL_H, the cat faces right and its paws
touch the bottom of the cell. Keep ANIMATIONS in sync with
scripts/player/cat_animator.gd (rows, frame counts, speeds).
"""
import math

from PIL import Image, ImageDraw

CELL_W, CELL_H = 32, 24
GROUND = 21.9  # paw centre; paws fill the last pixel row before the outline row

OUTLINE = (45, 28, 30, 255)
HALO = (164, 90, 48, 255)
FUR = (244, 162, 89, 255)
FUR_LIGHT = (255, 198, 130, 255)
FUR_SHADE = (214, 126, 60, 255)
STRIPE = (190, 98, 46, 255)
CREAM = (251, 232, 200, 255)
FAR_FUR = (192, 110, 56, 255)
FAR_STRIPE = (158, 84, 44, 255)
FAR_CREAM = (228, 196, 156, 255)
EAR_IN = (232, 130, 143, 255)
EYE = (116, 222, 120, 255)
PUPIL = (24, 30, 40, 255)
NOSE = (232, 110, 130, 255)


# ------------------------------------------------------------------ drawing

def put(img, x, y, color):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), color)


def seg(px, py, a, b):
    dx, dy = b[0] - a[0], b[1] - a[1]
    length2 = dx * dx + dy * dy
    t = 0.0 if length2 == 0 else max(0.0, min(1.0, ((px - a[0]) * dx + (py - a[1]) * dy) / length2))
    cx, cy = a[0] + dx * t, a[1] + dy * t
    return math.hypot(px - cx, py - cy), t, cy


def capsule(img, a, b, r1, r2, color):
    """Tapered capsule. `color` is a colour or fn(t, s): t along a->b, s = 1 on the upper edge."""
    pad = max(r1, r2) + 1
    for y in range(int(min(a[1], b[1]) - pad), int(max(a[1], b[1]) + pad) + 1):
        for x in range(int(min(a[0], b[0]) - pad), int(max(a[0], b[0]) + pad) + 1):
            d, t, cy = seg(x + 0.5, y + 0.5, a, b)
            r = r1 + (r2 - r1) * t
            if d <= r:
                put(img, x, y, color(t, (cy - (y + 0.5)) / r) if callable(color) else color)


def polygon(img, points, color):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(layer).polygon(points, fill=color)
    img.alpha_composite(layer)


def bezier(p0, p1, p2, p3, t):
    u = 1 - t
    return tuple(u**3 * p0[i] + 3 * u * u * t * p1[i] + 3 * u * t * t * p2[i] + t**3 * p3[i] for i in (0, 1))


# ------------------------------------------------------------------ poses

def lerp(a, b, t):
    if isinstance(a, dict):
        return {k: lerp(a[k], b[k], t) for k in a}
    if isinstance(a, (tuple, list)):
        return tuple(lerp(x, y, t) for x, y in zip(a, b))
    if isinstance(a, (int, float)):
        return a + (b - a) * t
    return a if t < 0.5 else b


def ease(t):
    return t * t * (3 - 2 * t)


def ik(hip, foot, bend, l1=3.9, l2=3.9):
    """Two-bone leg: returns (hip, middle joint, foot). bend=+1 bends the joint backwards."""
    dx, dy = foot[0] - hip[0], foot[1] - hip[1]
    d = min(max(math.hypot(dx, dy), 0.01), l1 + l2 - 0.05)
    ux, uy = dx / math.hypot(dx, dy or 0.001), dy / math.hypot(dx, dy or 0.001)
    a = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
    h = math.sqrt(max(l1 * l1 - a * a, 0))
    mid = (hip[0] + ux * a + bend * h * -uy, hip[1] + uy * a + bend * h * ux)
    return (hip, mid, (hip[0] + ux * d, hip[1] + uy * d))


def tail_points(base=(7.2, 12.6), p1=(3.2, 12.8), p2=(1.8, 8.5), p3=(4.2, 4.8)):
    return (base, p1, p2, p3)


def make_pose(H, S, head, feet, tail, eye="open", ear=(0.0, 0.0), hr=4.0, sr=4.5, headr=3.6, legs=None):
    hind_hip, front_hip = (H[0] - 0.7, H[1] + 2.0), (S[0] + 0.6, S[1] + 2.0)
    far_hind_hip, far_front_hip = (hind_hip[0] + 1.2, hind_hip[1]), (front_hip[0] - 1.2, front_hip[1])
    if legs is None:
        legs = {
            "fh": ik(far_hind_hip, feet["fh"], -1),
            "nh": ik(hind_hip, feet["nh"], -1),
            "ff": ik(far_front_hip, feet["ff"], 1),
            "nf": ik(front_hip, feet["nf"], 1),
        }
    return {"H": H, "S": S, "hr": hr, "sr": sr, "head": head, "headr": headr, "ear": ear,
            "legs": legs, "tail": tail, "eye": eye}


STAND_FEET = {"nh": (9.2, GROUND), "fh": (12.4, GROUND), "nf": (22.6, GROUND), "ff": (19.6, GROUND)}


def stand(dy=0.0, tail=None, eye="open", ear=(0.0, 0.0), head_dx=0.0, head_dy=0.0):
    return make_pose((10.5, 13.0 + dy), (21.0, 13.0 + dy), (26.5 + head_dx, 9.0 + dy + head_dy),
                     STAND_FEET, tail or tail_points(), eye, ear)


def sit(dy=0.0, tail_flick=0.0, eye="open", ear=(0.0, 0.0), head_dx=0.0):
    legs = {
        "fh": ((12.5, 18.5), (14.6, 20.6), (17.4, GROUND)),
        "nh": ((11.0, 18.5), (13.2, 20.8), (16.0, GROUND)),
        "ff": ((18.2, 14.2), (18.6, 18.2), (19.0, GROUND)),
        "nf": ((19.6, 14.2), (20.0, 18.2), (20.4, GROUND)),
    }
    tail = ((8.0, 19.8), (5.0, 22.0 - tail_flick * 0.5), (13.0, 23.0), (22.5, 21.2 - tail_flick))
    return make_pose((11.5, 17.6 + dy * 0.5), (17.0, 11.2 + dy), (19.8 + head_dx, 6.8 + dy), STAND_FEET,
                     tail, eye, ear, hr=4.8, sr=3.9, headr=3.5, legs=legs)


def crouch():
    feet = {"nh": (8.0, GROUND), "fh": (11.0, GROUND), "nf": (24.6, GROUND), "ff": (22.0, GROUND)}
    return make_pose((10.5, 17.0), (21.0, 16.4), (26.2, 12.6), feet, tail_points(p1=(3, 14.5), p2=(1.8, 11), p3=(3.2, 8.5)),
                     hr=4.2, sr=4.4)


def lay(dy=0.0, tail_flick=0.0, eye="closed", ear=(0.0, 0.0)):
    legs = {
        "fh": ((11.6, 19.6), (13.0, 21.4), (14.6, GROUND)),
        "nh": ((10.0, 19.6), (11.6, 21.4), (13.4, GROUND)),
        "ff": ((22.0, 20.2), (25.6, 21.2), (29.0, GROUND)),
        "nf": ((20.6, 20.2), (24.2, 21.4), (28.0, GROUND)),
    }
    tail = ((6.6, 19.4), (2.6, 19.6 - tail_flick), (2.4, 22.4), (9.5, 22.6 - tail_flick * 0.5))
    return make_pose((10.0, 18.6 + dy), (20.2, 18.4 + dy), (25.6, 18.2 + dy * 1.2), STAND_FEET, tail, eye, ear,
                     hr=4.1, sr=4.1, headr=3.5, legs=legs)


def walk_pose(phase, run):
    stance = 0.45 if run else 0.62
    amp = 4.4 if run else 3.0
    lift = 3.2 if run else 2.0
    bob = 1.0 if run else 0.55

    def foot(base_x, offset):
        u = (phase + offset) % 1.0
        if u < stance:
            return (base_x + amp - 2 * amp * (u / stance), GROUND)
        v = (u - stance) / (1 - stance)
        return (base_x - amp + 2 * amp * v, GROUND - lift * math.sin(math.pi * v))

    feet = {"nf": foot(22.6, 0.0), "fh": foot(12.4, 0.0), "ff": foot(19.6, 0.5), "nh": foot(9.2, 0.5)}
    dy = -bob * math.cos(4 * math.pi * (phase - 0.31)) + (0.4 if run else 0.0)
    sway = math.sin(2 * math.pi * phase)
    if run:
        tail = tail_points(p1=(3.4, 12.2), p2=(1.8, 10.4 + sway * 0.8), p3=(1.6, 8.0 + sway * 1.5))
        return make_pose((9.6, 13.6 + dy), (22.0, 12.6 + dy), (27.6, 9.4 + dy + 0.4 * sway), feet, tail,
                         ear=(0.9, 0.0), hr=3.9, sr=4.4)
    tail = tail_points(p1=(3.4, 12.6), p2=(1.7, 9.0 + sway * 0.8), p3=(3.4 + sway * 1.6, 5.2))
    return make_pose((10.3, 13.2 + dy), (21.2, 13.0 + dy), (26.6, 9.0 + dy + 0.3 * sway), feet, tail, ear=(0.3, 0.0))


def sprint_pose(phase):
    """Stretched, low gallop: longer strides, higher lift, tail streaming behind."""
    amp, lift, stance = 6.2, 4.2, 0.4

    def foot(base_x, offset):
        u = (phase + offset) % 1.0
        if u < stance:
            return (base_x + amp - 2 * amp * (u / stance), GROUND)
        v = (u - stance) / (1 - stance)
        return (base_x - amp + 2 * amp * v, GROUND - lift * math.sin(math.pi * v))

    feet = {"nf": foot(23.6, 0.0), "fh": foot(11.4, 0.0), "ff": foot(20.6, 0.5), "nh": foot(8.2, 0.5)}
    dy = -1.4 * math.cos(4 * math.pi * (phase - 0.31)) + 1.0
    sway = math.sin(2 * math.pi * phase)
    tail = tail_points(p1=(3.2, 13.6), p2=(1.8, 13.0 + sway * 0.6), p3=(0.9, 12.4 + sway * 1.2))
    return make_pose((9.0, 14.8 + dy), (22.6, 13.8 + dy), (28.6, 11.6 + dy + 0.4 * sway), feet, tail,
                     ear=(1.6, 0.0), hr=3.8, sr=4.3)


JUMP_UP = [
    make_pose((9.6, 14.2), (21.4, 11.6), (27.2, 7.2),
              {"nh": (5.2, 21.0), "fh": (8.4, 20.2), "nf": (28.4, 15.8), "ff": (25.8, 16.6)},
              tail_points(p1=(3.8, 13.6), p2=(2.2, 12.6), p3=(1.4, 10.4)), ear=(0.8, 0.0), hr=3.9, sr=4.2),
    make_pose((10.0, 13.4), (21.4, 11.0), (27.2, 6.6),
              {"nh": (10.8, 18.6), "fh": (13.2, 17.8), "nf": (27.2, 14.2), "ff": (24.6, 15.0)},
              tail_points(p1=(3.6, 12.8), p2=(2.0, 12.0), p3=(1.6, 9.6)), ear=(0.8, 0.0)),
    make_pose((10.5, 12.6), (21.0, 11.6), (26.8, 8.0),
              {"nh": (9.8, 17.6), "fh": (12.6, 17.0), "nf": (25.8, 15.8), "ff": (23.2, 16.4)},
              tail_points(p1=(3.2, 11.6), p2=(1.8, 9.2), p3=(3.0, 6.0)), ear=(0.4, 0.0)),
]


def fall_pose(i):
    flutter = math.sin(i * math.pi / 2)
    return make_pose((10.5, 12.6 + flutter * 0.3), (21.0, 12.8), (26.6, 9.6 + flutter * 0.3),
                     {"nh": (8.0, 19.2), "fh": (11.0, 19.8), "nf": (26.8, 19.8), "ff": (23.8, 19.0)},
                     tail_points(p1=(3.2, 11.2), p2=(1.7 + flutter * 0.6, 7.2), p3=(3.6 + flutter * 1.2, 3.6)),
                     ear=(1.2, 0.0))


def land_pose(i):
    if i < 2:
        k = 0.0 if i == 0 else 0.5
        a = make_pose((10.5, 17.2), (21.0, 16.6), (26.6, 12.2),
                      {"nh": (7.4, GROUND), "fh": (11.0, GROUND), "nf": (24.2, GROUND), "ff": (21.0, GROUND)},
                      tail_points(p1=(3.2, 14.0), p2=(1.8, 10.5), p3=(3.4, 7.5)), ear=(0.9, 0.0), hr=4.2, sr=4.4)
        return lerp(a, stand(dy=0.5), k)
    return stand(dy=0.4, tail=tail_points(p3=(3.8, 5.4)))


def idle_pose(i, n=12):
    phase = i / n
    breath = math.sin(2 * math.pi * phase)
    sw = math.sin(2 * math.pi * phase)
    tail = tail_points(p2=(1.8 + sw * 1.2, 8.5), p3=(4.2 + math.sin(2 * math.pi * phase + 0.9) * 1.8, 4.8 + sw * 0.4))
    eye = "blink" if i == 8 else "open"
    ear = (0.0, -0.9 if i in (3, 4) else 0.0)
    return stand(dy=0.35 * breath, tail=tail, eye=eye, ear=ear, head_dy=0.2 * breath)


def sit_idle_pose(i, n=8):
    breath = math.sin(2 * math.pi * i / n)
    flick = (1.6 if i in (2, 3) else 0.0)
    return sit(dy=0.3 * breath, tail_flick=flick, eye="blink" if i == 5 else "open",
               ear=(0.0, -0.9 if i == 4 else 0.0), head_dx=0.8 if i in (6, 7) else 0.0)


def lay_idle_pose(i, n=8):
    breath = math.sin(2 * math.pi * i / n)
    eye = "open" if i == 7 else ("half" if i == 6 else "closed")
    return lay(dy=0.3 * breath, tail_flick=1.4 if i in (4, 5) else 0.0, eye=eye,
               ear=(0.0, -0.9 if i == 3 else 0.0))


def attack_pose(i):
    """Wind-up, lunge, claw swipe, follow-through, recover. The near front paw does the swipe."""
    # (body shift, head, paw hip->mid->foot, tail lash, crouch)
    frames = [
        ((-1.0, 3.0), (22.8, 12.8), ((21.4, 15.2), (19.4, 13.4), (18.0, 11.2)), -2.0),
        ((0.4, 2.4), (23.4, 12.0), ((22.4, 15.0), (25.2, 12.6), (28.0, 9.8)), -1.0),
        ((0.8, 2.2), (23.6, 11.6), ((22.6, 14.6), (26.2, 11.0), (29.8, 7.6)), 0.6),
        ((0.6, 2.2), (23.8, 11.8), ((22.6, 14.8), (26.6, 13.0), (29.8, 12.0)), 1.4),
        ((0.3, 1.8), (24.6, 11.8), ((22.4, 15.2), (24.6, 14.4), (26.0, 14.0)), 0.6),
        ((0.0, 0.4), (26.2, 9.4), ((22.4, 15.2), (22.8, 17.0), (22.6, GROUND)), 0.0),
    ]
    shift, head, paw, lash = frames[i]
    crouch = shift[1]
    feet = {"nh": (8.4 - max(0.0, shift[0]) * 0.6, GROUND), "fh": (11.6, GROUND), "ff": (19.2, GROUND),
            "nf": (22.6, GROUND)}
    tail = tail_points(p1=(3.0, 12.6 + crouch * 0.4), p2=(1.2, 9.6 + lash * 0.5), p3=(2.6 + lash, 6.2 - lash * 0.4))
    pose = make_pose((10.2 + shift[0] * 0.6, 13.0 + crouch), (21.0 + shift[0], 13.0 + crouch * 0.7), head, feet, tail,
                     "open", (1.2, 0.0) if i in (1, 2, 3) else (0.2, 0.0))
    pose["legs"]["nf"] = paw
    return pose


SHAKE_AMPS = [1.8, -1.8, 1.6, -1.6, 1.2, -1.2, 0.8, -0.8, 0.3, 0.0]


def shake_pose(i):
    """Standing with body, head and tail whipping side to side; eyes squeezed shut."""
    a = SHAKE_AMPS[i]
    tail = tail_points(p2=(1.8 - a * 0.5, 8.8), p3=(4.2 - a * 0.9, 5.2))
    return make_pose((10.5 - a * 0.6, 13.4), (21.0 + a * 0.6, 13.4), (26.5 + a * 1.3, 9.4),
                     STAND_FEET, tail, "closed", (1.1, 0.0))


def transition(a, b, steps, start=0.0):
    return [lerp(a, b, ease(start + (1 - start) * (i + 1) / steps)) for i in range(steps)]


def lay_down_frames():
    s, c, l = stand(), crouch(), lay(eye="half")
    keys = [0.4, 0.8, 1.2, 1.6, 2.0]
    return [lerp(s, c, ease(k)) if k <= 1 else lerp(c, l, ease(k - 1)) for k in keys]


# name: (row, fps, loops, frames)
ANIMATIONS = {
    "idle": (6.0, True, [idle_pose(i) for i in range(12)]),
    "walk": (11.0, True, [walk_pose(i / 8, False) for i in range(8)]),
    "run": (16.0, True, [walk_pose(i / 8, True) for i in range(8)]),
    "jump_up": (6.5, False, JUMP_UP),
    "fall": (9.0, True, [fall_pose(i) for i in range(4)]),
    "land": (14.0, False, [land_pose(i) for i in range(3)]),
    "sit_down": (9.0, False, transition(stand(), sit(), 4, 0.15)),
    "sit_idle": (5.0, True, [sit_idle_pose(i) for i in range(8)]),
    "lay_down": (8.0, False, lay_down_frames()),
    "lay_idle": (3.0, True, [lay_idle_pose(i) for i in range(8)]),
    "shake": (16.0, False, [shake_pose(i) for i in range(10)]),
    "attack": (18.0, False, [attack_pose(i) for i in range(6)]),
    "sprint": (22.0, True, [sprint_pose(i / 8) for i in range(8)]),
}


# ------------------------------------------------------------------ rendering

def body_color(t, s):
    if s < -0.55 and t > 0.45:
        return CREAM
    if s < -0.3:
        return FUR_SHADE
    if s > 0.1 and int(t * 11) % 3 == 0:
        return STRIPE
    return FUR


def leg_parts(img, leg, hind, near):
    hip, mid, paw = leg
    fur, cream, stripe = (FUR, CREAM, STRIPE) if near else (FAR_FUR, FAR_CREAM, FAR_STRIPE)
    upper_r = (2.4, 1.6) if hind else (1.7, 1.4)
    for grow, halo in ((0.0, near), (None, False)):
        if grow is None:
            capsule(img, hip, mid, upper_r[0], upper_r[1], fur)
            capsule(img, mid, paw, 1.4, 1.2, lambda t, s: cream if t > 0.62 else fur)
        elif halo:
            capsule(img, hip, mid, upper_r[0] + 0.9, upper_r[1] + 0.9, HALO)
            capsule(img, mid, paw, 2.2, 2.0, HALO)


def draw_tail(img, tail, radius=1.5):
    points = [bezier(*tail, i / 14) for i in range(15)]
    for i in range(14):
        t = i / 14
        r1, r2 = radius - 0.5 * t, radius - 0.5 * (i + 1) / 14

        def tail_color(_t, _s, i=i):
            if i >= 12:
                return STRIPE
            return FUR_SHADE if i % 4 == 2 else FUR

        capsule(img, points[i], points[i + 1], r1, r2, tail_color)


def draw_head(img, pose):
    hx, hy = pose["head"]
    r = pose["headr"]
    tilt, flick = pose["ear"]
    far_tip = (hx + 1.9 + tilt * 0.4, hy - 6.2 + flick * 0.3)
    polygon(img, [(hx + 0.2, hy - 3.2), far_tip, (hx + 3.1, hy - 1.8)], FAR_FUR)
    capsule(img, pose["S"], (hx, hy), pose["sr"] - 1.0, r - 0.4, FUR)  # neck
    capsule(img, (hx, hy), (hx, hy), r + 0.9, r + 0.9, HALO)
    capsule(img, (hx, hy), (hx, hy), r, r, lambda t, s: FUR_SHADE if s < -0.6 else FUR)
    near_tip = (hx - 1.5 - tilt, hy - 6.4 + flick)
    polygon(img, [(hx - 3.0, hy - 2.0), near_tip, (hx - 0.1, hy - 3.2)], FUR)
    polygon(img, [(hx - 2.0, hy - 2.6), (near_tip[0] + 0.1, near_tip[1] + 1.6), (hx - 0.8, hy - 3.0)], EAR_IN)
    capsule(img, (hx + 1.6, hy + 1.2), (hx + 3.0, hy + 1.2), 1.3, 1.2, CREAM)  # muzzle
    put(img, int(hx + 3.9), int(hy + 0.9), NOSE)
    for dx in (-1.4, -0.4):  # forehead stripes
        put(img, int(hx + dx), int(hy - 2.4), STRIPE)
    ex, ey = int(hx + 1.2), int(hy - 1.0)
    eye = pose["eye"]
    if eye == "open":
        put(img, ex, ey, EYE)
        put(img, ex, ey + 1, PUPIL)
        put(img, ex + 1, ey + 1, PUPIL)
    elif eye == "blink":
        put(img, ex, ey + 1, PUPIL)
        put(img, ex + 1, ey + 1, PUPIL)
    else:  # closed / half
        put(img, ex, ey + 1, PUPIL)
        put(img, ex + 1, ey + 1, PUPIL)
        if eye == "half":
            put(img, ex, ey, FUR_SHADE)


def rim_light(img):
    src = img.copy()
    for y in range(1, img.height):
        for x in range(img.width):
            if src.getpixel((x, y)) == FUR and src.getpixel((x, y - 1))[3] == 0:
                img.putpixel((x, y), FUR_LIGHT)


def outline(img):
    src = img.copy()
    for y in range(img.height):
        for x in range(img.width):
            if src.getpixel((x, y))[3] != 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < img.width and 0 <= ny < img.height and src.getpixel((nx, ny))[3] != 0:
                    img.putpixel((x, y), OUTLINE)
                    break


def render(pose):
    img = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    draw_tail(img, pose["tail"])
    leg_parts(img, pose["legs"]["fh"], True, False)
    leg_parts(img, pose["legs"]["ff"], False, False)
    capsule(img, pose["H"], pose["S"], pose["hr"], pose["sr"], body_color)
    leg_parts(img, pose["legs"]["nh"], True, True)
    draw_head(img, pose)
    leg_parts(img, pose["legs"]["nf"], False, True)
    rim_light(img)
    outline(img)
    return img


# Per-race palettes (placeholder art). Tabby is the base palette above and keeps cat_sheet.png.
RACE_PALETTES = {
    "maine_coon": dict(
        FUR=(150, 108, 72, 255), FUR_LIGHT=(190, 148, 102, 255), FUR_SHADE=(112, 78, 52, 255),
        STRIPE=(68, 46, 34, 255), CREAM=(228, 202, 162, 255), FAR_FUR=(112, 78, 52, 255),
        FAR_STRIPE=(52, 36, 30, 255), FAR_CREAM=(190, 166, 130, 255), HALO=(96, 62, 40, 255),
        EYE=(236, 196, 72, 255)),
    "siamese": dict(
        FUR=(234, 216, 186, 255), FUR_LIGHT=(250, 238, 214, 255), FUR_SHADE=(198, 176, 148, 255),
        STRIPE=(84, 58, 50, 255), CREAM=(248, 238, 218, 255), FAR_FUR=(190, 170, 140, 255),
        FAR_STRIPE=(60, 42, 40, 255), FAR_CREAM=(216, 200, 172, 255), HALO=(150, 124, 100, 255),
        EYE=(112, 176, 244, 255), EAR_IN=(210, 132, 132, 255)),
    "bengal": dict(
        FUR=(226, 164, 62, 255), FUR_LIGHT=(248, 204, 112, 255), FUR_SHADE=(186, 122, 42, 255),
        STRIPE=(66, 40, 26, 255), CREAM=(252, 232, 192, 255), FAR_FUR=(172, 110, 40, 255),
        FAR_STRIPE=(52, 32, 24, 255), FAR_CREAM=(224, 198, 150, 255), HALO=(140, 86, 34, 255),
        EYE=(104, 204, 124, 255)),
    "russian_blue": dict(
        FUR=(126, 142, 168, 255), FUR_LIGHT=(172, 188, 210, 255), FUR_SHADE=(94, 108, 136, 255),
        STRIPE=(78, 90, 116, 255), CREAM=(152, 166, 188, 255), FAR_FUR=(92, 104, 130, 255),
        FAR_STRIPE=(70, 80, 104, 255), FAR_CREAM=(128, 140, 164, 255), HALO=(70, 82, 110, 255),
        EYE=(122, 232, 132, 255), EAR_IN=(190, 140, 162, 255)),
}
BASE_PALETTE = {name: globals()[name] for name in RACE_PALETTES["maine_coon"]}


def render_sheet():
    columns = max(len(frames) for _, _, frames in ANIMATIONS.values())
    sheet = Image.new("RGBA", (columns * CELL_W, len(ANIMATIONS) * CELL_H), (0, 0, 0, 0))
    for row, (name, (fps, loops, frames)) in enumerate(ANIMATIONS.items()):
        for col, pose in enumerate(frames):
            sheet.paste(render(pose), (col * CELL_W, row * CELL_H))
    return sheet


def main():
    columns = max(len(frames) for _, _, frames in ANIMATIONS.values())
    for row, (name, (fps, loops, frames)) in enumerate(ANIMATIONS.items()):
        print(f"row {row}: {name:9s} frames={len(frames):2d} fps={fps:5.1f} loop={loops}")
    render_sheet().save("assets/sprites/cat_sheet.png")
    for race, palette in RACE_PALETTES.items():
        globals().update(palette)
        render_sheet().save(f"assets/sprites/cat_sheet_{race}.png")
        globals().update(BASE_PALETTE)


if __name__ == "__main__":
    main()
