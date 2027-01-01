"""Court Rainier III, Monte-Carlo: python montecarlo.py empty|full|up|map live|day [width] [samples].  x: along the court, y: across. Metres.
Three straight temporary stands wrapped in blue-green cloth, open corners between them; on the hill side the boxes and the clubhouse."""
import sys

import bpy
import numpy as np

import courts
import crowd
import kit
from kit import boxes, carpet, lin, loft, paint, path, picture, strip, tubes
from look import lights, mats

state, light = sys.argv[1:3]
night = light == "live"
W = int(sys.argv[3]) if len(sys.argv) > 3 else 800
kit.start(night)
kit.POSE = state
S0 = 13.0
GREEN, BLUE = "#195640" if night else "#1c5f48", "#3a5c96" if night else "#345a93"
mats(night, seat=GREEN, under="#123f31", band="#0b4a33", glow="#fff0cf")

# ------------------------------------------------------------- clay: court 1.3 times too big, on purpose
K = 1.30
FX, FY = 24.6, 15.0
c = courts.paint("clay", "#ca5e30", "#b54e27")  # the floor of round 4: 41.2 x 23.6 m, 100 points a metre
mx, my = round((courts.W - FX / K) * courts.PX), round((courts.H - FY / K) * courts.PX)
c = c[my:-my, mx:-mx][::-1].astype(float)  # first line = far side
c = np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
h_, w_ = c.shape[:2]
x, y = np.meshgrid(((np.arange(w_) + .5) / w_ * 2 - 1) * FX, (1 - (np.arange(h_) + .5) / h_ * 2) * FY)
u, v = x / K, y / K
if night:  # the same floor, lit: soft pools of the floodlights, no flat glow
    calm = lin("#c2582b")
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


# ------------------------------------------------------------- one straight stand
def rect(ax, ay, h):
    return np.array([(ax, ay, h), (-ax, ay, h), (-ax, -ay, h), (ax, -ay, h)], float)


WALL = 1.5
loft("band", rect(FX, FY, 0), rect(FX, FY, WALL), rect(FX + 1.0, FY + 1.0, WALL), rect(FX + 1.0, FY + 1.0, 0))
path("glowband", rect(FX + .04, FY + .04, WALL + .04), .10, closed=True, sides=6)
for g in (-1, 1):  # plain boards
    for xb in (-14, 14):
        boxes("board", [(xb, g * (FY - .04), .3)], [(1, 0)], (3.8, .06, .95))

# Seen from the air the stands are pale grey: white shirts and faces over dark green seats, with dark touches.
CROWD = [("#e0dfe1", 28), ("#c3c1c9", 21), ("#f5f3f0", 16, .4), ("#a3a2ae", 15), ("#6b7180", 7), ("#3f6456", 6), ("#353b48", 3), ("#d6bda6", 5), ("#8fa2c2", 3),
         ("#b8604a", 1)]
SIDES = {"left": (np.array([-1., 0]), np.array([0., 1])), "right": (np.array([1., 0]), np.array([0., 1])),
         "near": (np.array([0., -1]), np.array([1., 0])), "far": (np.array([0., 1]), np.array([1., 0]))}


def put(side, s, d, h):
    """s: along the stand, d: distance from the middle of the court, h: height."""
    out, al = SIDES[side]
    s, d, h = np.broadcast_arrays(np.asarray(s, float), np.asarray(d, float), np.asarray(h, float))
    return np.column_stack([s.ravel()[:, None] * al + d.ravel()[:, None] * out, h.ravel()])


def quad(mat, side, *corners):
    kit.add(mat, put(side, *zip(*corners)), [tuple(range(len(corners)))])


