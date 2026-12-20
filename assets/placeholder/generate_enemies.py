"""Generates the enemy sprite sheets of the Infinite modes.

Run from the project root:  python3 assets/placeholder/generate_enemies.py
Requires Pillow (development-time only). Original work, released under CC0.
Reuses the drawing helpers of generate_cat_sheet.py so the enemies match the cat.

Wave-mode enemies: slime (grunt), thornfox (runner), golem (brute).
Forest spirits (party mode): spirit_0 .. spirit_3 and spirit_boss.

Every sheet has the same three rows, 6 columns wide, and every sprite faces right:
  row 0 idle (4 frames), row 1 walk (6), row 2 attack (5: wind-up, wind-up, strike, recover, settle).
The animation tables (frame counts, speeds) and cell sizes must stay in sync with
scripts/combat/enemy_sprite.gd. Ground enemies are anchored at the bottom row of their cell
(outline included); spirits are centred, with the feet or tail near the bottom.
"""
import math
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generate_cat_sheet import capsule, polygon, put  # noqa: E402

OUT = (34, 22, 30, 255)
WHITE = (244, 248, 244, 255)
PUPIL = (28, 22, 34, 255)
RED_EYE = (255, 84, 64, 255)
COLUMNS = 6


def new(w, h):
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3)) + (255,)


