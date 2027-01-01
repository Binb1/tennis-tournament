"""Centre Court, Wimbledon: python centre.py live|day [width] [samples] [empty|full|up|map].
x: along the court (north, right), y: across (west, far). Metres. The camera looks from the south-east."""
import math
import sys

import bpy
import numpy as np

import courts
import crowd
import kit
from kit import add, boxes, carpet, lin, paint, path, picture, strip, tubes
from look import lights, mats

light = sys.argv[1]
night = light == "live"
W = int(sys.argv[2]) if len(sys.argv) > 2 else 800
kit.POSE = sys.argv[4] if len(sys.argv) > 4 else "full"
kit.start(night)
SEAT = "#1f5c3c" if night else "#1c4f37"  # dark bottle green, as in the photos
# Dark green first, then whites and creams, a little purple. The numbers: share, and how much more of it near the court.
CROWD = [("#15552f", 25), ("#267a45", 22), ("#0b2f1a", 18), ("#d9dbd3", 14, .5), ("#d3c8ac", 8, .4), ("#66429a", 5, .4), ("#1b2a40", 5), ("#93b09c", 3)]
mats(night, seat=SEAT, under="#12362a", band="#4b2a86", glow="#8f5cf0")
rng = np.random.default_rng(7)

# ------------------------------------------------------------- plan: the real outline, turned so that the court lies along x
BASE = np.array([(-36.6, -57.8), (43.4, -57.8), (55, -44.8), (55, 51.5), (48.4, 60.5), (-29.7, 60.5), (-47, 53), (-48, 42.4),
                 (-55.1, 25.9), (-55.1, -9.1), (-46.6, -27.7), (-46.6, -43.8)]) * [1.05, 1]
ROOF = np.array([(-39.5, -53.6), (31, -53.6), (42, -48), (52.5, -36), (55.4, -30.5), (55.4, 51.6), (48.6, 60.8), (-29.8, 60.8), (-47.6, 53.2),
                 (-48.6, 42.5), (-55.9, 26), (-55.9, -9.3), (-47.4, -28), (-47.4, -42)]) * [1.05, 1]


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


