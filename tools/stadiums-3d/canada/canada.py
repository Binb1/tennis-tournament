"""National Bank Open, Sobeys Stadium, Toronto: python canada.py live|day [width] [samples] [empty|full|up|map].
x: along the court (right), y: across (far). Metres."""
import math
import sys

import bpy
import numpy as np

import crowd
import kit
from kit import add, boxes, carpet, lin, paint, path, picture, strip, tubes
from look import lights, mats

light = sys.argv[1]
night = light == "live"
W = int(sys.argv[2]) if len(sys.argv) > 2 else 800
kit.POSE = sys.argv[4] if len(sys.argv) > 4 else "full"
kit.start(night)
SEAT = "#4c586f" if night else "#485266"  # dark grey-blue, as in the photos
CROWD = [("#4a5a7e", 28), ("#7285ad", 21), ("#eef0f3", 18, .5), ("#28344e", 8), ("#c8313d", 8, .3), ("#8fb0d8", 8), ("#d9c7ab", 7, .4)]
mats(night, seat=SEAT, under="#242c3d", band="#2b3a86", glow="#8494ff")

def octa(hx, hy, c, d=0.):
    """Rectangle with cut corners, and its parallels at distance d. From the near left corner, anticlockwise."""
    hx, hy, c = hx + d, hy + d, c + d * (2 - 2 ** .5)
    return np.array([(-hx + c, -hy), (hx - c, -hy), (hx, -hy + c), (hx, hy - c), (hx - c, hy), (-hx + c, hy), (-hx, hy - c), (-hx, -hy + c)])


def grow(p, d):
    """Parallel to any outline, corners kept sharp."""
    e = np.roll(p, -1, 0) - p
    n = np.column_stack([e[:, 1], -e[:, 0]]) / np.linalg.norm(e, axis=1)[:, None]
    m = np.roll(n, 1, 0)
    return p + (n + m) * d / (1 + (n * m).sum(1))[:, None]


def z(ring, h):
    return np.column_stack([ring, np.broadcast_to(h, len(ring))])


def ringloft(mat, *rings):
    kit.loft(mat, *rings)

# ------------------------------------------------------------- the court, 1.5 times too big, on purpose
K = 1.5
FX, FY, FC = 27.6, 15.4, 5.2
kit.floor("hard", FX, FY, K, night, "#4450b0", "#668f3e")

paint("tape", "#ffffff", .6, "#ffffff", .6 if night else 0)
paint("chair", "#2b3a80", .6)
paint("post", "#1c2647", .5)
paint("mesh", "#151c30", .9)
kit.MATS["mesh"].node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = .55
w = 6.4 * K
boxes("mesh", [(0, 0, .1)], [(0, 1)], (2 * w, .03, 1.2))
boxes("tape", [(0, 0, 1.25)], [(0, 1)], (2 * w, .12, .16))
boxes("tape", [(0, 0, .1)], [(0, 1)], (.12, .10, 1.2))
boxes("post", [(0, w, 0), (0, -w, 0)], [(0, 1)] * 2, (.16, .16, 1.5))
cy = 7.8 * K
tubes("chair", [((s * .55, cy + q * .55, 0), (s * .35, cy + q * .3, 2.5)) for s in (-1, 1) for q in (-1, 1)], .08)
boxes("chair", [(0, cy, 2.5), (0, cy + .42, 2.5)], [(1, 0)] * 2, [(1.0, .85, .16), (1.0, .12, 1.25)])
for s in (-1, 1):
    boxes("chair", [(s * 4.6, cy + .5, .45)], [(1, 0)], (3.6, .8, .16))
    boxes("chair", [(s * 4.6, cy + .95, .5)], [(1, 0)], (3.6, .1, .8))
    boxes("post", [(s * 4.6 + q, cy + .5, 0) for q in (-1.4, 1.4)], [(1, 0)] * 2, (.12, .6, .45))

# ------------------------------------------------------------- the bowl: eight flat sides, open to the sky
cot = lambda d, h=0.: z(octa(FX, FY, FC, d), h)