def stand(side, s0, s1, d0, d1, z0, z1, stairs, seat, level, lit, back="cloth", foot=0., rail=1.0, sides=(True, True)):
    """Rows from (d0, z0) to (d1, z1), s0..s1 wide. level: heights in the whole stand; lit: brightness of the first and last row at night."""
    rows = round((d1 - d0) / .40)
    dd, dz = (d1 - d0) / rows, (z1 - z0) / rows
    i = np.arange(rows)
    for k in i:
        a, h = d0 + k * dd, z0 + k * dz
        kit.add("step", put(side, *zip((s0, a, h - dz), (s1, a, h - dz), (s1, a, h), (s0, a, h), (s1, a + dd, h), (s0, a + dd, h))), [(0, 1, 2, 3), (3, 2, 4, 5)])
    wide = .43
    m = int((s1 - s0 - .5) / wide)
    s = (s0 + s1) / 2 + (np.arange(m) - (m - 1) / 2) * wide
    s = s[np.abs(s[:, None] - np.array(stairs + [1e6])[None]).min(1) > .5]
    k, s = np.meshgrid(i, s, indexing="ij")
    k, s = k.ravel(), s.ravel()
    at = put(side, s, d0 + (k + .55) * dd, z0 + k * dz)
    out, al = SIDES[side]
    box = (wide * .8, dd * .6, .30)
    boxes("seat" if seat == GREEN else "seat blue", at, np.tile(al, (len(at), 1)), box)
    t = k / (rows - 1)
    f = lit[0] + (lit[1] - lit[0]) * t if night else 1.03 - .06 * t
    crowd.crowd(at, -out, wide, seat, None, level[0] + (level[1] - level[0]) * t, state, box, family=FAMILY, person=4.4 / S0, light=f, patch=1.3, shade="#1b2a26")
    for v in stairs:
        boxes("stair", put(side, np.full(rows, v), d0 + (i + .5) * dd, z0 + i * dz - .02), np.tile(al, (rows, 1)), (.75, dd, .12))
    top, r = z1 - dz, rail
    e = d1 + .35
    if back:  # cloth on the back and on the sides, a thin pale edge on top
        quad(back, side, (s0, e, foot), (s1, e, foot), (s1, e, top + r), (s0, e, top + r))
        quad(back, side, (s0, e - .35, top), (s1, e - .35, top), (s1, e - .35, top + r), (s0, e - .35, top + r))
        for g, on in zip((s0, s1), sides):
            q = g + (-.2 if g == s0 else .2)
            if on:
                for x_ in (g, q):
                    quad(back, side, (x_, d0, foot), (x_, e, foot), (x_, e, top + r), (x_, d0, z0 + r * .8))
                quad(back, side, (g, d0, foot), (q, d0, foot), (q, d0, z0 + r * .8), (g, d0, z0 + r * .8))
                path("trim", put(side, *zip(((g + q) / 2, d0, z0 + r * .8), ((g + q) / 2, e, top + r))), .11, sides=5)
        path("trim", put(side, *zip((s0 - .1, e - .17, top + r), (s1 + .1, e - .17, top + r))), .17, sides=5)
        for x_ in np.arange(s0 + 3, s1 - 1, 3.0):  # seams of the panels
            quad("fold", side, (x_ - .05, e + .03, foot), (x_ + .05, e + .03, foot), (x_ + .05, e + .03, top + r - .1), (x_ - .05, e + .03, top + r - .1))


WARM = [1.10, .97, .84] if night else [1, 1, 1]
code = lambda c: "#" + "".join(f"{round(255 * (v * 12.92 if v < .0031 else 1.055 * v ** (1 / 2.4) - .055)):02x}" for v in np.clip(c, 0, 1))
FAMILY = [(code(lin(c) * WARM), *more) for c, *more in CROWD]

EX, EY = FX + 1.0, FY + 1.0  # where the stands begin
ZA, ZB = 11.6, 15.6
for side, lit in (("left", (1.05, .80, .72)), ("right", (1.08, .84, .74))):
    stand(side, -EY - 2.0, EY + 3.5, EX, EX + 15, WALL + .3, ZA, [-9, 0, 9], GREEN, (0, .68), lit[:2])
    stand(side, -EY + 4.0, EY + 3.5, EX + 15.36, EX + 21, ZA + .3, ZB, [0, 9], BLUE, (.72, 1), lit[1:])  # the upper block is narrower: a notch in the outline
stand("near", -EX + 1.5, EX - 1.5, EY, EY + 13.5, WALL + .3, 8.9, [-16, -8, 0, 8, 16], GREEN, (0, .75), (.95, .68))