# ------------------------------------------------------------- the lawn, 1.5 times too big, on purpose
K = 1.5
FX, FY, FC = 27.6, 15.4, 4.2
# The painted grass of round 4 (courts.py): mown stripes, blades, straw where the players stand. By night the same picture shines.
m, n = round(FX / K * courts.PX), round(FY / K * courts.PX)
c = courts.paint("grass", "#3f8a2c", "#347a27")[courts.NY // 2 - n:courts.NY // 2 + n, courts.NX // 2 - m:courts.NX // 2 + m].astype(float)
c = np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
x, y = np.meshgrid((np.arange(2 * m) + .5 - m) * K / courts.PX, (n - np.arange(2 * n) - .5) * K / courts.PX)
u, v = x / K, y / K
white = np.clip((c.min(2) - .45) / .2, 0, 1)[..., None]
if night:  # soft pools under the lamps, never flat, never pale
    pools = sum(np.exp(-((x - a) / 9) ** 2 - ((y - b) / 7) ** 2) for a in (-17, 0, 17) for b in (-7.5, 7.5))
    c = c * (1.18 + .42 * pools)[..., None] * (1 - white) + 1.15 * white
else:
    c = c * (.92 + .10 * np.exp(-(np.abs(x) / 30) ** 3 - (np.abs(y) / 18) ** 3))[..., None]
c = c * (1 - (.30 if night else .22) * (np.exp(-((u - .12) / .16) ** 2) * (np.abs(v) < 6.4))[..., None])
c = c * (1 - .45 * np.exp(-((u - .1) / .7) ** 2 - ((v - 7.7) / .7) ** 2)[..., None])
paint("floor", "#05080c", .7, picture=picture("floor", c), power=1 if night else 0, spec=.1)
carpet("floor", FX, FY, .05)

paint("tape", "#ffffff", .6, "#ffffff", .6 if night else 0)
paint("chair", "#0f5a35", .6)
paint("post", "#12301f", .5)
paint("mesh", "#0b2a1a", .9)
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

# ------------------------------------------------------------- stands: eight flat sides, as in the real one
cot = lambda d, h=0.: z(np.clip(octa(FX, FY, FC, d), -45.5, 45.5), h)  # the last rows at the ends are under the roof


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


D, R0 = .78, .51
TD = 16 * D
M = 32
DS, wide = TD / M, .38
far = FY + 1.6 + DS * .05
write = kit.words("WIMBLEDON", far + 7 * DS, 17 * DS, 12, wide, gap=1)
print("word", write.width)
ringloft("court wall", cot(.02), cot(.02, 1.5))
ringloft("bandtop", cot(.02, 1.5), cot(1.0, 1.5))
ringloft("court wall", cot(1.0, 1.5), cot(1.6, 1.5))
for xs, g in (((-17, 0, 17), 1), ((-17, 0, 17), -1)):  # plain boards
    boxes("board", [(a, g * (FY - .03), .3) for a in xs], [(1, 0)] * 3, (3.4, .06, 1.05))
for g in (-1, 1):
    boxes("board", [(g * (FX - .03), 0, .3)], [(0, 1)], (3.4, .06, 1.05))
path("glowband", cot(.05, 1.52), .08, closed=True, sides=6)
SX = FX - FC
tier(1.6, 1.9, M, DS, 16 * R0 / M, wide, .22, ([], [-6.5, 6.5], []), .72, (0, .45), write)
d1, h1 = 1.6 + TD, 1.9 + 16 * R0
# Between the two tiers: a thin line of shade, then the band; the upper tier starts right behind it and climbs up behind the roof.
ringloft("dark", cot(d1, h1 - .3), cot(d1 + .5, h1 - .3), cot(d1 + .5, h1 + .6))
ringloft("band", cot(d1 + .12, h1 + .45), cot(d1 + .12, h1 + 1.45), cot(d1 + .5, h1 + 1.45), cot(d1 + .5, h1 + .8))
ringloft("glowribbon", cot(d1 + .08, h1 + .75), cot(d1 + .08, h1 + 1.25))
tier(d1 + .5, h1 + 1.1, 26, .39, .29, wide, .22, ([-26, -SX / 3 * 2, -SX / 3, 0, SX / 3, SX / 3 * 2, 26], [-13, 0, 13], [0]), .72, (.5, 1))

# ------------------------------------------------------------- fixed roof: flat dark sides, fine seams square to the edge
HX, HY, HC = 37.2, 36.2, 13.5
ZI, SLOPE, LIP = 21.0, .15, 2.6
rim = octa(HX, HY, HC, LIP)
hole = octa(HX, HY, HC)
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


for k in range(8):
    q = cut(ROOF, N[k], DI[k])
    for corner, other, sign in ((k, (k - 1) % 8, 1), ((k + 1) % 8, (k + 1) % 8, 1)):
        q = cut(q, N[k] - N[other], DI[k] - DI[other])
    add("slate", up(q), [np.arange(len(q))])
    step = 2.
    c0 = (rim[k] + rim[(k + 1) % 8]) / 2
    a, b = [], []
    for s in np.arange(-61, 61.1, step):
        for t0, t1 in rays(q, c0 + S[k] * s, N[k]):
            if t1 - t0 > .5:
                a.append(c0 + S[k] * s + N[k] * t0), b.append(c0 + S[k] * s + N[k] * t1)
    strip("seam", up(a), up(b), .10, .03)
hips = []
for k in range(8):  # the folds between the sides
    m = N[k] + N[k - 1]
    m = m / np.linalg.norm(m)
    t = rays(ROOF, rim[k], m)
    hips.append((rim[k], rim[k] + m * t[t > 0].min()))
hips = np.array(hips)
strip("ridge", up(hips[:, 0]), up(hips[:, 1]), .26, .05)
eave = up(ROOF)
ringloft("edge", eave - [0, 0, .5], eave)
soffit = up(grow(ROOF, -4), -.9)
ringloft("under", soffit, eave - [0, 0, .5])
# The wide pale band that leans into the opening.
ringloft("lip", z(rim, ZI), z(hole, ZI - 1.9))
ringloft("edge", z(hole, ZI - 1.9), z(hole, ZI - 2.3))
ringloft("under", z(hole, ZI - 2.3), z(octa(HX, HY, HC, 3), ZI - 2.5), z(octa(HX, HY, HC, 6), ZI - 3.5))
path("edge", z(rim, ZI + .03), .10, closed=True, sides=5)
k = [(hole[i] + (hole[(i + 1) % 8] - hole[i]) * f, rim[i] + (rim[(i + 1) % 8] - rim[i]) * f) for i in range(8)
     for n_ in [max(1, round(np.linalg.norm(hole[(i + 1) % 8] - hole[i]) / 3))] for f in np.arange(n_) / n_]
k = np.array(k)
strip("lipseam", z(k[:, 0], ZI - 1.9), z(k[:, 1], ZI), .10, .03)

v = np.arange(-20.4, 21, 2.4)  # lamps under the far edge of the opening
boxes("flood", np.column_stack([v, np.full(len(v), HY + .3), np.full(len(v), ZI - 2.75)]), np.tile([1., 0], (len(v), 1)), (1.3, .35, .35))

# Rails of the sliding roof: two dark lines on each long side, over the whole roof.
YR = HY + LIP + 1.6
for g in (-1, 1):
    for o in (-.75, .75):
        l = np.array([(xx, g * (YR + o)) for xx in np.linspace(-48.4, 46 if g < 0 else 57, 60)])
        strip("dark", up(l[:-1]), up(l[1:]), .62, .10)
        path("steel", up(l, .22), .06, sides=5)

# ------------------------------------------------------------- sliding roof: white cloth in tight folds between white lattices, at both ends
X0, X1, F = 36.4, 47.4, 8
Y1 = YR + .2
yy = np.linspace(-Y1, Y1, 73)


def bow(y_):
    return ZI + 1.5 + 5.6 * (1 - (np.asarray(y_) / Y1) ** 2)


for s in (-1, 1):
    m = 14
    xs = np.linspace(X0, X1, F * m + 1)
    f = (np.arange(F * m + 1) / m) % 1
    f[-1] = 0
    puff = .95 * (1 - np.abs(2 * f - 1) ** 1.7)
    rows = [np.column_stack([np.full(73, s * a), yy, bow(yy) + p * np.clip((Y1 - np.abs(yy)) / 5 + .55, 0, 1)]) for a, p in zip(xs, puff)]
    kit.loft("cloth", *(rows if s > 0 else rows[::-1]), closed=False)
    for e in (0, -1):
        cap = np.array([r[e] for r in rows])
        kit.loft("cloth", cap, cap * [1, 1, 0] + [0, 0, ZI + .7], closed=False)
    # Outer side: a lens of cloth down to the roof.
    a = rows[-1]
    kit.loft("cloth", a, a * [1, 1, 0] + [s * 1.2, 0, ZI - .8], closed=False)
    # Cross ribs.
    for yv in np.linspace(-Y1, Y1, 9)[1:-1]:
        j = np.abs(yy - yv).argmin()
        r = np.array([q[j] for q in rows])
        strip("fold", r[:-1], r[1:], .11, .03)
        tubes("fold", [(r[-1] + [s * .05, 0, 0], (s * (X1 + 1.2), yy[j], ZI - .8))], .05, 5)
    # Steel in every valley.
    for i in range(F + 1):
        path("steel", rows[i * m] + [0, 0, .06], .09, sides=6)
    # Inner side: the open lattice.
    ys = np.linspace(-Y1 + .6, Y1 - .6, 17)
    hi = np.column_stack([np.full(17, s * (X0 - .25)), ys, bow(ys)])
    ym = (ys[1:] + ys[:-1]) / 2
    lo = np.column_stack([np.full(16, s * (X0 - .25)), ym, bow(ym) - 2.6])
    path("steel", hi, .20), path("steel", np.vstack([hi[:1] - [0, 0, 1.2], lo, hi[-1:] - [0, 0, 1.2]]), .17)
    tubes("steel", np.concatenate([np.stack([hi[:-1], lo], 1), np.stack([lo, hi[1:]], 1)]), .10, 6)
    # Carriages on the rails.
    for g in (-1, 1):
        for i in range(F + 1):
            xx = X0 + i * (X1 - X0) / F
            boxes("carriage", [(s * xx, g * (YR + .3), top([s * xx, g * YR]) + .1)], [(1, 0)], (.55, 2.4, 2.4))

# ------------------------------------------------------------- outside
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


def ivy(f, s0, s1, z0, z1, holes=(), thick=.35, dense=7.):
    """Leaves on a wall, holes: (s0, s1, z0, z1) kept free."""
    m = int((s1 - s0) * (z1 - z0) * dense)
    s, h = rng.uniform(s0, s1, m), rng.uniform(z0, z1 - .1, m)
    ok = np.ones(m, bool)
    for a0, a1, b0, b1 in holes:
        ok &= ~((s > a0 - .05) & (s < a1 + .05) & (h > b0 - .05) & (h < b1 + .05))
    s, h = s[ok], h[ok]
    m = len(s)
    a, t, n, _ = f
    at = np.column_stack([a + s[:, None] * t + n * rng.uniform(.05, thick, m)[:, None], h])
    nor = np.column_stack([np.tile(n, (m, 1)), np.full(m, .35)]) + rng.normal(0, .38, (m, 3))
    nor /= np.linalg.norm(nor, axis=1)[:, None]
    e = np.cross(nor, rng.normal(size=(m, 3)))
    e /= np.linalg.norm(e, axis=1)[:, None]
    g = np.cross(nor, e)
    r = rng.uniform(.22, .40, m)[:, None]
    quad = np.stack([at + e * r, at + g * r, at - e * r, at - g * r], 1)
    kind = rng.integers(0, 3, m)
    for i in range(3):
        q = quad[kind == i]
        add(f"ivy{i}", q, np.arange(len(q) * 4).reshape(-1, 4))


def windows(f, s, z0, high, wide_, out=.06, bars=2, floors=1, mat="window"):
    """White frames, thin bars, lit glass."""
    put(mat, f, s, out, z0, (wide_, .06, high))
    for q in (-.5, .5):
        put("frame", f, np.asarray(s) + q * wide_, out + .06, z0 - .08, (.16, .2, high + .16))
    for q in (0, 1):
        put("frame", f, s, out + .06, z0 - .08 + q * high, (wide_ + .16, .2, .16))
    for i in range(1, bars + 1):
        put("frame", f, np.asarray(s) + (i / (bars + 1) - .5) * wide_, out + .05, z0, (.08, .08, high))
    for i in range(1, floors):
        put("frame", f, s, out + .05, z0 + high * i / floors - .06, (wide_, .1, .12))


ringloft("green", z(BASE, 0), z(BASE, 9.0))
inner = grow(BASE, -3.2)
ringloft("floor2", z(BASE, 9.0), z(inner, 9.0))
walls = [frame(a, b) for a, b in zip(BASE, np.roll(BASE, -1, 0))]
NEAR, CORNER = 0, 1
for i, f in enumerate(walls):
    if i in (2, 3, 4, 5):  # never seen
        continue
    n = f[3]
    spans = [(0, n)] if i else [(0, 13.5), (62, n)]
    for s0, s1 in spans:
        k = max(1, round((s1 - s0) / 5.6))
        s = s0 + (np.arange(k) + .5) * (s1 - s0) / k
        w_ = 2.6
        windows(f, s, .5, 3.1, w_), windows(f, s, 5.0, 2.4, w_)
        holes = [(q - w_ / 2 - .1, q + w_ / 2 + .1, a, b) for q in s for a, b in ((.3, 3.75), (4.8, 7.55))]
        ivy(f, s0, s1, 0, 9.0, holes)
    put("deck", f, n / 2, .12, 8.95, (n + .3, .6, .28))

# The east front: three long balconies between the two green corners.
f = walls[NEAR]
s0, s1 = 13.5, 62.
c_, wd = (s0 + s1) / 2, s1 - s0
bays = s0 + (np.arange(16) + .5) * wd / 16
windows(f, bays, .4, 3.4, wd / 16 - .3, out=.1, bars=1)
put("deck", f, c_, 1.2, 4.2, (wd, 2.4, .34)), put("floor2", f, c_, 1.1, 4.5, (wd, 2.3, .06))
windows(f, bays, 4.9, 3.4, wd / 16 - .3, out=.1, bars=1)
put("deck", f, c_, .5, 8.9, (wd + .4, 1.4, .34))
for out, h in ((2.3, 4.5), (1.1, 9.2)):
    put("rail", f, c_, out, h + .95, (wd, .09, .09))
    put("rail", f, c_, out, h + .5, (wd, .05, .05))
    put("rail", f, np.linspace(s0, s1, 33), out, h, (.07, .07, .95))
put("deck", f, bays[:-1] + wd / 32, 2.2, 0, (.26, .26, 4.2))
put("deck", f, bays[:-1:3] + wd / 32, 1.0, 4.5, (.2, .2, 4.4))
# Porch.
put("deck", f, 56, 4.6, 4.2, (13, 6, .34)), put("green", f, 56, 4.6, 0, (12.4, 5.4, 4.2))
g = frame(np.array([-38.43 + 49.8, -57.8 - 7.3]), np.array([-38.43 + 62.2, -57.8 - 7.3]))
windows(g, [2.2, 6.2, 10.2], .4, 3.2, 3.2, bars=2)
put("rail", f, 56, 7.5, 5.4, (13, .09, .09)), put("rail", f, np.linspace(49.6, 62.4, 9), 7.5, 4.5, (.07, .07, .95))

# White awnings on the south side.
for i, s in ((9, (5, 14.8)), (10, (7.5,))):
    for q in s:
        a, t, n, _ = walls[i]
        o = np.array([a + t * (q + e * 4.4) + n * d for e, d in ((-1, .3), (1, .3), (1, 3.6), (-1, 3.6))])
        add("awning", np.column_stack([o, [4.5, 4.5, 3.7, 3.7]]), [(0, 1, 2, 3)])
        add("awning", np.column_stack([np.repeat(o[2:], 2, 0), [3.7, 3.4, 3.4, 3.7]]), [(0, 1, 2, 3)])
        tubes("rail", [((*p, 0), (*p, 3.6)) for p in o[2:]], .06, 6)

# Upper floor: pale steel, a line of glass, set back behind the terrace.
UP = grow(BASE, -2.0)
for i, f in enumerate(frame(a, b) for a, b in zip(UP, np.roll(UP, -1, 0))):
    if i in (2, 3, 4, 5):
        continue
    n = f[3]
    k = max(2, round(n / 2.4))
    s = (np.arange(k) + .5) * n / k
    windows(f, s, 9.6, 2.7, n / k - .14, bars=0)
ringloft("steelwall", z(grow(UP, .05), 12.5), z(grow(UP, .05), 15.4))
ringloft("deck", z(grow(UP, .05), 12.3), z(grow(UP, .7), 12.3), z(grow(UP, .7), 12.65), z(grow(UP, .05), 12.65))
ringloft("deck", z(grow(UP, .05), 15.4), z(grow(UP, .35), 15.4), z(grow(UP, .35), 15.75), z(grow(UP, 0), 15.75))
ringloft("floor2", z(grow(UP, 0), 15.74), z(grow(UP, -9), 15.74))
q = grow(ROOF, -2.4)
ringloft("dark", z(q, 15.6), up(q, -.6))
for i, f in enumerate(frame(a, b) for a, b in zip(grow(UP, .05), np.roll(grow(UP, .05), -1, 0))):
    if i in (2, 3, 4, 5):
        continue
    k = max(2, round(f[3] / 4.8))
    put("panelseam", f, np.arange(1, k) * f[3] / k, .02, 12.65, (.07, .06, 2.75))
R_ = grow(UP, .15)
R_ = np.vstack([R_[8:], R_[:3]])  # the sides that are seen
path("rail", z(R_, 16.7), .05, sides=5)
for a, b in zip(R_[:-1], R_[1:]):
    k = max(2, round(np.linalg.norm(b - a) / 2.2))
    tubes("rail", [((*(a + (b - a) * q), 15.7), (*(a + (b - a) * q), 16.7)) for q in np.arange(k) / k], .04, 5)

# The members' terrace on the corner of the roof: white parasols.
for a, b in ((45.5, -53.6), (48.6, -50.4), (51.4, -47.3), (54, -44.3), (41.8, -54.4), (47, -48.2), (50, -45), (43.8, -51.2), (52.9, -41.7), (55.2, -40.4), (38, -54.4)):
    t = np.arange(4) * np.pi / 2
    o = np.column_stack([a + 1.35 * np.cos(t), b + 1.35 * np.sin(t), np.full(4, 17.9)])
    add("parasol", np.vstack([o, [(a, b, 18.4)]]), [(i, (i + 1) % 4, 4) for i in range(4)])
    tubes("rail", [((a, b, 15.7), (a, b, 18.4))], .05, 5)
paint("parasol", "#f6f8fb", .7)

# ------------------------------------------------------------- colours of this stadium
p = kit.MATS["stair"].node_tree.nodes["Principled BSDF"].inputs["Base Color"]
p.default_value = (*lin("#2a6446" if night else "#28583f"), 1)
paint("slate", "#9dbb95" if night else "#8c9b90", .8, spec=.15)
paint("ridge", "#82958c" if night else "#74827a", .8, spec=.1)
paint("seam", "#62766a" if night else "#6f7d74", .8, spec=0)
paint("edge", "#e4eae8", .7)
paint("lip", "#adc6a8" if night else "#a5b3a9", .8, spec=.1)
paint("lipseam", "#5d6e67" if night else "#82917f", .8, spec=0)
paint("cloth", "#f6f8fb" if night else "#dde3ea", .8, "#cfdcff", .16 if night else 0, spec=.1)
paint("fold", "#8d9bbb" if night else "#a3adba", .8, spec=0)
paint("carriage", "#e9edf2", .6)
paint("court wall", "#0f5a35", .6, "#0f5a35", .4 if night else 0)
paint("bandtop", "#4f2c94", .5, "#6436bd", .42 if night else 0)
paint("board", "#f1f4f8", .6, "#eef6ff", 1.1 if night else 0)
paint("flood", "#f2f5f9" if night else "#98a4b3", .5, "#f2f8ff", 6 if night else 0)
paint("glowribbon", "#5b34a0", .5, "#7a4dd6", .8 if night else 0)
paint("green", "#143d29" if night else "#1f5236", .8)
for i, q in enumerate(("#48a04e", "#5ab455", "#3c8c44") if night else ("#3a8040", "#4a9145", "#2f7038")):
    paint(f"ivy{i}", q, .8, spec=.1)
paint("floor2", "#5f6b70" if night else "#b9bfc2", .9, spec=.1)
paint("frame", "#eef1f4", .6)
paint("deck", "#dfe4ea" if night else "#eceff3", .7)
paint("rail", "#eef1f4", .5)
paint("awning", "#f6f8fb" if night else "#e2e7ed", .7, "#ffe6c4", .10 if night else 0)
paint("steelwall", "#8f9cab" if night else "#b9c4d0", .6)
paint("panelseam", "#6a7686" if night else "#98a4b1", .8)

for o in [o for o in bpy.data.objects if o.name.startswith("crowd")]:  # nobody goes through the roof
    q = np.empty(len(o.data.vertices) * 3, "float32")
    o.data.vertices.foreach_get("co", q)
    q = q.reshape(-1, 3)
    far = (q[:, :2] @ N.T - DI).max(1)
    roof = np.where(far > 0, ZI - SLOPE * far, np.where(far > -LIP, ZI + far * 1.9 / LIP, 99))
    print("room under the roof", (roof - q[:, 2]).min().round(2))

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
porch = np.array([(11.1, -65.3), (24.1, -65.3), (24.1, -57), (11.1, -57)])
feet = [([BASE, porch], .7, .65), ([grow(BASE, .7), grow(porch, .7)], 2.1, .48)]
scale = W * .94 / np.ptp(U)
H = round(np.ptp(V) * scale + W * .06)
kit.shoot(f"centre-{light}-{kit.POSE}", W, H, scale, (W * .03 - U.min() * scale, W * .03 + V.max() * scale), int(sys.argv[3]) if len(sys.argv) > 3 else 40, feet)
