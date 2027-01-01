"""Court Philippe-Chatrier: python chatrier.py empty|full|up|map live|day [width] [samples].  x: along the court, y: across. Metres."""
import sys

import bpy
import numpy as np

import courts
import crowd
import kit
from kit import boxes, carpet, lin, loft, paint, path, picture, strip, tubes
from look import lights, mats

state, light = sys.argv[1:3]  # map: who sits where, and when they come
night = light == "live"
W = int(sys.argv[3]) if len(sys.argv) > 3 else 800
kit.start(night)
mats(night, seat="#ccb594", under="#c9a676" if night else "#c6b08e", band="#0b4a33", glow="#fff0cf")

# ------------------------------------------------------------- the real outline: a plain rectangle, the court along its long side
P = np.array([[2.2482839, 48.846907], [2.2496623, 48.846556], [2.2502025, 48.8474747], [2.2488242, 48.8478258]])
P = (P - P.mean(0)) * [111320 * np.cos(np.radians(48.84719)), 111320]
BY, BX = np.linalg.norm(P[1] - P[0]) / 2, np.linalg.norm(P[2] - P[1]) / 2
print("half sizes", BX, BY)


def rect(ax, ay, h):
    return np.array([(ax, ay, h), (-ax, ay, h), (-ax, -ay, h), (ax, -ay, h)], float)


CX = -3.  # the middle of the building: the court moves away from the parked roof, so that the roof hides no line


def R(out, h):
    """The outline, moved outwards."""
    return rect(BX + out, BY + out, h) + [CX, 0, 0]


# ------------------------------------------------------------- clay: court 1.3 times too big, on purpose
K = 1.30
FX, FY = 25.8, 15.2
c = courts.paint("clay", "#c5552b", "#b04723")  # the floor of round 4: 41.2 x 23.6 m, 100 points a metre
mx, my = round((courts.W - FX / K) * courts.PX), round((courts.H - FY / K) * courts.PX)
c = c[my:-my, mx:-mx][::-1].astype(float)  # first line = far side
c = np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
h_, w_ = c.shape[:2]
x, y = np.meshgrid(((np.arange(w_) + .5) / w_ * 2 - 1) * FX, (1 - (np.arange(h_) + .5) / h_ * 2) * FY)
u, v = x / K, y / K
if night:  # the same floor, lit: soft pools of the floodlights, no flat glow
    calm = lin("#bd5028")
    c = calm * (c / calm) ** 1.2  # the strokes stay readable
    pools = sum(np.exp(-((x - a) / 8.5) ** 2 - ((y - b_) / 6.0) ** 2) for a in (-13, 0, 13) for b_ in (-6.5, 6.5))
    c = c * (.80 + .52 * pools)[..., None]
c = c * (1 - (.30 if night else .22) * (np.exp(-((u - .12) / .16) ** 2) * (np.abs(v) < 6.4))[..., None])
c = c * (1 - .45 * np.exp(-((u - .1) / .7) ** 2 - ((v - 7.5) / .7) ** 2)[..., None])
paint("floor", "#0c0705", .8, picture=picture("floor", c), power=1 if night else 0, spec=.05)
carpet("floor", FX, FY, .05)

# Net, chair, benches: the same as in Laver.
paint("tape", "#ffffff", .6, "#ffffff", .6 if night else 0)
paint("bench", "#e9eef4", .6)
paint("post", "#1b2430", .5)
paint("mesh", "#10201a", .9)
kit.MATS["mesh"].node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = .55
w = 6.4 * K
boxes("mesh", [(0, 0, .1)], [(0, 1)], (2 * w, .03, 1.2))
boxes("tape", [(0, 0, 1.25)], [(0, 1)], (2 * w, .12, .16))
boxes("tape", [(0, 0, .1)], [(0, 1)], (.12, .10, 1.2))
boxes("post", [(0, w, 0), (0, -w, 0)], [(0, 1)] * 2, (.16, .16, 1.5))
cy = 7.6 * K
tubes("post", [((s * .55, cy + q * .55, 0), (s * .35, cy + q * .3, 2.5)) for s in (-1, 1) for q in (-1, 1)], .07)
boxes("tape", [(0, cy, 2.5), (0, cy + .42, 2.5)], [(1, 0)] * 2, [(.95, .8, .14), (.95, .1, 1.2)])
for s in (-1, 1):
    boxes("bench", [(s * 4.6, cy + .5, .45)], [(1, 0)], (3.6, .8, .16))
    boxes("bench", [(s * 4.6, cy + .95, .5)], [(1, 0)], (3.6, .1, .8))
    boxes("post", [(s * 4.6 + q, cy + .5, 0) for q in (-1.4, 1.4)], [(1, 0)] * 2, (.12, .6, .45))