# ------------------------------------------------------------- the hill side: boxes in blocks, a wall with orange blinds, a second row of boxes, white awnings
Y0, X0, X1 = EY, -EX + 1.0, EX - 1.0
cuts = np.linspace(X0, X1, 8)
for a, b in zip(cuts[:-1], cuts[1:]):
    stand("far", a + .55, b - .55, Y0, Y0 + 7.5, WALL + .3, 6.0, [], GREEN, (0, .45), (1.0, .85), back=None)
for v in cuts:  # pale steps between the blocks
    n_ = 18
    k = np.arange(n_)
    boxes("stone", put("far", np.full(n_, v), Y0 + (k + .5) * 7.5 / n_, 0 * k), np.tile([1., 0], (n_, 1)), np.column_stack([np.full(n_, 1.15), np.full(n_, 7.5 / n_), WALL + .3 + k * 4.2 / n_]))
YA = Y0 + 7.5
XA, XB = X0 - 1.5, X1 + 4
box3 = lambda mat, x0, x1, y0, y1, z0, z1: boxes(mat, [((x0 + x1) / 2, (y0 + y1) / 2, z0)], [(1, 0)], (x1 - x0, y1 - y0, z1 - z0))
box3("stone", X0 - .5, X1 + .5, YA, YA + 2.2, 0, 6.0)
box3("salmon", XA, XB, YA + 2.2, YA + 9.5, 0, 9.0)
box3("shadow", XA + 1, XB - 1, YA + 2.1, YA + 2.2, 6.1, 8.2)
box3("trim2", XA - .2, XB + .2, YA + 1.7, YA + 2.3, 8.6, 9.3)
for a in np.linspace(XA + 2.5, XB - 2.5, 11):  # the blinds, let down over the boxes
    v = [(a - 1.95, YA + 2.15, 8.6), (a + 1.95, YA + 2.15, 8.6), (a + 1.95, YA + .5, 7.3), (a - 1.95, YA + .5, 7.3), (a + 1.95, YA + .5, 6.95), (a - 1.95, YA + .5, 6.95)]
    kit.add("blind", v, [(0, 1, 2, 3), (3, 2, 4, 5)])
YB = YA + 2.5
for a, b in ((XA + .6, -13), (-12, 1.5), (2.5, 15), (16, XB - .6)):
    stand("far", a, b, YB, YB + 4.4, 9.3, 11.6, [], GREEN, (.5, .75), (.85, .7), back=None)
box3("salmon", XA, XB, YB + 4.4, YB + 7.4, 0, 11.6)
for a, b in ((-23.5, -12.5), (-8, 17.5), (18.2, 27)):  # white awnings
    y0, y1 = YB + 1.9, YB + 7.2
    v = [(a, y0, 13.5), (b, y0, 13.5), (b, y1, 15.0), (a, y1, 15.0), (a, y0, 13.0), (b, y0, 13.0), (a, y1, 14.5), (b, y1, 14.5)]
    kit.add("awning", v, [(0, 1, 2, 3), (4, 5, 1, 0), (6, 4, 0, 3), (5, 7, 2, 1)])
    for x_ in np.linspace(a, b, max(3, round((b - a) / 4.2) + 1))[1:-1]:
        strip("fold2", [(x_, y0, 13.5)], [(x_, y1, 15.0)], .10, .04)
    for x_ in np.linspace(a + .1, b - .1, max(2, round((b - a) / 8) + 1)):
        tubes("steel", [((x_, y0 + .1, 9.3), (x_, y0 + .1, 13.2))], .07, 6)

# ------------------------------------------------------------- the clubhouse: long and low, two steps of terracotta roofs over a band of windows
C0, C1, YC = -24., 31., YB + 7.4


def tiles(x0, x1, y0, y1, h0, h1, ends=True):
    """One slope of tiles that rises from y0 to y1, with its lines."""
    kit.add("tile", [(x0, y0, h0), (x1, y0, h0), (x1, y1, h1), (x0, y1, h1)], [(0, 1, 2, 3)])
    kit.add("trim2", [(x0, y0, h0 - .35), (x1, y0, h0 - .35), (x1, y0, h0), (x0, y0, h0)], [(0, 1, 2, 3)])
    X = np.arange(x0 + .4, x1, .8)
    strip("tileline", np.column_stack([X, np.full(len(X), y0), np.full(len(X), h0)]), np.column_stack([X, np.full(len(X), y1), np.full(len(X), h1)]), .13, .04)