def outline(img, color=OUT):
    """A one-pixel outline around everything drawn (4-neighbourhood)."""
    src = img.copy()
    for y in range(img.height):
        for x in range(img.width):
            if src.getpixel((x, y))[3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < img.width and 0 <= ny < img.height and src.getpixel((nx, ny))[3]:
                    img.putpixel((x, y), color)
                    break


def disc(img, cx, cy, rx, ry, color):
    """Filled ellipse; `color` is a colour or fn(nx, ny) with -1..1 coordinates inside."""
    for y in range(int(cy - ry - 1), int(cy + ry + 2)):
        for x in range(int(cx - rx - 1), int(cx + rx + 2)):
            nx, ny = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
            if nx * nx + ny * ny <= 1.0:
                put(img, x, y, color(nx, ny) if callable(color) else color)


def eye(img, x, y, blink=False, angry=False, red=False, size=2):
    """A white eye with the pupil on its front (right) side; `angry` adds a slanted brow."""
    if blink:
        for i in range(size):
            put(img, x + i, y + 1, OUT)
        return
    for i in range(size):
        for j in range(size + 1):
            put(img, x + i, y + j, RED_EYE if red else WHITE)
    put(img, x + size - 1, y + size, PUPIL)
    if size > 1:
        put(img, x + size - 1, y + size - 1, PUPIL)
    if angry:
        put(img, x - 1, y - 1, OUT)
        put(img, x, y - 1, OUT)
        put(img, x + 1, y, OUT)


# ------------------------------------------------------------------ slime (grunt)
SW, SH = 18, 15
S_BASE, S_LIGHT, S_SHADE, S_DEEP = (212, 84, 96, 255), (250, 150, 150, 255), (166, 56, 80, 255), (120, 40, 70, 255)
S_LEAF, S_LEAF_DARK = (112, 214, 96, 255), (60, 140, 76, 255)


def draw_slime(w=12.0, h=9.0, lean=0.0, shift=0.0, lift=0.0, mouth=0, blink=False, angry=False, sway=0.0):
    img = new(SW, SH)
    bottom = SH - 2 - lift
    top = bottom - h
    cx = SW / 2 - 0.5 + shift
    for y in range(int(top) - 1, SH):
        ny = (y + 0.5 - top) / h
        if ny < 0 or ny > 1 or y + 0.5 > bottom:
            continue
        half = (w / 2) * math.sqrt(max(0.0, 1 - (1 - ny) ** 2)) ** 0.85
        off = lean * (1 - ny)
        for x in range(SW):
            dx = x + 0.5 - (cx + off)
            if abs(dx) > half:
                continue
            edge = abs(dx) / max(half, 0.01)
            if ny < 0.3 and dx < 0.2 and edge < 0.75:
                c = S_LIGHT
            elif ny > 0.78 or edge > 0.86:
                c = S_SHADE if ny < 0.92 else S_DEEP
            else:
                c = S_BASE
            put(img, x, y, c)
    mid_y = int(top + h * 0.45)
    ex = int(round(cx + lean * 0.5)) - 3
    eye(img, ex + 1, mid_y, blink, angry)
    eye(img, ex + 5, mid_y, blink, angry)
    if mouth:
        for dx in range(mouth + 1):
            put(img, ex + 3 + dx - mouth // 2, mid_y + 4, OUT)
            put(img, ex + 3 + dx - mouth // 2, mid_y + 5, (255, 220, 220, 255)) if dx in (0, mouth) else None
    put(img, int(cx - w * 0.28), int(top + h * 0.35), S_LIGHT)
    put(img, int(cx + w * 0.3), int(top + h * 0.72), S_LIGHT)
    # a leaf sprout on top: it sways and shows the squash
    sx, sy = int(round(cx + lean)), int(top)
    put(img, sx, sy, S_LEAF_DARK)
    put(img, sx, sy - 1, S_LEAF_DARK)
    put(img, sx + int(sway), sy - 2, S_LEAF)
    put(img, sx + 1 + int(sway), sy - 3, S_LEAF)
    put(img, sx - 1 + int(sway), sy - 2, S_LEAF)
    outline(img)
    return img


def slime_frames():
    idle = [draw_slime(12, 9 + d, blink=(i == 3), sway=s) for i, (d, s) in enumerate(((0, 0), (0.6, 0), (1.0, 1), (0.5, 0)))]
    hops = [  # squash, push off, air, air, land, settle
        dict(w=13.5, h=7.0), dict(w=10.0, h=11.0, lift=2.0, lean=0.5), dict(w=10.5, h=10.5, lift=4.0, lean=1.0),
        dict(w=11.0, h=10.0, lift=3.0, lean=0.5), dict(w=13.5, h=7.0, lean=-0.5), dict(w=12.5, h=8.0),
    ]
    walk = [draw_slime(sway=1 if i in (1, 2) else 0, **kw) for i, kw in enumerate(hops)]
    attack = [
        draw_slime(13.5, 7.0, lean=-1.5, shift=-1.0, angry=True),              # wind-up: sinks back
        draw_slime(14.0, 6.5, lean=-2.0, shift=-1.5, angry=True),              # coils
        draw_slime(11.0, 10.0, lean=2.5, shift=1.5, lift=2.0, mouth=3, angry=True),  # strike: lunges forward
        draw_slime(12.5, 8.0, lean=1.5, shift=1.0, angry=True),                # recover
        draw_slime(12.0, 9.0),
    ]
    return idle, walk, attack


# ------------------------------------------------------------------ thornfox (runner)
FW, FH = 28, 15
F_BASE, F_LIGHT, F_SHADE = (222, 168, 64, 255), (252, 222, 130, 255), (170, 110, 48, 255)
F_BELLY, F_THORN, F_FAR = (248, 232, 190, 255), (112, 66, 52, 255), (150, 98, 46, 255)


def fox_pose(phase=None, dy=0.0, head_dx=0.0, head_dy=0.0, stretch=0.0, jaw=0, crouch=0.0, blink=False, angry=False,
             tail_lift=0.0, lift=0.0):
    return dict(phase=phase, dy=dy, head_dx=head_dx, head_dy=head_dy, stretch=stretch, jaw=jaw, crouch=crouch,
                blink=blink, angry=angry, tail_lift=tail_lift, lift=lift)


def draw_fox(p):
    img = new(FW, FH)
    g = FH - 2.5 - p["lift"]  # paw centre
    by = g - 5.2 + p["dy"] + p["crouch"]
    rear = (9.0 - p["stretch"], by)
    front = (16.5 + p["stretch"], by - 0.3)

    def paw(hip, offset, up=0.0):
        return (hip[0] + offset, g - up)

    ph = p["phase"]
    if ph is None:
        gait = [(0.0, 0.0)] * 4
    else:
        a = math.sin(ph * math.tau)
        b = math.sin(ph * math.tau + math.pi)
        gait = [(a * 3.2, max(0.0, math.cos(ph * math.tau)) * 1.8), (b * 3.2, max(0.0, -math.cos(ph * math.tau)) * 1.8),
                (b * 3.0, max(0.0, -math.cos(ph * math.tau)) * 1.6), (a * 3.0, max(0.0, math.cos(ph * math.tau)) * 1.6)]
    hind_near, hind_far, fore_near, fore_far = gait
    # far legs, tail, body, near legs, head: back to front
    capsule(img, (rear[0] + 0.5, by + 1.6), paw(rear, 0.5 + hind_far[0], hind_far[1]), 1.1, 0.8, F_FAR)
    capsule(img, (front[0] - 0.5, by + 1.6), paw(front, 0.2 + fore_far[0], fore_far[1]), 1.1, 0.8, F_FAR)
    tail_base = (rear[0] - 2.4, by - 0.8)
    tip = (rear[0] - 6.0, by - 4.5 - p["tail_lift"])
    capsule(img, tail_base, tip, 1.5, 0.9, lambda t, s: F_THORN if t > 0.75 else F_BASE)
    capsule(img, rear, front, 3.1, 2.6, lambda t, s: F_BELLY if s < -0.5 else F_LIGHT if s > 0.65 else F_BASE)
    for i, t in enumerate((0.0, 0.33, 0.66)):  # thorns along the back
        x = rear[0] + (front[0] - rear[0]) * t
        y = by - 2.6 - (0.0 if i != 1 else 0.6)
        polygon(img, [(x - 1.0, y + 1.0), (x - (i == 0) * 0.8, y - 3.2), (x + 1.0, y + 1.0)], F_THORN)
    capsule(img, (rear[0] + 0.2, by + 1.6), paw(rear, 0.0 + hind_near[0], hind_near[1]), 1.3, 0.9, F_SHADE)
    capsule(img, (front[0] - 0.2, by + 1.6), paw(front, 0.5 + fore_near[0], fore_near[1]), 1.3, 0.9, F_SHADE)
    hx, hy = front[0] + 3.0 + p["head_dx"], by - 2.2 + p["head_dy"]
    capsule(img, (front[0] + 0.5, by - 0.6), (hx, hy), 2.4, 2.5, lambda t, s: F_LIGHT if s > 0.7 else F_BASE)
    snout_y = hy + 0.8
    capsule(img, (hx + 0.5, snout_y), (hx + 4.0, snout_y + 0.6), 1.6, 0.9, F_BELLY)
    if p["jaw"]:
        capsule(img, (hx + 0.8, snout_y + 1.4), (hx + 3.0, snout_y + 1.4 + p["jaw"]), 0.8, 0.6, F_SHADE)
        put(img, int(hx + 2.6), int(snout_y + 1.5), (255, 255, 255, 255))
    polygon(img, [(hx - 1.4, hy - 1.4), (hx - 1.2, hy - 5.2), (hx + 0.8, hy - 2.0)], F_SHADE)  # ears
    polygon(img, [(hx + 0.4, hy - 1.8), (hx + 1.8, hy - 5.4), (hx + 2.4, hy - 1.4)], F_BASE)
    put(img, int(hx + 1.6), int(hy - 3.4), (240, 140, 140, 255))
    put(img, int(hx + 4.4), int(snout_y + 0.3), PUPIL)  # nose
    ex, ey = int(hx + 1.2), int(hy - 0.8)
    if p["blink"]:
        put(img, ex, ey + 1, OUT)
        put(img, ex + 1, ey + 1, OUT)
    else:
        put(img, ex, ey, RED_EYE if p["angry"] else PUPIL)
        put(img, ex + 1, ey, WHITE if not p["angry"] else RED_EYE)
        if p["angry"]:
            put(img, ex - 1, ey - 1, OUT)
            put(img, ex, ey - 1, OUT)
    outline(img)
    return img


def fox_frames():
    idle = [draw_fox(fox_pose(dy=d, head_dy=h, blink=(i == 3), tail_lift=t))
            for i, (d, h, t) in enumerate(((0.0, 0.0, 0.0), (0.2, 0.2, 0.6), (0.4, 0.3, 1.2), (0.2, 0.1, 0.6)))]
    walk = [draw_fox(fox_pose(phase=i / 6, dy=-abs(math.sin(i / 6 * math.tau)) * 0.7, tail_lift=math.sin(i / 6 * math.tau) * 0.8,
                              head_dy=math.sin(i / 6 * math.tau) * 0.3)) for i in range(6)]
    attack = [
        draw_fox(fox_pose(crouch=1.8, stretch=-1.0, head_dx=-1.6, head_dy=0.8, angry=True, tail_lift=2.0)),
        draw_fox(fox_pose(crouch=2.4, stretch=-1.4, head_dx=-2.0, head_dy=1.0, angry=True, tail_lift=2.6)),
        draw_fox(fox_pose(phase=0.0, stretch=1.8, head_dx=1.2, head_dy=-0.3, jaw=2, angry=True, lift=2.5, dy=-0.5)),
        draw_fox(fox_pose(stretch=0.8, head_dx=0.6, jaw=1, angry=True, lift=0.5)),
        draw_fox(fox_pose(crouch=0.6, angry=True)),
    ]
    return idle, walk, attack


# ------------------------------------------------------------------ golem (brute)
GW, GH = 40, 32
OX = 4.0  # horizontal padding so the arms can swing forward inside the cell
G_BARK, G_LIGHT, G_SHADE, G_DEEP = (132, 98, 82, 255), (186, 146, 112, 255), (88, 62, 62, 255), (54, 38, 48, 255)
G_MOSS, G_MOSS_LIGHT = (84, 150, 74, 255), (140, 206, 104, 255)
G_CRYSTAL, G_CRYSTAL_LIGHT = (150, 98, 214, 255), (214, 170, 255, 255)


def bark(t, s):
    return G_LIGHT if s > 0.6 else G_DEEP if s < -0.7 else G_SHADE if s < -0.2 else G_BARK


def draw_golem(step=None, bob=0.0, lean=0.0, arm_l=(0.0, 0.0), arm_r=(0.0, 0.0), glow=False, mouth=False, squash=0.0, dust=0):
    """Arms are given as hand offsets from their resting position, (dx, dy); `lean` shifts the upper body."""
    img = new(GW, GH)
    g = GH - 2.5
    hip_y = g - 8.0 + squash
    # legs
    for side, hip_x in ((0, 11.0 + OX), (1, 20.0 + OX)):
        up = 0.0
        sh = 0.0
        if step is not None:
            sh = math.sin(step * math.tau + side * math.pi) * 2.2
            up = max(0.0, math.cos(step * math.tau + side * math.pi)) * 1.8
        capsule(img, (hip_x + sh * 0.3, hip_y), (hip_x + sh, g - up), 3.2, 3.6, lambda t, s: G_SHADE if s < 0 else G_BARK)
        capsule(img, (hip_x + sh - 1.0, g - up - 0.6), (hip_x + sh + 1.4, g - up - 0.6), 2.0, 2.0, G_DEEP)  # foot
    tx, ty = 15.5 + OX + lean, hip_y - 4.5 + bob + squash
    # back crystals
    for dx, hgt in ((-6.0, 6.0), (-3.0, 8.0)):
        polygon(img, [(tx + dx - 1.8, ty - 2.0), (tx + dx + 0.2, ty - hgt - 3.0), (tx + dx + 1.8, ty - 2.0)], G_CRYSTAL)
        put(img, int(tx + dx), int(ty - hgt), G_CRYSTAL_LIGHT)
    # far arm, torso, near arm
    far_sh = (tx - 5.5, ty - 3.5)
    near_sh = (tx + 6.0, ty - 3.5)
    capsule(img, far_sh, (far_sh[0] - 3.0 + arm_l[0], far_sh[1] + 8.0 + arm_l[1]), 2.6, 3.2, lambda t, s: G_SHADE)
    capsule(img, (tx, ty + 2.5), (tx, ty - 1.5), 7.0, 6.4, bark)
    for (x, y) in ((tx - 3, ty + 2), (tx + 2, ty + 4), (tx - 1, ty - 1)):  # bark cracks
        put(img, int(x), int(y), G_DEEP)
        put(img, int(x), int(y) + 1, G_DEEP)
    rune = G_CRYSTAL_LIGHT if glow else G_CRYSTAL
    for dy in (0, 1):
        put(img, int(tx + 1), int(ty + 2 + dy), rune)
    put(img, int(tx), int(ty + 3), rune)
    put(img, int(tx + 2), int(ty + 3), rune)
    # head
    hx, hy = tx + 2.0, ty - 9.0
    capsule(img, (hx, hy), (hx + 0.5, hy + 0.5), 4.2, 3.8, lambda tt, s: G_LIGHT if s > 0.3 else G_BARK)
    capsule(img, (hx - 1.0, hy + 3.0), (hx + 1.5, hy + 3.0), 2.4, 2.4, G_DEEP)  # neck shadow
    ex = int(hx + 0.5)
    for dx in (0, 3):
        put(img, ex + dx, int(hy - 0.5), G_CRYSTAL_LIGHT if glow else G_CRYSTAL)
        put(img, ex + dx + 1, int(hy - 0.5), G_CRYSTAL_LIGHT)
        put(img, ex + dx, int(hy - 1.5), G_DEEP)
    if mouth:
        for dx in range(5):
            put(img, ex - 1 + dx, int(hy + 2.0), G_DEEP)
    # moss on the shoulders
    for (x, y, r) in ((tx - 4.5, ty - 6.0, 2.6), (tx + 5.0, ty - 5.5, 2.2)):
        disc(img, x, y, r, r * 0.8, lambda nx, ny: G_MOSS_LIGHT if ny < -0.3 else G_MOSS)
    fx, fy = near_sh[0] + 2.5 + arm_r[0], near_sh[1] + 8.0 + arm_r[1]
    capsule(img, near_sh, (fx, fy), 3.4, 4.3, G_DEEP)  # a dark rim keeps the arm apart from the torso
    capsule(img, near_sh, (fx, fy), 2.6, 3.4, bark)
    capsule(img, (fx, fy), (fx + 0.5, fy + 1.0), 3.4, 3.6, lambda t, s: G_LIGHT if s > 0.5 else G_BARK)  # fist
    for i in range(dust):
        put(img, int(fx + 3 + i * 2), int(g) - (i % 2), (206, 190, 170, 255))
        put(img, int(fx - 3 - i * 2), int(g) - (i % 2), (206, 190, 170, 255))
    outline(img)
    return img


def golem_frames():
    idle = [draw_golem(bob=b, arm_l=(0, a), arm_r=(0, a), glow=(i == 2)) for i, (b, a) in enumerate(((0, 0), (-0.4, 0.3), (-0.8, 0.6), (-0.4, 0.3)))]
    walk = [draw_golem(step=i / 6, bob=-abs(math.sin(i / 6 * math.tau)) * 1.0, lean=math.sin(i / 6 * math.tau) * 0.5,
                       arm_l=(math.sin(i / 6 * math.tau) * 2.2, 0.0), arm_r=(-math.sin(i / 6 * math.tau) * 2.2, 0.0)) for i in range(6)]
    attack = [
        draw_golem(lean=-1.0, arm_l=(2.0, -9.0), arm_r=(-1.5, -13.0), glow=True, squash=-0.5),
        draw_golem(lean=-1.8, arm_l=(3.0, -12.0), arm_r=(-2.5, -16.0), glow=True, mouth=True, squash=0.5),
        draw_golem(lean=3.0, arm_l=(5.0, 3.0), arm_r=(6.0, 4.0), glow=True, mouth=True, squash=1.5, dust=2),
        draw_golem(lean=2.0, arm_l=(4.0, 2.0), arm_r=(4.5, 3.0), glow=True, squash=1.0, dust=3),
        draw_golem(lean=0.5, arm_l=(1.0, 0.0), arm_r=(1.0, 0.0)),
    ]
    return idle, walk, attack


# ------------------------------------------------------------------ forest spirits
GLOW = (236, 255, 248, 255)
VOID = (14, 26, 34, 255)
BONE = (246, 236, 210, 255)
BONE_SHADE = (200, 184, 152, 255)
CLAW = (255, 255, 255, 255)
# name, cell, base, light, dark, kind
SPIRITS = [
    ("spirit_0", (30, 32), (92, 190, 178, 255), (170, 240, 226, 255), (44, 112, 120, 255), "hollow"),
    ("spirit_1", (34, 30), (160, 126, 214, 255), (226, 204, 255, 255), (96, 70, 160, 255), "moth"),
    ("spirit_2", (30, 32), (122, 176, 84, 255), (200, 236, 140, 255), (64, 110, 64, 255), "bulb"),
    ("spirit_3", (30, 34), (244, 150, 82, 255), (255, 224, 140, 255), (200, 80, 56, 255), "ember"),
    ("spirit_boss", (60, 72), (222, 172, 84, 255), (255, 236, 168, 255), (152, 100, 52, 255), "boss"),
]


def aura_under(img, cx, cy, rx, ry, color):
    """A faint glow under the (already outlined) sprite, so the outline does not ring it."""
    layer = new(*img.size)
    disc(layer, cx, cy, rx, ry, lambda nx, ny: (color[0], color[1], color[2], int(46 * (1 - nx * nx - ny * ny) + 10)))
    layer.alpha_composite(img)
    return layer


def glow_eye(img, x, y, k, red):
    col = RED_EYE if red else GLOW
    for dx in range(2 if k > 1 else 1):
        for dy in range(2 if k > 1 else 2):
            put(img, x + dx, y + dy, col)
    put(img, x, y - 1, (col[0], col[1], col[2], 255)) if k <= 1 else None


def draw_hollow(cell, colors, boss=False, t=0.0, bob=0.0, lean=0.0, stretch=0.0, foot=None, arms=0.0, red=False, blink=False, **_):
    """A cloaked, hooded spirit with glowing eyes; the boss is the same figure, bigger, with a mask and antlers."""
    base, light, dark = colors
    k = 1.75 if boss else 1.0
    w, h = cell
    img = new(w, h)
    cx = w / 2 - 1.0
    hem = h - 4 * k + (1 if boss else 0)
    head_y = 10 * k + (8 if boss else 0) + bob - stretch
    shoulder_y = head_y + 5.0 * k
    # far arm behind the cloak
    far = (cx - 4 * k + lean * 0.4, shoulder_y + 1)
    capsule(img, far, (far[0] - 2.0 * k - arms * 2, far[1] + 7 * k - arms * 3), 1.8 * k, 1.3 * k, dark)
    # cloak with a ragged hem that sways with t
    n = 6
    left, right = cx - 8.5 * k, cx + 8.5 * k
    hem_pts = []
    for i in range(n + 1):
        x = left + (right - left) * i / n
        y = hem - (2.6 * k if i % 2 else 0.0) + math.sin(t * math.tau + i * 1.3) * 0.9
        hem_pts.append((x + math.sin(t * math.tau + i) * 0.8, y))
    top_l, top_r = (cx - 4.2 * k + lean * 0.5, shoulder_y), (cx + 4.2 * k + lean * 0.5, shoulder_y)
    polygon(img, [top_l, top_r] + list(reversed(hem_pts)), dark)
    polygon(img, [(top_l[0] + 1, top_l[1] + 1), (top_r[0] - 1, top_r[1] + 1)] + [(x * 0.92 + cx * 0.08, y - 1) for x, y in reversed(hem_pts)], base)
    capsule(img, (cx - 2.5 * k + lean * 0.4, shoulder_y + 2), (cx - 4.5 * k, hem - 3 * k), 1.0 * k, 1.4 * k, light)  # lit fold
    if boss:  # a mossy mantle over the shoulders and a glowing core in the chest
        disc(img, cx + lean * 0.5 - 4 * k, shoulder_y + 0.5, 4.5 * k, 2.6 * k, lambda nx, ny: (150, 210, 108, 255) if ny < 0 else (88, 150, 74, 255))
        disc(img, cx + lean * 0.5 + 4 * k, shoulder_y + 0.5, 4.5 * k, 2.6 * k, lambda nx, ny: (150, 210, 108, 255) if ny < 0 else (88, 150, 74, 255))
        disc(img, cx + lean * 0.3, shoulder_y + 9 * k, 2.6 * k, 2.6 * k, lambda nx, ny: (255, 250, 214, 255) if nx * nx + ny * ny < 0.35 else (255, 214, 96, 255))
    # little feet for walkers
    if foot is not None:
        for side in (0, 1):
            ph = foot + side * 0.5
            lift = max(0.0, math.sin(ph * math.tau)) * 2.2
            fx = cx + (-3.0 + side * 6.0) + math.cos(ph * math.tau) * 1.5
            capsule(img, (fx, hem - 1), (fx + 1.2, hem + 2.5 - lift), 1.5, 1.6, light)
    # hood: round with a drooping tip
    hx = cx + lean
    tip = (hx - 8 * k, head_y - 5 * k + math.sin(t * math.tau) * 1.2)
    polygon(img, [(hx - 4 * k, head_y - 2 * k), (hx - 1 * k, head_y - 5.5 * k), tip, (hx - 5.5 * k, head_y + 1 * k)], dark)
    disc(img, hx, head_y, 5.6 * k, 5.4 * k, lambda nx, ny: light if (ny < -0.45 and nx < 0.1) else dark if ny > 0.7 else base)
    face = (hx + 1.2 * k, head_y + 0.6 * k)
    if boss:
        disc(img, face[0], face[1] - 0.5, 3.8 * k, 4.2 * k, lambda nx, ny: BONE_SHADE if nx > 0.6 else BONE)
        for dx in (-2.2, 2.0):
            disc(img, face[0] + dx * k * 0.9, face[1] - 1.0, 1.5, 2.0, VOID)
            put(img, int(face[0] + dx * k * 0.9), int(face[1] - 1.0), RED_EYE if red else (255, 214, 96, 255))
        polygon(img, [(face[0] - 0.8, face[1] + 2.0), (face[0] + 0.8, face[1] + 2.0), (face[0], face[1] + 4.2)], VOID)
        for side in (-1, 1):  # antlers
            b = (hx + side * 4 * k, head_y - 4 * k)
            capsule(img, b, (hx + side * 7.5 * k, head_y - 9 * k), 1.8, 1.0, BONE)
            capsule(img, (hx + side * 6.2 * k, head_y - 7 * k), (hx + side * 12 * k, head_y - 9 * k), 1.3, 0.8, BONE)
            capsule(img, (hx + side * 7 * k, head_y - 8.8 * k), (hx + side * 6 * k, head_y - 13 * k), 1.2, 0.7, BONE)
            capsule(img, (hx + side * 10 * k, head_y - 8.8 * k), (hx + side * 12 * k, head_y - 12 * k), 1.0, 0.6, BONE)
    else:
        disc(img, face[0], face[1], 3.3, 3.1, VOID)
        for dx in (-1.4, 1.6):
            if blink:
                put(img, int(face[0] + dx), int(face[1]), base)
            else:
                glow_eye(img, int(face[0] + dx - 0.5), int(face[1] - 1), k, red)
        if red:
            for i in range(3):
                put(img, int(face[0] - 1 + i), int(face[1] + 2), CLAW if i != 1 else VOID)
    # near arm: hangs down, or reaches forward with claws
    near = (cx + 4 * k + lean * 0.4, shoulder_y + 1)
    reach = (near[0] + 3 * k + arms * 8 * k, near[1] + 6 * k - arms * 5 * k)
    capsule(img, near, reach, 1.9 * k, 1.4 * k, lambda tt, s: light if s > 0.5 else base)
    for i in (-1, 0, 1):
        put(img, int(reach[0] + 1 + (arms > 0.2)), int(reach[1] + i * k), CLAW)
    outline(img)
    return aura_under(img, cx, h * 0.55, 12 * k, 14 * k, light)


def draw_moth(cell, colors, t=0.0, bob=0.0, lean=0.0, stretch=0.0, wing=0.0, arms=0.0, red=False, blink=False, **_):
    base, light, dark = colors
    w, h = cell
    img = new(w, h)
    cx = w / 2 + lean * 0.5
    y0 = 11 + bob - stretch
    # wings: two lobes each side; `wing` 0 (down) .. 1 (up)
    for side in (-1, 1):
        up = wing * 9
        polygon(img, [(cx + side * 3, y0 + 2), (cx + side * 15, y0 - 3 - up), (cx + side * 16, y0 + 5 - up * 0.6), (cx + side * 4, y0 + 8)], dark)
        polygon(img, [(cx + side * 3, y0 + 2), (cx + side * 13, y0 - 2 - up), (cx + side * 13, y0 + 3 - up * 0.6), (cx + side * 4, y0 + 6)], base)
        polygon(img, [(cx + side * 3, y0 + 6), (cx + side * 11, y0 + 10 - up * 0.2), (cx + side * 6, y0 + 14)], dark)
        disc(img, cx + side * 10, y0 + 1.5 - up * 0.6, 2.0, 2.0, light)
        disc(img, cx + side * 10, y0 + 1.5 - up * 0.6, 0.9, 0.9, VOID)
    capsule(img, (cx, y0 + 2), (cx, y0 + 12), 3.6, 2.2, lambda tt, s: light if s > 0.7 else base)  # fuzzy body
    for i in range(3):
        put(img, int(cx - 2 + i * 2), int(y0 + 6 + i % 2), dark)
    disc(img, cx + lean * 0.3, y0 - 1, 4.2, 4.0, lambda nx, ny: light if ny < -0.4 else base)
    for side in (-1, 1):  # antennae
        capsule(img, (cx + side * 2, y0 - 4), (cx + side * 5 + math.sin(t * math.tau) * 1.0, y0 - 9), 0.7, 0.5, dark)
        put(img, int(cx + side * 5 + math.sin(t * math.tau)), int(y0 - 10), light)
    for dx in (-2.2, 0.6):
        glow_eye(img, int(cx + dx + lean * 0.3), int(y0 - 2), 1, red) if not blink else put(img, int(cx + dx), int(y0 - 1), dark)
    if red:
        put(img, int(cx - 1), int(y0 + 1), CLAW)
        put(img, int(cx + 1), int(y0 + 1), CLAW)
    for side in (-1, 1):  # dangling legs; they grab when attacking
        capsule(img, (cx + side * 1.5, y0 + 11), (cx + side * (2 + arms * 5), y0 + 15 + t * 0.0), 0.8, 0.6, dark)
    outline(img)
    return aura_under(img, cx, h * 0.5, 14, 12, light)


def draw_bulb(cell, colors, t=0.0, bob=0.0, lean=0.0, stretch=0.0, foot=None, arms=0.0, red=False, blink=False, **_):
    base, light, dark = colors
    w, h = cell
    img = new(w, h)
    cx = w / 2
    ground = h - 4
    body_y = ground - 9 + bob * 0.5 + (stretch if stretch < 0 else 0)
    for side in (0, 1):  # stubby legs
        ph = (foot if foot is not None else 0.0) + side * 0.5
        lift = max(0.0, math.sin(ph * math.tau)) * 2.0 if foot is not None else 0.0
        fx = cx + (-3.5 + side * 7.0) + (math.cos(ph * math.tau) * 1.5 if foot is not None else 0.0)
        capsule(img, (fx, ground - 4), (fx + 1.0, ground + 1.5 - lift), 1.8, 2.0, dark)
    disc(img, cx + lean * 0.4, body_y, 7.0, 6.4, lambda nx, ny: light if (ny < -0.4 and nx < 0.2) else dark if ny > 0.65 else base)
    for side in (-1, 1):  # arms
        a = (cx + side * 6 + lean * 0.4, body_y + 1)
        tip = (a[0] + side * 2 + (arms * 8 if side > 0 else 0), a[1] + 4 - arms * 4)
        capsule(img, a, tip, 1.6, 1.2, base)
        if arms > 0.2 and side > 0:
            put(img, int(tip[0] + 1), int(tip[1]), CLAW)
            put(img, int(tip[0] + 1), int(tip[1] + 1), CLAW)
    # mushroom-like cap with spots and a leaf crest
    cap_y = body_y - 5 - bob * 0.4
    disc(img, cx + lean * 0.5, cap_y, 10.0, 6.0, lambda nx, ny: dark if ny > 0.35 else (light if ny < -0.5 and nx < 0.2 else base))
    for (dx, dy) in ((-5, -1), (1, -3), (5, 0)):
        disc(img, cx + dx + lean * 0.5, cap_y + dy, 1.6, 1.4, light)
    for i, a in enumerate((-0.8, 0.0, 0.8)):
        polygon(img, [(cx + a * 5 + lean * 0.5, cap_y - 4), (cx + a * 7 + lean * 0.5, cap_y - 11 + abs(a) * 3 + math.sin(t * math.tau + i) * 1.2), (cx + a * 5 + 2.5 + lean * 0.5, cap_y - 4)], (112, 200, 92, 255))
    ey = int(body_y - 0.5)
    for dx in (-3, 2):
        for dy in range(2):
            put(img, int(cx + dx + lean * 0.4), ey + dy, RED_EYE if red else PUPIL) if not blink else None
        if not blink:
            put(img, int(cx + dx + lean * 0.4) + 1, ey, WHITE)
        else:
            put(img, int(cx + dx + lean * 0.4), ey + 1, PUPIL)
    for i in range(5):  # a toothy mouth
        put(img, int(cx - 3 + i + lean * 0.4), int(body_y + 3), VOID if i % 2 == 0 else (WHITE if red else base))
    outline(img)
    return aura_under(img, cx, h * 0.6, 12, 12, light)


def draw_ember(cell, colors, t=0.0, bob=0.0, lean=0.0, stretch=0.0, arms=0.0, red=False, blink=False, **_):
    base, light, dark = colors
    w, h = cell
    img = new(w, h)
    cx = w / 2 + lean * 0.4
    cy = h * 0.55 + bob
    # flame body: a pointed teardrop with flickering tongues
    for layer, (col, s) in enumerate(((dark, 1.0), (base, 0.82), (light, 0.5))):
        pts = [(cx - 7 * s, cy + 5 * s), (cx - 8 * s, cy - 2 * s)]
        for i, dx in enumerate((-5, -1, 3, 6)):
            flick = math.sin(t * math.tau + i * 1.7 + layer) * 2.0
            pts.append((cx + dx * s, cy - 8 * s - (3 + (i % 2) * 5 + stretch) * s - flick))
        pts += [(cx + 8 * s, cy - 2 * s), (cx + 7 * s, cy + 5 * s), (cx + 3 * s, cy + 9 * s), (cx - 3 * s, cy + 9 * s)]
        polygon(img, pts, col)
    for side in (-1, 1):  # two little horns
        capsule(img, (cx + side * 4, cy - 6), (cx + side * 7, cy - 12 - stretch), 1.4, 0.7, BONE)
    for dx in (-3.5, 1.5):
        if blink:
            put(img, int(cx + dx), int(cy), dark)
            put(img, int(cx + dx) + 1, int(cy), dark)
        else:
            for dy in range(2):
                put(img, int(cx + dx), int(cy - 1 + dy), RED_EYE if red else VOID)
                put(img, int(cx + dx) + 1, int(cy - 1 + dy), RED_EYE if red else VOID)
    if red:
        for i in range(5):
            put(img, int(cx - 2 + i), int(cy + 3 + (i % 2)), VOID)
    if arms:
        for side in (-1, 1):  # flames lash forward
            tip = (cx + side * 7 + (arms * 9 if side > 0 else -arms * 3), cy + 3 - arms * 3)
            capsule(img, (cx + side * 6, cy + 3), tip, 2.2, 1.0, light)
    for i, (dx, dy) in enumerate(((-8, 8), (9, 4), (-6, 13))):  # drifting embers
        put(img, int(cx + dx), int(cy + dy + ((t * 6 + i * 2) % 4)), light)
    outline(img)
    return aura_under(img, cx, cy, 12, 14, light)


def spirit_frames(entry):
    name, cell, base, light, dark, kind = entry
    colors = (base, light, dark)
    walker = kind in ("hollow", "bulb")
    flyer = kind in ("moth", "ember", "boss")
    drawers = {
        "hollow": lambda **kw: draw_hollow(cell, colors, **kw),
        "boss": lambda **kw: draw_hollow(cell, colors, boss=True, **kw),
        "moth": lambda **kw: draw_moth(cell, colors, **kw),
        "bulb": lambda **kw: draw_bulb(cell, colors, **kw),
        "ember": lambda **kw: draw_ember(cell, colors, **kw),
    }
    make = drawers[kind]

    def flap(i, n):
        return (math.sin(i / n * math.tau) + 1) / 2 if kind == "moth" else 0.0

    amp = 1.4 if flyer else 0.6
    idle = [make(t=i / 4, bob=math.sin(i / 4 * math.tau) * amp, wing=flap(i, 4), blink=(i == 3)) for i in range(4)]
    walk = [make(t=i / 6, bob=math.sin(i / 6 * math.tau * 2) * 0.9 * amp, lean=1.0, wing=flap(i, 6),
                 foot=(i / 6 if walker else None)) for i in range(6)]
    attack = [
        make(t=0.0, lean=-2.5, stretch=-1.0, red=True, wing=0.9, bob=1.0),
        make(t=0.2, lean=-3.5, stretch=-2.0, red=True, wing=1.0, bob=1.5),
        make(t=0.4, lean=4.0, stretch=1.5, red=True, arms=1.0, wing=0.1, bob=-0.5),
        make(t=0.6, lean=2.5, red=True, arms=0.6, wing=0.4),
        make(t=0.8, lean=0.0),
    ]
    return idle, walk, attack


# ------------------------------------------------------------------ sheets
ROWS = (("idle", 6.0, True), ("walk", 10.0, True), ("attack", 12.0, False))


def save_sheet(name, cell, frames):
    sheet = new(COLUMNS * cell[0], len(frames) * cell[1])
    for r, row in enumerate(frames):
        for c, frame in enumerate(row):
            sheet.paste(frame, (c * cell[0], r * cell[1]))
    sheet.save(f"assets/sprites/enemy_{name}.png")
    print(f"enemy_{name}.png  cell={cell[0]}x{cell[1]}  rows={[len(r) for r in frames]}")


def make_all():
    save_sheet("slime", (SW, SH), slime_frames())
    save_sheet("thornfox", (FW, FH), fox_frames())
    save_sheet("golem", (GW, GH), golem_frames())
    for entry in SPIRITS:
        save_sheet(entry[0], entry[1], spirit_frames(entry))


if __name__ == "__main__":
    make_all()
    print("enemy art generated")