# ------------------------------------------------------------- stands: four straight slopes that meet in sharp corners
SEATS = []  # every seat: tier, short side?, side, row and column of the person, x, y, z, width, depth, height, letter?, place in the tier


def tier(n, a0, a1, b0, b1, z0, rise, rows, xs, ys, wide, gap, write=None, back=.22, doors=(), group=1):
    """Rows from the rectangle a0 x b0 (half sizes) to a1 x b1. n: number of the tier. xs, ys: stairs on the long and on the
    short sides. doors: (short side?, side, place, first row, last row, half width). group: a person takes group x group seats."""
    one = wide * group
    snap = lambda v: (np.floor(v / one) + .5) * one  # a stair takes the place of exactly one person in each row
    xs, ys, doors = [snap(v) for v in xs], [snap(v) for v in ys], [(f_, g_, snap(v), *more) for f_, g_, v, *more in doors]
    da, db = (a1 - a0) / rows, (b1 - b0) / rows
    dl = np.hypot(da, db)
    for i in range(rows):
        a, b, h = a0 + i * da, b0 + i * db, z0 + i * rise
        am, bm = a + .55 * da, b + .55 * db
        for flip, lim, edge, end, front, stairs, deep, slip in ((0, am - (gap * .62) * dl / db, bm, a, b, xs, db, da),
                                                                (1, bm - (gap * .62) * dl / da, am, b, a, ys, da, db)):
            turn = (lambda q: np.asarray(q, float)[:, [1, 0, 2]]) if flip else (lambda q: np.asarray(q, float))
            tight = end + .9 * wide  # a little past the corner line, into the next slope
            m = int(max(lim, tight) / wide) + 1
            col = np.arange(-m, m)
            t = (col + .5) * wide
            free = np.abs(t[:, None] - np.asarray(stairs)[None]).min(1) > (gap + wide) / 2
            for g in (-1, 1):
                holes = sorted((c_ - w_, c_ + w_) for f_, g_, c_, r0, r1, w_ in doors if (f_, g_) == (flip, g) and r0 <= i <= r1)
                cuts = [None] + [q for hole_ in holes for q in hole_] + [None]
                for q0, q1 in zip(cuts[::2], cuts[1::2]):  # the concrete, open at the doors
                    in0, out0 = (-end, -end - slip) if q0 is None else (q0, q0)
                    in1, out1 = (end, end + slip) if q1 is None else (q1, q1)
                    kit.add("step", turn([(in0, g * front, h - rise), (in1, g * front, h - rise), (in1, g * front, h), (in0, g * front, h),
                                          (out1, g * (front + deep), h), (out0, g * (front + deep), h)]), [(0, 1, 2, 3), (3, 2, 4, 5)])
                near_side = not flip and g < 0  # seen from behind: no stairs there, only seats
                p = np.column_stack([t, np.full(len(t), g * edge), np.full(len(t), h)])
                ok = np.abs(t) < tight if near_side else free & ((t > -tight) & (t < lim) if flip else np.abs(t) < lim)
                on = np.zeros(len(t), bool)
                if write and not flip and g > 0:
                    on = write(p, wide, deep) > .47
                    ok |= on
                for f_, g_, c_, r0, r1, w_ in doors:  # no people on the walls of a way in, nor in front of it
                    if (f_, g_) == (flip, g) and r0 - group <= i <= r1:
                        ok &= np.abs(t - c_) > w_ + .13 + wide / 2 + .06
                for c_, k_ in zip(col[ok], np.flatnonzero(ok)):
                    SEATS.append((n, flip, g, i // group, c_ // group, *turn(p[k_:k_ + 1])[0], wide, deep, rise * .6 + back, on[k_], i / rows))
                if near_side:
                    continue
                k = np.array([v for v in stairs if abs(v) < lim and not any(q0 < v < q1 for q0, q1 in holes)])
                for off, dp, hh in ((.5, 1., .10), (.25, .5, rise * .5)):
                    e = edge - (.55 - off) * deep
                    q = np.column_stack([k, np.full(len(k), g * e), np.full(len(k), h - .02)])
                    boxes("stair", turn(q), np.tile([0., 1] if flip else [1., 0], (len(k), 1)), (one * 1.04, deep * dp, hh))
        for sx in (-1, 1):  # the stair in each far corner
            for off, dp, hh in ((.5, 1., .10), (.25, .5, rise * .5)):
                boxes("stair", [(sx * (a + off * da), b + off * db, h - .02)], [(-db / dl, sx * da / dl)], (gap * .82, dl * dp, hh))
    for flip, g, c_, r0, r1, w_ in doors:  # a flat way into the stand: pale walls, terracotta inside, dark at the end
        turn = (lambda q: np.asarray(q, float)[:, [1, 0, 2]] * [g, 1, 1]) if flip else (lambda q: np.asarray(q, float) * [1, g, 1])
        o, d = (a0, da) if flip else (b0, db)
        y0, y1, h0, h1 = o + r0 * d, o + (r1 + 1) * d, z0 + (r0 - 1) * rise, z0 + r1 * rise
        kit.add("way", turn([(c_ - w_, y0, h0), (c_ + w_, y0, h0), (c_ + w_, y1, h0), (c_ - w_, y1, h0)]), [(0, 1, 2, 3)])
        kit.add("hole", turn([(c_ - w_, y1, h0), (c_ + w_, y1, h0), (c_ + w_, y1, h1 + .1), (c_ - w_, y1, h1 + .1)]), [(0, 1, 2, 3)])
        up = .42  # how far the pale walls rise above the seats' steps
        for s_ in (-1, 1):
            x0, x1 = c_ + s_ * w_, c_ + s_ * (w_ + .13)
            top0, top1 = h0 + rise + up, h1 + rise + up
            kit.add("clay wall", turn([(x0, y0, h0), (x0, y1, h0), (x0, y1, top1), (x0, y0, top0)]), [(0, 1, 2, 3)])
            kit.add("cheek", turn([(x0, y0, top0), (x0, y1, top1), (x1, y1, top1), (x1, y0, top0), (x0, y0, h0 - rise), (x1, y0, h0 - rise),
                                   (x1, y1, h0)]), [(0, 1, 2, 3), (4, 5, 3, 0), (5, 6, 2, 3)])
        kit.add("cheek", turn([(c_ - w_ - .2, y1, h1 - .1), (c_ + w_ + .2, y1, h1 - .1), (c_ + w_ + .2, y1, h1 + rise + up), (c_ - w_ - .2, y1, h1 + rise + up),
                               (c_ + w_ + .2, y1 + .2, h1 + rise + up), (c_ - w_ - .2, y1 + .2, h1 + rise + up)]), [(0, 1, 2, 3), (3, 2, 4, 5)])


WALL = 1.5
loft("band", rect(FX, FY, 0), rect(FX, FY, WALL), rect(FX + 1.2, FY + 1.2, WALL))
ring = rect(FX + .04, FY + .04, WALL + .04)
path("glowband", ring, .10, closed=True, sides=6)
for g in (-1, 1):  # plain boards
    for xb in (-15, 15):
        boxes("board", [(xb, g * (FY - .04), .3)], [(1, 0)], (3.8, .06, .95))
    boxes("board", [(g * (FX - .04), 0, .3)], [(0, 1)], (3.8, .06, .95))

A0, A1, A2, A3 = FX + 1.2, 35.6, 36.1, 45.8
B0, B1, B2, B3 = FY + 1.2, 32.0, 32.7, 50.4
M, Z0, Z1 = 44, 1.9, 9.6
write = None  # no word in the seats
tier(0, A0, A1, B0, B1, Z0, (Z1 - Z0) / M, M, [-24, -16, -8, 8, 16, 24], [-10, 0, 10], .25, .40, write, group=2,
     doors=[(0, 1, v, 24, 29, .55) for v in (-16, 16)] + [(1, 1, v, 24, 29, .55) for v in (-10, 10)])
Z2 = Z1 + 1.55  # the upper tier starts right above the last heads: only a thin line of shade between the two
loft("dark", rect(A1, B1, Z1 - .3), rect(A2 + .3, B2 + .3, Z1 - .3), rect(A2 + .3, B2 + .3, Z2 - .1))
loft("parapet", rect(A2 - .3, B2 - .3, Z1 + .5), rect(A2 - .3, B2 - .3, Z2 + .1), rect(A2, B2, Z2 + .1), rect(A2, B2, Z1 + .6))
loft("ribbon", rect(A2 - .34, B2 - .34, Z1 + .75), rect(A2 - .34, B2 - .34, Z2 - .05))
ROWS, MORE = 26, 3  # rows up to the edge of the roof, and rows that run on under it: no wall and no black behind the last one
Z3 = 21.75
dA, dB, dZ = (A3 - A2) / ROWS, (B3 - B2) / ROWS, (Z3 - Z2) / ROWS
tier(1, A2, A3 + MORE * dA, B2, B3 + MORE * dB, Z2, dZ, ROWS + MORE, [-30, -15, 0, 15, 30], [-24, -12, 0, 12, 24], .49, .34, back=.08,
     doors=[(0, 1, v, 8, 10, .55) for v in (-15, 15)] + [(1, 1, v, 8, 10, .55) for v in (-12, 12)])
WOOD, GREEN = "#b8986c" if night else "#ccb594", "#0f5a3e"  # RG in the green of the boards: white is lost on the wood
paint("seat", WOOD, .7, spec=.2)
paint("seat up", "#b48d5c" if night else WOOD, .7, spec=.2)  # far from the lamps: warmer, so that it stays wood
paint("letters", GREEN, .6)
q = np.array(SEATS, float)
q = q[q[:, 7] < 22.95]  # nothing through the roof
tall = np.column_stack([q[:, 8] * .80, q[:, 9] * .60, q[:, 10]])
for m_, w_ in (("seat", (q[:, 11] < .5) & (q[:, 0] == 0)), ("seat up", q[:, 0] == 1), ("letters", q[:, 11] > .5)):
    if w_.any(): boxes(m_, q[w_, 5:8], np.where(q[w_, 1:2] > 0, [0., 1], [1., 0]), tall[w_])
# One family: the wood of the seats, from light sand to caramel and brown. Creams in small patches, little navy, touches of clay.
PARIS = [("#ebd2a4", 18), ("#d8b580", 20), ("#f6e9cf", 11, .4), ("#bd8f5a", 16), ("#8a6239", 10), ("#fdf8ec", 9, .5), ("#202a48", 6), ("#38220f", 4),
         ("#b04a26", 4.5, .3), ("#a9b4bf", 1)]


def warmer(colors, by):
    """At night the light of the sky is blue: the clothes make up for it."""
    code = lambda c: "#" + "".join(f"{round(255 * (v * 12.92 if v < .0031 else 1.055 * v ** (1 / 2.4) - .055)):02x}" for v in np.clip(c, 0, 1))
    return [(code(lin(c) * by), *more) for c, *more in colors]


def between(h0, l0, h1, l1):
    """The light l0 at the height h0, l1 at h1, as crowd() wants it: at the heights 0 and 1."""
    k = (l1 - l0) / (h1 - h0)
    return l0 - k * h0, l0 + k * (1 - h0)


# Brightness of the first and last row of each tier. At night the light comes from the court and dies away towards the roof.
LIGHT = {(0, 0): (1.0, .82), (1, 0): (.80, .52), (0, 1): (.75, .30), (1, 1): (.42, .34)} if night else \
        {(0, 0): (1.0, .98), (1, 0): (.98, .92), (0, 1): (.92, .86), (1, 1): (.86, .82)}  # (tier, near stand)
for n_ in (0, 1):  # the crowd, and the cloth that smooths the empty seats
    for flip in (0, 1):
        for g in (-1, 1):
            v = q[(q[:, 0] == n_) & (q[:, 1] == flip) & (q[:, 2] == g) & (q[:, 7] < 22.3)]
            h0, h1 = n_ * .5, n_ * .5 + .42
            lit = LIGHT[n_, int(not flip and g < 0)]
            if state == "empty" and night:
                lit = {(0, 0): (1.0, .9), (1, 0): (.66, .42), (0, 1): (.9, .5), (1, 1): (.46, .38)}[n_, int(not flip and g < 0)]
            crowd.crowd(v[:, 5:8], [-g, 0] if flip else [0, -g], v[0, 8], "#ffd9a0" if night and n_ else WOOD, v[:, 11] > .5, h0 + v[:, 12] * .42,
                        state, v[0, 8:11], family=warmer(PARIS, [1.12, .93, .70] if n_ else [1.05, .97, .86]) if night else PARIS, person=4.4 / 10.1,
                        ink=GREEN, light=between(h0, lit[0], h1, lit[1]), patch=2.2, shade="#4a2a12")

# ------------------------------------------------------------- roof rim: a thin flat steel frame, wider at the end that faces the wings
ZR = 23.6
OV = 1.5
out = lambda h: R(OV, h)
hole = lambda h: rect(A3 + .3, B3 + .3, h)
loft("edge", out(ZR - .5), out(ZR))
loft("strip", out(ZR), hole(ZR))
loft("lip", hole(ZR), hole(ZR - .6))
loft("under", out(ZR - .5), R(-2, ZR - .7), hole(ZR - .6))
for g in (-1, 1):
    X = np.arange(-31.5, 53, 4.5)
    strip("seam", np.column_stack([X, np.full(len(X), g * (B3 + .3)), np.full(len(X), ZR)]), np.column_stack([X, np.full(len(X), g * (BY + OV)), np.full(len(X), ZR)]), .12)
Y = np.arange(-49.5, 50, 4.5)
strip("seam", np.column_stack([np.full(len(Y), A3 + 1.3), Y, np.full(len(Y), ZR + .03)]), np.column_stack([np.full(len(Y), CX + BX - .3), Y, np.full(len(Y), ZR + .03)]), .12)

kit.add("tech", [(A3 + 1.3, -BY + .6, ZR + .03), (CX + BX - .3, -BY + .6, ZR + .03), (CX + BX - .3, BY - .6, ZR + .03), (A3 + 1.3, BY - .6, ZR + .03)], [(0, 1, 2, 3)])

# ------------------------------------------------------------- the eleven wings, parked side by side over one end
XO, XI = -59.8, -33.0
SPAN = BY + 2.4
NW, LAST = 11, 4.6  # the last one, next to the court, shows its whole width
pitch = (XI - XO - LAST) / (NW - 1)
yy = np.linspace(-SPAN, SPAN, 65)
bow = 1.9 * (1 - (yy / SPAN) ** 2)
for i in range(NW):
    x0 = XO + i * pitch
    wd = LAST if i == NW - 1 else pitch + .35
    f = np.linspace(0, 1, 9)
    top = 26.2 + 1.35 * (1 - f) + .45 * np.sin(np.pi * f ** .7)  # high in front, falls to the next one
    rows = [np.column_stack([np.full(65, x0 + wd * f_), yy, t_ + bow]) for f_, t_ in zip(f, top)]
    loft("roof", *rows, closed=False)
    nose = rows[0] - [0, 0, .34]
    loft("edge", nose, rows[0], closed=False)
    back = nose + [.35, 0, -1.2]
    loft("shade", back, nose, closed=False)
    for e in (0, -1):  # the two tips: a thin wing seen in section
        t_ = np.array([r_[e] for r_ in rows])
        b_ = np.column_stack([t_[:, 0], t_[:, 1], np.minimum(t_[:, 2] - .30, 26.9 + 0 * f)])
        loft("edge", b_, t_, closed=False)
    boxes("steel", [(x0 + wd * .5, g * (BY - .6), ZR) for g in (-1, 1)], [(1, 0)] * 2, (.7, .7, 26.4 - ZR))
loft("dark", rect(1, 1, 0) * 0 + [[XO + 1, -SPAN + 3.2, 26.2], [XI - .6, -SPAN + 3.2, 26.2], [XI - .6, SPAN - 3.2, 26.2], [XO + 1, SPAN - 3.2, 26.2]],
     rect(1, 1, 0) * 0 + [[XO + 1, -SPAN + 3.2, ZR + .1], [XI - .6, -SPAN + 3.2, ZR + .1], [XI - .6, SPAN - 3.2, ZR + .1], [XO + 1, SPAN - 3.2, ZR + .1]])
for g in (-1, 1):  # the rails they roll on
    boxes("strip", [((XO + A3) / 2, g * (BY - q), ZR) for q in (.9,)], [(1, 0)], (A3 - XO, .16, .2))

# ------------------------------------------------------------- outside: galleries one above the other, slender columns
D1, D2, D3 = 5.6, 11.2, 16.4
loft("dark", R(-4, 0), R(-4, 21.3), R(-1.3, 21.3), R(-1.3, ZR - .6))  # the top steps back: the stands run on under the roof
loft("window", R(-1.2, .8), R(-1.2, D1 - .5))
loft("window", R(-.8, D1 + .1), R(-.8, D2 - .5))
loft("glass", R(-1.2, D2 + .2), R(-1.2, D3 - .4))
loft("louvre", R(-.5, D3 + .2), R(-.5, 21.4))
loft("dark", R(-.5, 21.4), R(-3, 21.4))
loft("plinth", R(-.9, 0), R(-.9, .8), R(-1.2, .8))
for h in (D1, D2, D3):
    loft("deck", R(-3, h), R(.5, h), R(.5, h - .55), R(-3, h - .55))
for h in np.arange(D3 + .55, 21.4, .62):
    loft("mullion", R(-.42, h), R(-.42, h + .13), R(-.5, h + .13))


def around(step, o):
    """Points round the outline, evenly spaced, for uprights."""
    nx, ny = round(2 * BX / step), round(2 * BY / step)
    X, Y = np.linspace(-BX - o, BX + o, nx + 1) + CX, np.linspace(-BY - o, BY + o, ny + 1)
    return np.concatenate([np.column_stack([X, np.full(len(X), g * (BY + o))]) for g in (-1, 1)]
                          + [np.column_stack([np.full(len(Y), CX + g * (BX + o)), Y]) for g in (-1, 1)])


def posts(mat, o, step, h0, h1, r, sides=6):
    q = around(step, o)
    tubes(mat, np.stack([np.column_stack([q, np.full(len(q), h)]) for h in (h0, h1)], 1), r, sides)


posts("mullion", -1.15, 2.2, .8, D1 - .5, .07)
posts("mullion", -.75, 2.2, D1, D2 - .5, .07)
posts("mullion", -1.15, 2.2, D2, D3 - .5, .06)
posts("deck", .15, 8.8, 0, ZR - .5, .24, 10)
for o, hs in ((-1.15, (2.9,)), (-.75, (D1 + 1.7, D1 + 3.3))):
    for h in hs:
        loft("mullion", R(o + .04, h), R(o + .04, h + .14), R(o - .06, h + .14))
for h in (D1, D2):  # railings
    path("steel", R(.4, h + 1.05), .055, closed=True, sides=5)
    posts("steel", .4, 4.4, h, h + 1.05, .04, 5)

# Lamps under the rim, on the far side and at the end.
v_ = np.arange(-24, 44, 2.4)
boxes("flood", np.column_stack([v_, np.full(len(v_), B3 + .1), np.full(len(v_), ZR - .95)]), np.tile([1., 0], (len(v_), 1)), (1.3, .35, .35))

paint("stair", "#6e5638" if night else "#7a654a", .8)
paint("way", "#8b8e92", .9)
paint("hole", "#0d1512" if night else "#1c2a25", .9, spec=0)
paint("cheek", "#c3c5c8" if night else "#d6d8da", .8)
paint("clay wall", "#b5522c", .8)
paint("tech", "#868c96" if night else "#8a929e", .8, spec=.1)
paint("strip", "#aab1bc" if night else "#c3c9d1", .7, spec=.15)
paint("louvre", "#6d7582" if night else "#8b94a1", .6)
paint("shade", "#20242c" if night else "#5b626d", .9, spec=0)
paint("lip", "#8e9cb4" if night else "#b4bfcc", .8, spec=.1)
paint("edge", "#f2f5f9", .7)
paint("deck", "#cfd5dd" if night else "#d3d8df", .7)
paint("mullion", "#8d94a0" if night else "#b9c0c9", .5)
paint("band", "#0b4a33", .5, "#0b5a3c", .5 if night else 0)
paint("parapet", "#c9cbce" if night else "#d9dbdd", .7)
paint("ribbon", "#e4e2dc", .5, "#ffe6c2", .72 if night else 0)
paint("board", "#11684a", .6, "#11704e", .9 if night else 0)
paint("flood", "#f2f5f9" if night else "#98a4b3", .5, "#f2f8ff", 6 if night else 0)

# ------------------------------------------------------------- ground: light only, never seen; the shadow is drawn on the picture
G = 160.
kit.add("plaza", [(-G, -G, -.02), (G, -G, -.02), (G, G, -.02), (-G, G, -.02)], [(0, 1, 2, 3)])
kit.flush()
bpy.data.objects["plaza"].visible_camera = False
lights(night, (52, 32), 22, .22)
feet = [([R(0, 0)[:, :2]], .7, .65), ([R(.8, 0)[:, :2]], 2.1, .48)]
H = round(W * .785)
S = W / 1600 * 10.1
kit.shoot(f"chatrier-{light}-{state}", W, H, S, (W * .5185, H * .572), int(sys.argv[4]) if len(sys.argv) > 4 else 48, feet)