box3("rock", C0 - 1.5, C1 + 1.5, YC - .1, YC + 13, 0, 9.2)
box3("salmon", C0, C1, YC, YC + 12, 9.2, 13.6)
box3("trim2", C0 - .5, C1 + .5, YC - .6, YC + 12.4, 12.9, 13.5)
box3("window", C0 + 2.5, C1 - 2.5, YC + 1.9, YC + 2.0, 13.6, 16.2)
box3("salmon", C0 + 1, C1 - 1, YC + 2.0, YC + 12, 13.5, 16.6)
tiles(C0, C1, YC + .6, YC + 3.6, 16.2, 17.4)
box3("salmon", C0 + 3, C1 - 3, YC + 3.5, YC + 11.5, 16.4, 19.6)
box3("window", C0 + 3.8, C1 - 3.8, YC + 3.4, YC + 3.5, 17.7, 19.3)
X = np.arange(C0 + 6, C1 - 4, 2.7)
boxes("salmon", np.column_stack([X, np.full(len(X), YC + 3.36), np.full(len(X), 17.5)]), np.tile([1., 0], (len(X), 1)), (.4, .12, 2.0))
X = np.arange(C0 + 5, C1 - 3, 4.4)
boxes("salmon", np.column_stack([X, np.full(len(X), YC + 1.86), np.full(len(X), 13.5)]), np.tile([1., 0], (len(X), 1)), (.5, .3, 2.8))
R0, R1, Q0, Q1 = C0 + 2, C1 - 2, YC + 2.5, YC + 12.5  # hip roof
e_ = [(R0, Q0, 19.6), (R1, Q0, 19.6), (R1, Q1, 19.6), (R0, Q1, 19.6)]
r0, r1 = (R0 + 5, (Q0 + Q1) / 2, 21.6), (R1 - 5, (Q0 + Q1) / 2, 21.6)
kit.add("tile", [e_[0], e_[1], r1, r0], [(0, 1, 2, 3)]); kit.add("tile", [e_[2], e_[3], r0, r1], [(0, 1, 2, 3)])
kit.add("tile", [e_[1], e_[2], r1], [(0, 1, 2)]); kit.add("tile", [e_[3], e_[0], r0], [(0, 1, 2)])
loft("trim2", np.array(e_), np.array(e_) - [0, 0, .4])
for x_ in np.arange(R0 + .4, R1, .8):
    c = min((x_ - R0) / 5, (R1 - x_) / 5, 1)
    strip("tileline", [(x_, Q0, 19.6)], [(x_, Q0 + 5 * c, 19.6 + 2 * c)], .13, .04)
for y_ in np.arange(Q0 + .4, Q1, .8):
    c = 1 - abs(y_ - (Q0 + Q1) / 2) / 5
    strip("tileline", [(R0, y_, 19.6)], [(R0 + 5 * c, y_, 19.6 + 2 * c)], .13, .04)
for x_ in np.arange(R0 + .4, R1, .8):
    c = min((x_ - R0) / 5, (R1 - x_) / 5, 1)
    strip("tileline", [(x_, Q1, 19.6)], [(x_, Q1 - 5 * c, 19.6 + 2 * c)], .13, .04)
path("tile", [e_[0], r0, r1, e_[1]], .16, sides=6)


def arch(a, b, foot, wide_, high, mat="window", frame="trim2"):
    a, b = np.asarray(a, float), np.asarray(b, float)
    s_, t_ = np.array([-b[1], b[0]]), np.linspace(0, np.pi, 9)
    for m, grow, out in ((frame, .22, .05), (mat, 0, .10)):
        r_ = wide_ / 2 + grow
        o_ = [(r_, foot)] + [(r_ * np.cos(q), foot + high - wide_ / 2 + r_ * np.sin(q)) for q in t_] + [(-r_, foot)]
        kit.fill(m, np.array([(*(a + s_ * x_ + b * out), h_) for x_, h_ in o_]))