def tier(d0, z0, rows, depth, rise, wide, tall, stairs, gap, levels, write=None):
    """stairs: for the near/far sides, the ends and the corners, the places of the stairs from the middle of the side.
    levels: place of the first and last row in the whole stand, 0 to 1."""
    seats, size = [], np.array([wide * .78, depth * .56, (rise * .6 + tall) * .75])
    for i in range(rows):
        d, h = d0 + i * depth, z0 + i * rise
        ringloft("step", cot(d, h - rise), cot(d, h), cot(d + depth, h))
        mid = cot(d + depth * .55, h)
        for k in range(8):
            a, b = mid[k], mid[(k + 1) % 8]
            n = np.linalg.norm(b - a)
            t = (b - a)[:2] / n
            half = n / 2 - gap * .62
            m = int(half / wide)
            s = (np.arange(-m, m) + .5) * wide
            s = s[np.abs(s) + wide / 2 < half]
            at = np.array([] if k == 0 else stairs[0 if k == 4 else 1 if k in (2, 6) else 2])  # none on the near stand
            free = np.abs(s[:, None] - at).min(1) > (gap + wide) / 2 if len(at) else np.ones(len(s), bool)
            p = np.column_stack([(a + b)[None, :2] / 2 + s[:, None] * t, np.full(len(s), h)])
            on = np.zeros(len(s), bool)
            if write and k == 4:
                on = write(p, wide, depth) > .47
            for mat, w_ in (("seat", free & ~on), ("letters", on)):
                if w_.any():
                    boxes(mat, p[w_], np.tile(t, (w_.sum(), 1)), size)
            taken = free | on
            seats.append((p[taken], np.tile([-t[1], t[0]], (taken.sum(), 1)), on[taken], np.full(taken.sum(), i / (rows - 1))))
            if len(at):
                q = np.column_stack([(a + b)[None, :2] / 2 + at[:, None] * t, np.full(len(at), h + .16)])
                q = q[np.abs(at) + gap / 2 < half]
                if len(q):
                    boxes("stair", q, np.tile(t, (len(q), 1)), (gap * .8, depth, .10))
                    boxes("stair", q - [*(np.array([t[1], -t[0]]) * -depth * .25), 0], np.tile(t, (len(q), 1)), (gap * .8, depth * .5, rise * .5))
        r = cot(d + depth * .5, h + .16)
        e = np.roll(r, -1, 0) - np.roll(r, 1, 0)
        e = e[:, :2] / np.linalg.norm(e[:, :2], axis=1)[:, None]
        boxes("stair", r[2:], e[2:], (gap * 1.5, depth * 1.2, .10))


    p, face, on, level = (np.concatenate(q) for q in zip(*seats))
    crowd.crowd(p, face, wide, SEAT, on, levels[0] + (levels[1] - levels[0]) * level, kit.POSE, size, family=CROWD, person=.407)

DS, wide, M = .39, .38, 32
RS = 16 * .51 / M
far = FY + 1.6 + DS * .05
write = kit.words("CANADA", far + 6 * DS, 20 * DS, 12, wide, gap=2)
print("word", write.width)
ringloft("court wall", cot(.02), cot(.02, 1.5))
ringloft("bandtop", cot(.02, 1.5), cot(1.0, 1.5))
ringloft("court wall", cot(1.0, 1.5), cot(1.6, 1.5))
for g in (-1, 1):
    boxes("board", [(a, g * (FY - .03), .3) for a in (-17, 0, 17)], [(1, 0)] * 3, (3.4, .06, 1.05))
    boxes("board", [(g * (FX - .03), 0, .3)], [(0, 1)], (3.4, .06, 1.05))
path("glowband", cot(.05, 1.52), .08, closed=True, sides=6)
SX = FX - FC
tier(1.6, 1.9, M, DS, RS, wide, .22, ([], [-5.5, 5.5], [0]), .72, (0, .5), write)
d1, h1 = 1.6 + M * DS, 1.9 + M * RS
ringloft("band", cot(d1, h1 - .3), cot(d1, h1 + .7), cot(d1 + .4, h1 + .7), cot(d1 + .4, h1 + .3))
ringloft("glowribbon", cot(d1 - .04, h1 + .15), cot(d1 - .04, h1 + .5))
R2 = 25
tier(d1 + .4, h1 + .6, R2, .39, .29, wide, .22, ([-25, -15, -5, 5, 15, 25], [-12, -4, 4, 12], [-6, 6]), .72, (.5, 1))

# ------------------------------------------------------------- the rim: a pale walk all around, and separate stands and boxes on it
d2, h2 = d1 + .4 + R2 * .39, h1 + .6 + R2 * .29
DD = 7.6
ringloft("deck", cot(d2, h2 - .4), cot(d2, h2 + .9), cot(d2 + .3, h2 + .9), cot(d2 + .3, h2))
ringloft("walk", cot(d2 + .3, h2), cot(d2 + DD, h2))
path("glowline", cot(d2 + .15, h2 + .95), .10, closed=True, sides=6)
BASE = octa(FX, FY, FC, d2 + DD)
ringloft("deck", z(BASE, h2 - .9), z(grow(BASE, .5), h2 - .9), z(grow(BASE, .5), h2 + 1.1), z(grow(BASE, .2), h2 + 1.1), z(grow(BASE, .2), h2))


def frame(a, b):
    a, b = np.asarray(a, float), np.asarray(b, float)
    n = np.linalg.norm(b - a)
    t = (b - a) / n
    return a, t, np.array([t[1], -t[0]]), n


