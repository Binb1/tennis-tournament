"""Miami Open, Hard Rock Stadium: python THIS live|day [width] [samples] [empty|full|up|map].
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
SEAT = "#12969c" if night else "#128a90"  # aqua, as in the photos
CROWD = [("#0f8a92", 27), ("#33c2c6", 23), ("#f1f3f3", 20, .5), ("#0a4a57", 9), ("#f08a4b", 6, .4), ("#e9d9bd", 8, .4), ("#17324a", 6), ("#f3a7b5", 3)]
mats(night, seat=SEAT, under="#0c4a52", band="#0b5f6b", glow="#37e0e6")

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
FX, FY, FC = 27.6, 15.4, 4.2
kit.floor("hard", FX, FY, K, night, "#1b7c98", "#35b9c8")

paint("tape", "#ffffff", .6, "#ffffff", .6 if night else 0)
paint("chair", "#0b5563", .6)
paint("post", "#123640", .5)
paint("mesh", "#0a2730", .9)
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

# ------------------------------------------------------------- stands: the corners stay square enough to fill the square opening
def cot(d, h=0.):
    hx, hy, c = FX + d, FY + d, FC + .30 * d
    p = np.array([(-hx + c, -hy), (hx - c, -hy), (hx, -hy + c), (hx, hy - c), (hx - c, hy), (-hx + c, hy), (-hx, hy - c), (-hx, -hy + c)])
    return z(np.clip(p, -47, 47), h)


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
write = kit.words("MIAMI OPEN", far + 7 * DS, 17 * DS, 12, wide, gap=1)
print("word", write.width)
ringloft("court wall", cot(.02), cot(.02, 1.5))
ringloft("bandtop", cot(.02, 1.5), cot(1.0, 1.5))
ringloft("court wall", cot(1.0, 1.5), cot(1.6, 1.5))
for g in (-1, 1):
    boxes("board", [(a, g * (FY - .03), .3) for a in (-17, 0, 17)], [(1, 0)] * 3, (3.4, .06, 1.05))
    boxes("board", [(g * (FX - .03), 0, .3)], [(0, 1)], (3.4, .06, 1.05))
path("glowband", cot(.05, 1.52), .08, closed=True, sides=6)
SX = FX - FC
tier(1.6, 1.9, M, DS, RS, wide, .22, ([], [-6.5, 6.5], []), .72, (0, .45), write)
d1, h1 = 1.6 + M * DS, 1.9 + M * RS
ringloft("dark", cot(d1, h1 - .3), cot(d1 + .5, h1 - .3), cot(d1 + .5, h1 + .6))
ringloft("band", cot(d1 + .12, h1 + .45), cot(d1 + .12, h1 + 1.45), cot(d1 + .5, h1 + 1.45), cot(d1 + .5, h1 + .8))
ringloft("glowribbon", cot(d1 + .08, h1 + .75), cot(d1 + .08, h1 + 1.25))
tier(d1 + .5, h1 + 1.1, 25, .39, .29, wide, .22, ([-26, -SX / 3 * 2, -SX / 3, 0, SX / 3, SX / 3 * 2, 26], [-13, 0, 13], [0]), .72, (.5, 1))

# ------------------------------------------------------------- the white canopy: a big thin square with a square opening
rect = lambda hx, hy: np.array([(-hx, -hy), (hx, -hy), (hx, hy), (-hx, hy)], float)
HX, HY = 37.2, 36.2
CX, CY = 62., 55.5
ZI, SLOPE, LIP = 21.4, .055, 4.6
hole, rim, ROOF = rect(HX, HY), rect(HX + LIP, HY + LIP), rect(CX, CY)
S = np.roll(rim, -1, 0) - rim
S /= np.linalg.norm(S, axis=1)[:, None]
N = np.column_stack([S[:, 1], -S[:, 0]])
DI = (N * rim).sum(1)


def top(p):
    """Height of the roof."""
    p = np.asarray(p, float)
    return ZI - SLOPE * (p[..., :2] @ N.T - DI).max(-1)


def up(p, lift=0.):
    p = np.asarray(p, float)
    return np.column_stack([p[:, :2], top(p) + lift])


def cut(poly, n, d):
    """Keeps the part of an outline where n.p >= d."""
    out = []
    for a, b in zip(poly, np.roll(poly, -1, 0)):
        fa, fb = a @ n - d, b @ n - d
        if fa >= 0:
            out.append(a)
        if fa * fb < 0:
            out.append(a + (b - a) * fa / (fa - fb))
    return np.array(out)


def rays(poly, o, n):
    """Where the line o + t n is inside an outline: pairs of t."""
    a, b = poly, np.roll(poly, -1, 0)
    m = np.array([-n[1], n[0]])
    fa, fb = (a - o) @ m, (b - o) @ m
    k = (fa > 0) != (fb > 0)
    t = np.sort((((a + (b - a) * (fa / np.where(fa == fb, 1, fa - fb))[:, None]) - o) @ n)[k])
    return t.reshape(-1, 2) if len(t) % 2 == 0 else np.zeros((0, 2))


for k in range(4):
    q = cut(ROOF, N[k], DI[k])
    for o in ((k - 1) % 4, (k + 1) % 4):
        q = cut(q, N[k] - N[o], DI[k] - DI[o])
    add("canopy", up(q), [np.arange(len(q))])
    c0 = (rim[k] + rim[(k + 1) % 4]) / 2
    a, b = [], []
    for s in np.arange(-60, 60.1, 4.):
        for t0, t1 in rays(q, c0 + S[k] * s, N[k]):
            if t1 - t0 > .5:
                a.append(c0 + S[k] * s + N[k] * t0), b.append(c0 + S[k] * s + N[k] * t1)
    strip("seam", up(a), up(b), .10, .03)
    for t in (7.,):  # one line around
        w0, w1 = rim[k] + (N[k] + N[k - 1]) * t, rim[(k + 1) % 4] + (N[k] + N[(k + 1) % 4]) * t
        strip("seam", up([w0]), up([w1]), .10, .03)
strip("ridge", up(rim), up(rim + (N + np.roll(N, 1, 0)) * (CY - HY - LIP)), .16, .04)
eave = up(ROOF)
ringloft("edge", eave - [0, 0, .75], eave)
ringloft("under", up(grow(ROOF, -4), -1.6), eave - [0, 0, .75])
ringloft("under", up(grow(rim, 1), -2.6), up(grow(ROOF, -4), -1.6))
# The clear, pale blue panels around the opening, on white ribs.
ringloft("lip", z(rim, ZI), z(hole, ZI - .7))
ringloft("edge", z(hole, ZI - .7), z(hole, ZI - 1.3))
ringloft("under", z(hole, ZI - 1.3), z(rect(HX + 3, HY + 3), ZI - 1.7), z(rim, ZI - 2.6))
path("edge", z(rim, ZI + .03), .12, closed=True, sides=5)
k = np.array([(hole[i] + (hole[(i + 1) % 4] - hole[i]) * f, rim[i] + (rim[(i + 1) % 4] - rim[i]) * f) for i in range(4) for f in np.arange(24) / 24])
strip("edge", z(k[:, 0], ZI - .7), z(k[:, 1], ZI), .16, .04)
for g, o in ((1, 0), (0, 1), (0, -1)):  # lamps under the edge of the opening
    v = np.arange(-30, 30.1, 2.4)
    e = np.ones(len(v))
    boxes("flood", np.column_stack([v, e * (HY + .3), e * (ZI - 1.75)] if g else [o * e * (HX + .3), v, e * (ZI - 1.75)]), np.tile([1., 0] if g else [0., 1], (len(v), 1)), (1.3, .35, .35))

# Low white arches over the far side and the two ends.
def arch(a, b, high, m=22):
    a, b = np.asarray(a, float), np.asarray(b, float)
    f = np.linspace(0, 1, m + 1)
    lo = a + (b - a) * f[:, None]
    hi = lo + np.array([0, 0, 1.]) * (4 * f * (1 - f) * high)[:, None]
    path("steel", hi, .20, sides=6), path("steel", lo, .12, sides=5)
    tubes("steel", np.concatenate([np.stack([lo[:-1], hi[1:]], 1)[::2], np.stack([hi[1:-1], lo[2:]], 1)[::2]]), .07, 5)


q = 1.4
arch((-HX, HY + q, ZI), (HX, HY + q, ZI), 4.6)
for g in (-1, 1):
    arch((g * (HX + q), -HY, ZI), (g * (HX + q), HY, ZI), 4.6)

# Four white spires, with their cables.
MX, MY, MH = 48.6, 46.2, 27.
t = np.linspace(0, 2 * np.pi, 25)[:-1]
ring = lambda x, y, r, h: np.column_stack([x + r * np.cos(t), y + r * np.sin(t), np.full(24, h)])
for sx in (-1, 1):
    for sy in (-1, 1):
        x, y = sx * MX, sy * MY
        b = float(top([[x, y]])[0])
        add("lip", up(ring(x, y, 3.6, 0), .40), [np.arange(24)])
        kit.path("edge", up(ring(x, y, 3.6, 0), .42), .12, closed=True, sides=5)
        prof = [(1.25, 0), (1.05, 3), (.95, 14), (.80, 19), (.42, 22), (.16, 25), (.05, MH)]
        kit.loft("spire", *[ring(x, y, r, b + h) for r, h in prof])
        kit.path("edge", ring(x, y, 1.0, b + 19), .16, closed=True, sides=5)
        tip = np.array([x, y, b + 19.4])
        ends = [(sx * (HX + 2), sy * 10), (sx * (HX + 2), sy * 24), (sx * 26, sy * (HY + 2)), (sx * 11, sy * (HY + 2)), (sx * (CX - .8), sy * (CY - .8)), (sx * (CX - .8), sy * 30), (sx * 30, sy * (CY - .8))]
        tubes("cable", [(tip, (*e, float(top([e])[0]) + .1)) for e in ends], .075, 5)

# ------------------------------------------------------------- outside: glass, white decks, terraces, a spiral ramp on both sides of every corner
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

BASE = octa(56.5, 50.5, 9)
RAMPS = [(-46.5, -52.5), (46.5, -52.5), (-58.5, -40.), (-58.5, 40.), (58.5, -40.)]
RR = 7.2
seen = (0, 1, 6, 7)
FL = (0, 5.6, 11.0, 16.4)
ringloft("shell", z(BASE, 0), z(BASE, 18.4))
walls = [frame(a, b) for a, b in zip(BASE, np.roll(BASE, -1, 0))]
for i in seen:
    f = walls[i]
    n = f[3]
    m = max(2, round(n / 3.4))
    s = (np.arange(m) + .5) * n / m
    for h in FL[:3]:
        put("window", f, s, .06, h + 1.5, (n / m - .35, .08, 3.2))
    put("pillar", f, np.arange(0, m + 1, 2) * n / m, 1.7, 0, (.5, .5, 18.6))
for h in FL[1:]:  # white floors all around
    a, b = grow(BASE, 0), grow(BASE, 2.2)
    ringloft("deck", z(a, h), z(b, h), z(b, h + 1.25), z(grow(BASE, 2.0), h + 1.25), z(grow(BASE, 2.0), h + .3), z(a, h + .3))
# Terraces in the middle of the long and the short side.
for i, half, depths in ((0, 28, (8.5, 5.6)), (6, 20, (7, 4.6))):
    f = walls[i]
    for h, out in zip(FL[1:], depths):
        put("deck", f, f[3] / 2, out / 2 + .3, h - .25, (2 * half, out, .5))
        put("floor2", f, f[3] / 2, out / 2 + .3, h + .25, (2 * half - .5, out - .5, .06))
        put("deck", f, f[3] / 2, out + .2, h + .2, (2 * half, .25, 1.1))
        for g in (-1, 1):
            put("deck", f, f[3] / 2 + g * (half - .12), out / 2 + .3, h + .2, (.25, out, 1.1))
        put("pillar", f, f[3] / 2 + np.linspace(-half + .8, half - .8, 9), out - .5, h - 5.6, (.55, .55, 5.4))
for x, y in RAMPS:
    H_, turns = 16.2, 4.5
    a = np.linspace(0, 2 * np.pi * turns, int(48 * turns) + 1)
    u = np.column_stack([np.cos(a), np.sin(a)])
    h = np.linspace(0, H_, len(a))
    c = np.array([x, y])
    kit.loft("rampcore", ring(x, y, 4.2, 0), ring(x, y, 4.2, H_ + .8))
    add("deck", ring(x, y, 4.2, H_ + .8), [np.arange(24)])
    P_ = lambda r, dh: np.column_stack([c + u * r, h + dh])
    for mat, p, q in (("ramp", P_(RR, .0), P_(RR, 1.5)), ("ramp", P_(RR - .25, 1.5), P_(RR - .25, .3)), ("ramp", P_(RR, 1.5), P_(RR - .25, 1.5)), ("floor2", P_(RR - .25, .3), P_(4.2, .3)), ("under", P_(4.2, 0), P_(RR, 0))):
        kit.loft(mat, p, q, closed=False)

# ------------------------------------------------------------- colours of this stadium
kit.MATS["stair"].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*lin("#2ba3a6" if night else "#3b9b9e"), 1)
paint("canopy", "#fbfaf8" if night else "#f3f5f8", .8, "#eef2fb", .20 if night else 0, spec=.1)
paint("ridge", "#8b98ad" if night else "#b9c1cc", .8, spec=0)
paint("seam", "#8f9db4" if night else "#c3cad4", .8, spec=0)
paint("edge", "#ffffff", .7)
paint("lip", "#86b4d6" if night else "#a9cbe0", .5, "#7fc4ea", .22 if night else 0, spec=.2)
paint("spire", "#ffffff", .5, "#dfe9ff", .42 if night else 0)
paint("cable", "#eef3fa" if night else "#c5ccd6", .6, "#dfe9ff", .2 if night else 0)
paint("court wall", "#0b5f6b", .6, "#0b6f7b", .4 if night else 0)
paint("bandtop", "#0d7682", .5, "#18a2ac", .42 if night else 0)
paint("board", "#f1f4f8", .6, "#eef6ff", 1.1 if night else 0)
paint("flood", "#f2f5f9" if night else "#98a4b3", .5, "#f2f8ff", 6 if night else 0)
paint("glowribbon", "#12808b", .5, "#28c3cc", .8 if night else 0)
paint("shell", "#34404f" if night else "#7f8c9b", .8)
paint("floor2", "#7d8794" if night else "#c9ced5", .9, spec=.1)
paint("deck", "#ffffff" if night else "#f1f3f6", .7, "#e6ecfa", .10 if night else 0)
paint("pillar", "#c3ccda" if night else "#e2e6eb", .7)
paint("ramp", "#f4f7fc" if night else "#dfe5ec", .7, "#e6ecfa", .10 if night else 0)
paint("rampcore", "#33506b" if night else "#5f7f9b", .7, "#ffd49a", .05 if night else 0)

for o in [o for o in bpy.data.objects if o.name.startswith("crowd")]:  # nobody goes through the roof
    q = np.empty(len(o.data.vertices) * 3, "float32")
    o.data.vertices.foreach_get("co", q)
    q = q.reshape(-1, 3)
    out = (q[:, :2] @ N.T - DI).max(1)
    print("room under the roof", (np.where(out > -LIP, ZI - 1.7 - SLOPE * np.maximum(out, 0), 99) - q[:, 2]).min().round(2))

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
lights(night, (52, 30), 22, .22)
disc = lambda x, y, r: np.column_stack([x + r * np.cos(t), y + r * np.sin(t)])
T0 = [rect(28, 4.5) + [0, -54.6], rect(3.8, 20) + [-60, 0]]
feet = [([BASE] + T0 + [disc(x, y, RR) for x, y in RAMPS], .7, .65), ([grow(BASE, .7)] + [grow(p, .7) for p in T0] + [disc(x, y, RR + .7) for x, y in RAMPS], 2.1, .48)]
scale = W * .94 / np.ptp(U)
H = round(np.ptp(V) * scale + W * .06)
kit.shoot(f"miami-{light}-{kit.POSE}", W, H, scale, (W * .03 - U.min() * scale, W * .03 + V.max() * scale), int(sys.argv[3]) if len(sys.argv) > 3 else 40, feet)