for y_ in np.arange(YC + 2, YC + 12, 3.2):  # the end one sees from the left
    arch((C0, y_), (-1, 0), 9.6, 1.5, 2.7)
# A little tower with a tiled hat at the left end of the boxes, as in the photos.
TX, TY, TH = XA - 2.2, YA + 6, 14.0
box3("salmon", TX - 2, TX + 2, TY - 2, TY + 2, 0, TH)
for h_ in (6.5, 10.6):
    arch((TX, TY - 2), (0, -1), h_, 1.1, 2.0)
    arch((TX - 2, TY), (-1, 0), h_, 1.1, 2.0)
hat = np.array([(TX + a * 2.5, TY + b * 2.5, TH) for a, b in ((1, 1), (-1, 1), (-1, -1), (1, -1))])
kit.add("tile", np.vstack([hat, [(TX, TY, TH + 1.7)]]), [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)])
loft("trim2", hat, hat - [0, 0, .35])

# ------------------------------------------------------------- the floor in the open corners: pale paving and steps, cypresses
LX, NY = EX + 21.35, EY + 13.85
floor = [(-EX, -EY), (-EX + 1.3, -NY), (-EX - 1, -NY), (-EX - 15.4, -EY - 2.2), (-EX - 15.4, -EY + 4), (-LX, -EY + 4), (-LX, EY + 5), (-EX - 9, YB + 7.4), (C0 - 1.5, YC + 12.9), (C1 + 1.5, YC + 12.9),
         (EX + 9, YB + 7.4), (LX, EY + 5), (LX, -EY + 4), (EX + 15.4, -EY + 4), (EX + 15.4, -EY - 2.2), (EX + 1, -NY), (EX - 1.3, -NY), (EX, -EY)]
P = np.array(floor)
for q in (P[[0, 1, 2, 3]], P[[14, 15, 16, 17]], np.array([(-LX, EY + 3), (-LX, EY + 5), (-EX - 9, YB + 7.4), (-EX + 6, YB + 7.4), (-EX + 6, EY), (-EX, EY + 3)]),
          np.array([(EX, EY + 3), (EX - 6, EY), (EX - 6, YB + 7.4), (EX + 9, YB + 7.4), (LX, EY + 5), (LX, EY + 3)])):
    low, high_ = np.column_stack([q, np.full(len(q), 0.)]), np.column_stack([q, np.full(len(q), WALL)])
    loft("rock", low, high_)
    kit.fill("stone", high_)
for g in (-1, 1):  # broad steps up the hill, between the end stands and the boxes
    for k in range(14):
        y0 = EY + 4.2 + k * .75
        x0, x1 = EX - .6, EX + 13 - k * .45
        box3("stone" if k % 2 else "stone2", *sorted((g * x0, g * x1)), y0, y0 + (.75 if k < 13 else 4), 0, WALL + .45 * (k + 1))


def cypress(x, y, z0, high, r):
    t_ = np.arange(10) / 10 * 2 * np.pi
    prof = [(0, .35), (.12, .8), (.35, 1.), (.6, .82), (.82, .45), (1, .03)]
    loft("tree", *[np.column_stack([x + r * w_ * np.cos(t_ + 6 * h_), y + r * w_ * np.sin(t_ + 6 * h_), np.full(10, z0 + high * h_)]) for h_, w_ in prof])


for x_, y_, h_ in ((-EX - 2.6, -EY - 5.0, 8.5), (-EX - 5.0, -EY - 4.0, 7), (EX + 2.6, -EY - 5.2, 9), (EX + 5.4, -EY - 4.0, 7), (-EX - 7, EY + 13.6, 7.5), (EX + 5, EY + 14.5, 8)):
    cypress(x_, y_, WALL if y_ < 0 else 5.5, h_, 1.05)