def put(mat, f, s, out, h, size):
    """Boxes along a wall: s metres from its start, `out` in front of it."""
    a, t, n, _ = f
    s = np.atleast_1d(np.asarray(s, float))
    boxes(mat, np.column_stack([a + s[:, None] * t + n * out, np.full(len(s), h)]), np.tile(t, (len(s), 1)), size)



SIDES = [frame(a, b) for a, b in zip(cot(d2 + 1.5)[:, :2], np.roll(cot(d2 + 1.5)[:, :2], -1, 0))]
seats = []
BR, BD, BH, UP = 9, .5, .42, 3.0


def block(k, mid, half):
    """A stand of its own on the rim, above a row of boxes with lit windows."""
    f = SIDES[k]
    a, t, n, L_ = f
    c = L_ / 2 + mid
    put("deck", f, c, 2.4, h2, (2 * half, 4.8, UP - .1))
    m = round(2 * half / 2.6)
    w_ = 2 * half / m
    put("window", f, c - half + (np.arange(m) + .5) * w_, -.03, h2 + .5, (w_ - .3, .08, 1.9))
    for i in range(BR):
        put("step", f, c, .5 + (i + .5) * BD, h2 + UP - .2, (2 * half, BD, .2 + i * BH))
        s = (np.arange(-int((half - .3) / wide), int((half - .3) / wide)) + .5) * wide
        s = s[(np.abs(s[:, None] - np.array([-half / 3, half / 3])).min(1) > .5)]
        p = np.column_stack([a + (c + s)[:, None] * t + n * (.5 + (i + .5) * BD), np.full(len(s), h2 + UP + i * BH)])
        boxes("seat", p, np.tile(t, (len(s), 1)), SIZE)
        seats.append((p, np.tile(-n, (len(s), 1)), np.full(len(s), i / (BR - 1))))
        put("stair", f, c + np.array([-half / 3, half / 3]), .5 + (i + .5) * BD, h2 + UP + i * BH, (.6, BD, .1))
    top_ = h2 + UP + BR * BH
    put("deck", f, c, .5 + BR * BD + .15, h2, (2 * half + .5, .3, top_ - h2 + .9))
    put("deck", f, c, .35, h2 + UP - .2, (2 * half + .5, .25, .9))
    for g in (-1, 1):  # side walls, with a straight sloping top
        ring_ = []
        for q in (half, half + .25):
            o = a + t * (c + g * q)
            ring_.append(np.array([(*(o + n * d), h) for d, h in ((.22, h2), (.8 + BR * BD, h2), (.8 + BR * BD, top_ + .9), (.22, h2 + UP + .7))]))
        kit.loft("deck", *ring_)
        for q in ring_:
            add("deck", q, [(0, 1, 2, 3)])


def pavilion(k, mid, half):
    """Low boxes on the near side: flat pale roof, glass to the court and to the outside."""
    f = SIDES[k]
    c = f[3] / 2 + mid
    put("shell", f, c, 2.3, h2, (2 * half, 3.6, 2.7))
    m = round(2 * half / 2.4)
    w_ = 2 * half / m
    for out in (.46, 4.14):
        put("window", f, c - half + (np.arange(m) + .5) * w_, out, h2 + .5, (w_ - .3, .08, 1.9))
    put("deck", f, c, 2.3, h2 + 2.7, (2 * half + .8, 5.0, .4))


SIZE = np.array([wide * .78, BD * .5, .33])
for x in (-21.5, 0, 21.5):
    block(4, x, 9.2), pavilion(0, x, 8.6)
for k in (2, 6):
    for x in (-11, 11):
        block(k, x, 9.2)
for k in (3, 5):
    block(k, 0, 11.5)
for k in (1, 7):
    pavilion(k, 0, 11)
p, face, level = (np.concatenate(q) for q in zip(*seats))
crowd.crowd(p, face, wide, SEAT, np.zeros(len(p), bool), .75 + .25 * level, kit.POSE, SIZE, family=CROWD, person=.407)

# Slim light masts at the corners of the rim.
corner = octa(FX, FY, FC, d2 + 5.6)
side = octa(FX, FY, FC, d2 + 5.6)
for k in range(8):
    c = corner[k]
    u = -c / np.linalg.norm(c)
    v = np.array([-u[1], u[0]])
    HM = 12.5 if k in (0, 1, 7) else 19.
    for g in (-.55, .55):
        tubes("spire", [((*(c + v * g), h2), (*(c + v * g), h2 + HM))], .17, 8)
    for q in np.arange(1.5, HM - 3, 2.2):
        tubes("spire", [((*(c - v * .55), h2 + q), (*(c + v * .55), h2 + q))], .07, 5)
    boxes("rack", [(*c, h2 + HM - 3.0)], [v], (4.6, .35, 3.3))
    for i in range(3):
        for j in range(4):
            boxes("flood", [(*(c + v * (j - 1.5) * 1.08 + u * .25), h2 + HM - 2.8 + i * 1.02)], [v], (.86, .16, .8))