# ------------------------------------------------------------- tall slim masts
for x_, y_, z_, h_, g in ((-EX - 1.2, -EY - 2.6, WALL, 25, 1), (EX + 1.2, -EY - 2.6, WALL, 25, 1), (-11, YB + 7.0, 11.6, 27, -1), (19, YB + 7.0, 11.6, 27, -1)):
    for a, b in ((-.3, -.3), (.3, -.3), (0, .35)):
        tubes("steel", [((x_ + a, y_ + b, z_), (x_ + a * .5, y_ + b * .5, h_))], .075, 6)
    hz = np.arange(z_ + 1, h_, 1.3)
    tubes("steel", [((x_ - .28, y_ - .25, v), (x_ + .28, y_ - .25, v + .65)) for v in hz] + [((x_ + .28, y_ - .25, v + .65), (x_ - .28, y_ - .25, v + 1.3)) for v in hz], .035, 5)
    boxes("flood", [(x_ + q, y_ + g * .5, h_ + v) for q in (-1.05, 0, 1.05) for v in (-1.0, 0)], [(1, 0)] * 6, (.85, .3, .75))


# Five red and white flags of Monaco on the edge of the right stand.
for y_ in np.linspace(-EY + 6, EY + 1, 5):
    x_, z_ = EX + 21.5, ZB + 1
    tubes("steel", [((x_, y_, z_ - 1.5), (x_, y_, z_ + 5.2))], .07, 6)
    for m_, h_ in (("flag red", z_ + 4.2), ("flag white", z_ + 3.3)):
        t_ = np.linspace(0, 2.7, 7)
        w_ = .16 * np.sin(t_ * 2.6)
        for a in range(6):
            kit.add(m_, [(x_ + t_[a], y_ + w_[a], h_), (x_ + t_[a + 1], y_ + w_[a + 1], h_), (x_ + t_[a + 1], y_ + w_[a + 1], h_ + .9), (x_ + t_[a], y_ + w_[a], h_ + .9)], [(0, 1, 2, 3)])


def hold(name, color, dark, power, rough=.85):
    """A colour that stays itself at night, when the light of the sky is blue: a little light of its own."""
    paint(name, dark if night else color, rough, dark, power if night else 0, spec=.08)


hold("cloth", "#2b7f9b", "#2485a3", .16)
hold("fold", "#246d86", "#1d6f8a", .10)
hold("tile", "#c96f48", "#c9643a", .17)
hold("tileline", "#a9553a", "#9c4527", .10)
hold("salmon", "#dda983", "#d99a6d", .17)
hold("trim2", "#d99a5a", "#d8954f", .22)
hold("blind", "#eba033", "#eb9c2c", .45)
hold("awning", "#f4f4f2", "#f6e6cc", .34)
hold("flag red", "#d8283a", "#d8283a", .35)
hold("flag white", "#ffffff", "#ffffff", .30)
hold("fold2", "#cfd2d4", "#b9b6b0", .10)
hold("stone", "#dccfb8", "#c9b799", .10)
hold("stone2", "#cbbda4", "#b8a688", .08)
hold("rock", "#c9b595", "#b59d7c", .12)
hold("tree", "#2f5a34", "#285a33", .06)
paint("trim", "#dfe6e8" if night else "#eef3f4", .6, "#dff2f6", .35 if night else 0)
paint("seat blue", BLUE, .7, spec=.2)
paint("stair", "#4f6f63" if night else "#6f8c80", .8)
paint("shadow", "#1c1a18" if night else "#4a3f36", .9, "#ffbf7a", .30 if night else 0)
paint("window", "#2a2520" if night else "#46525c", .3, "#ffd49a", .85 if night else 0)
paint("board", "#16805a", .6, "#168a60", .8 if night else 0)
paint("flood", "#f2f5f9" if night else "#aab3bd", .5, "#f2f8ff", 6 if night else 0)

# ------------------------------------------------------------- ground: light only, never seen; the shadow is drawn on the picture
G = 160.
kit.add("plaza", [(-G, -G, -.02), (G, -G, -.02), (G, G, -.02), (-G, G, -.02)], [(0, 1, 2, 3)])
kit.flush()
bpy.data.objects["plaza"].visible_camera = False
lights(night, (52, 32), 22, .22)
grow = lambda k_: P.mean(0) + (P - P.mean(0)) * k_
feet = [([grow(1.)], .7, .65), ([grow(1.012)], 2.1, .48)]
H = round(W * .785)
kit.shoot(f"montecarlo-{light}-{state}", W, H, W / 1600 * S0, (W * .512, H * .630), int(sys.argv[4]) if len(sys.argv) > 4 else 48, feet)