# ------------------------------------------------------------- outside: three floors of pale concrete, dark blue glass, a stair tower at every corner
walls = [frame(a, b) for a, b in zip(BASE, np.roll(BASE, -1, 0))]
ringloft("shell", z(BASE, 0), z(BASE, h2 - .9))
F3 = (h2 - .9) / 3
for i in (0, 1, 6, 7):
    f = walls[i]
    n = f[3]
    m = max(2, round(n / 3.6))
    s = (np.arange(m) + .5) * n / m
    for j in range(3):
        put("window", f, s, .06, j * F3 + 1.5, (n / m - .5, .08, F3 - 2.9))
    put("pillar", f, np.arange(m + 1) * n / m, .7, 0, (.55, 1.3, h2 - .9))
for j in (1, 2):
    a, b = grow(BASE, 0), grow(BASE, 1.5)
    ringloft("deck", z(a, j * F3 - .3), z(b, j * F3 - .3), z(b, j * F3 + 1.0), z(grow(BASE, 1.3), j * F3 + 1.0), z(grow(BASE, 1.3), j * F3), z(a, j * F3))
towers = []
for k in range(8):
    c = BASE[k]
    u = walls[k][2] + walls[k - 1][2]
    u = u / np.linalg.norm(u)
    v = np.array([-u[1], u[0]])
    o = c + u * .8
    boxes("tower", [(*o, 0)], [v], (6.4, 5.2, h2 + 1.6)), boxes("deck", [(*o, h2 + 1.6)], [v], (6.9, 5.7, .4))
    for q in range(3):
        boxes("window", [(*(o + u * 2.62), q * F3 + 1.4)], [v], (1.5, .1, F3 - 2.2))
    towers.append(np.array([o + v * a_ * 3.2 + u * b_ * 2.6 for a_, b_ in ((-1, -1), (-1, 1), (1, 1), (1, -1))])[::-1])

# ------------------------------------------------------------- colours of this stadium
kit.MATS["stair"].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*lin("#75829c" if night else "#7b879d"), 1)
paint("court wall", "#26326e", .6, "#2f3f94", .4 if night else 0)
paint("bandtop", "#33459c", .5, "#4a60d0", .42 if night else 0)
paint("board", "#f1f4f8", .6, "#eef6ff", 1.1 if night else 0)
paint("glowribbon", "#3a4fae", .5, "#5c74ee", .8 if night else 0)
paint("glowline", "#ffffff", .5, "#eaf1ff", 1.0 if night else 0)
paint("flood", "#ffffff" if night else "#dfe6ee", .5, "#f2f8ff", 6 if night else 0)
paint("rack", "#5a6475" if night else "#8d97a5", .6)
paint("spire", "#ffffff", .5, "#dfe9ff", .3 if night else 0)
paint("shell", "#2c3a55" if night else "#5d6f8c", .8)
paint("walk", "#aab3c2" if night else "#d3d6da", .85, spec=.1)
paint("deck", "#fbfaf8" if night else "#dfdfdb", .7, "#e6ecfa", .10 if night else 0)
paint("pillar", "#cfd6e2" if night else "#d3d4d2", .7)
paint("tower", "#d5dbe6" if night else "#d0d1cf", .7, "#e6ecfa", .06 if night else 0)

# ------------------------------------------------------------- ground: light only, never seen; the shadow is drawn on the picture
T, E = math.radians(kit.TURN), math.radians(kit.TILT)
P = np.vstack([q[0].reshape(-1, 3) for m in kit.PILES.values() for q in m])
U = P[:, 0] * math.cos(T) - P[:, 1] * math.sin(T)
V = (P[:, 0] * math.sin(T) + P[:, 1] * math.cos(T)) * math.sin(E) + P[:, 2] * math.cos(E)
print("seen size", np.ptp(U).round(1), np.ptp(V).round(1))
G = 160.
add("plaza", [(-G, -G, -.02), (G, -G, -.02), (G, G, -.02), (-G, G, -.02)], [(0, 1, 2, 3)])
kit.flush()
bpy.data.objects["plaza"].visible_camera = False
lights(night, (52, 30), 27, .27)
feet = [([BASE] + towers, .9, .65), ([grow(BASE, 1.5)] + [grow(p, .9) for p in towers], 2.3, .48)]
scale = W * .94 / np.ptp(U)
H = round(np.ptp(V) * scale + W * .06)
kit.shoot(f"canada-{light}-{kit.POSE}", W, H, scale, (W * .03 - U.min() * scale, W * .03 + V.max() * scale), int(sys.argv[3]) if len(sys.argv) > 3 else 40, feet)
