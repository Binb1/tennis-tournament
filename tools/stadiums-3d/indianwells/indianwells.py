"""Stadium 1, Indian Wells Tennis Garden: open octagon, dark green seats, sand buildings with terracotta roofs, white sails."""
import numpy as np

import kit
from base import *
from kit import Poly, boxes, fill, loft, paint, path, strip, tubes, z

SEAT = both("#1f6a50", "#205743")
kit.PERSON = .461
kit.crowd.SKIN = "#b9b3a6"
kit.FAMILY = [("#14553d", 27), ("#1f8059", 24), ("#0b2a20", 18), ("#e4e1d8", 12, .9), ("#d9bd92", 9, .7), ("#c8683f", 4, .6), ("#4a55b0", 3), ("#10201c", 3)]
begin(SEAT, "#143a2d", both("#1c5a45", "#1f5a45"), "#dff5ea")
court("hard", both("#38439a", "#434eae"), both("#2f7350", "#3f8a60"))

GX, GY = 23.3, 7.
yard = Poly(FX, FY, 5., gx=GX, gy=GY, n=81)
straight(yard, (-GX, -GX / 3, 0, GX / 3, GX))
border(yard)
side = lambda *ks: np.concatenate([np.nonzero(yard.side == k)[0] for k in ks])
M, DS, RS, seat = 30, 13.3 / 30, 8. / 30, .36
foot = FY + 1.6 + DS * .05
write = kit.words("INDIAN WELLS", foot + 7.5 * DS, 14.7 * DS, 15, seat)
print("word", write.width, "of", 2 * GX)
kit.stand(yard, 1.6, 1.9, M + 2, DS, RS, "seat", "stair", "step", places(yard, [-GX, GX], [-GY, 0, GY]), gap=.73, wide=seat, rise_seat=.22,
          write=write, letters="letters", people=SEAT, levels=(0, .45))
d1, h1 = 1.6 + M * DS, 1.9 + M * RS  # 14.9, 9.9

# Between the tiers: a line of shade and a white parapet. The upper tier stands on seven sides; the eighth is the entrance.
HIGH = side(7, 0, 1, 2, 3, 4, 5)
d2, h2, UN = d1 + .7, h1 + 1.7, 27
UD, UR = 16.6 / UN, 13. / UN
h_ = lambda d: h2 + (d - d2) * UR / UD
loft("dark", yard.at(d1 + 1.1, h1 - .2)[HIGH], yard.at(d1 + 1.1, h1 + 1.)[HIGH], closed=False)
loft("parapet", yard.at(d1 + .45, h1 + .9)[HIGH], yard.at(d1 + .45, h1 + 1.9)[HIGH], yard.at(d1 + .7, h1 + 1.9)[HIGH], yard.at(d1 + .7, h1 + .9)[HIGH], closed=False)
kit.stand(yard, d2, h2, UN, UD, UR, "seat", "stair", "step", places(yard, [-GX, -GX / 3, GX / 3, GX], [-GY, GY], (-.4, .4)), gap=.73, wide=seat, rise_seat=.22,
          people=SEAT, levels=(.5, 1), keep=HIGH)
d3, h3 = d2 + UN * UD, h2 + UN * UR
GZ = -3.
DECK = 9.6  # the terraces round the bowl
back = h3 - .4 - (d3 + .3 - np.linspace(d1 + .4, d3 - .1, 12)) / 3.5 * (h3 - .8 - DECK)  # the glass leans: the end wall stays behind it
for ends in (HIGH[0], HIGH[-1]):
    cap("sandlight", yard, ends, d1 + .4, h2 - .3, d3 - .1, h3, np.maximum(back, DECK - .5), 1.1, .5)
loft("parapet", yard.at(d3, h3 - UR)[HIGH], yard.at(d3, h3 + 1.2)[HIGH], yard.at(d3 + .5, h3 + 1.2)[HIGH], yard.at(d3 + .5, h3 - .8)[HIGH], closed=False)
path("glowrim", yard.at(d3 + .25, h3 + 1.25)[HIGH], .1, sides=6)
# the back of the upper tier: dark green slats behind white raking frames
loft("back", yard.at(d3 + .3, h3 - .8)[HIGH], yard.at(d3 - 3.2, DECK)[HIGH], closed=False)
for g in (.33, .66):
    path("frame", yard.at(d3 + .4 - 3.4 * g, h3 - .8 + (DECK - h3 + .8) * g)[HIGH], .11, sides=6)
for k in (7, 0, 1, 2, 3, 4, 5):
    ids = side(k)
    for i in ids[np.linspace(0, len(ids) - 1, 9).round().astype(int)]:
        tubes("frame", [(yard.at(d3 + .45, h3 - .5)[i], yard.at(d3 - 2.9, DECK)[i])], .2, 6)
        tubes("frame", [(yard.at(d3 + .45, h3 - .5)[i], yard.at(d3 + .45, h3 + 1.2)[i])], .12, 6)

# ------------------------------------------------------------- the buildings round it: terraces, sand walls, terracotta roofs
OUT = 41.5
ALL = np.arange(len(yard.core))
IN6 = 33.  # the entrance steps back between two wings
low = side(7, 0, 1, 2, 3, 4, 5)
loft("terrace", yard.at(d1 + 1.2, DECK)[low], yard.at(OUT, DECK)[low], closed=False)


def wall(ids, d, top, foot, mat="sand", n=8, rows=2, off=0.):
    a, b = yard.at(d, 0)[ids[0]], yard.at(d, 0)[ids[-1]]
    a, b = a + (b - a) * off, b - (b - a) * off
    u = (b - a) / np.linalg.norm(b - a)
    out = np.array([u[1], -u[0], 0])
    loft(mat, np.array([a, b]) + [0, 0, foot], np.array([a, b]) + [0, 0, top], closed=False)
    loft("cornice", np.array([a, b]) + out * .3 + [0, 0, top - .1], np.array([a, b]) + out * .3 + [0, 0, top + .9], np.array([a, b]) - out * .3 + [0, 0, top + .9], np.array([a, b]) - out * .3 + [0, 0, top - .1], closed=False)
    c = a + (b - a) * ((np.arange(n) + .5) / n)[:, None] + out * .02
    boxes("window", c + [0, 0, top - 3.6], np.tile(u[:2], (n, 1)), (1.7, .16, 2.0))
    boxes("cornice", c + [0, 0, top - 4.0], np.tile(u[:2], (n, 1)), (2.2, .4, .25))
    if rows > 1:
        boxes("window", c + [0, 0, foot + .2], np.tile(u[:2], (n, 1)), (2.6, .16, 4.0))
        loft("cornice", np.array([a, b]) + out * .25 + [0, 0, foot + 5.1], np.array([a, b]) + out * .25 + [0, 0, foot + 5.5], np.array([a, b]) + [0, 0, foot + 5.5], closed=False)
    return a, b, u, out


for k in (7, 0, 1, 2, 3, 4, 5):
    wall(side(k), OUT, DECK, GZ, n=11 if k % 2 == 0 else 7)


def hip(c, u, size, foot, top, over=.9, rise=3.2):
    """A block with a terracotta hipped roof. c: middle, u: flat direction of the long side."""
    u = np.asarray(u, float)[:2] / np.linalg.norm(u[:2])
    v = np.array([-u[1], u[0]])
    L, D_ = size
    q = lambda l, d, h: np.array([[*(np.asarray(c)[:2] + u * s * l / 2 + v * t * d / 2), h] for s, t in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    loft("sandlight", q(L, D_, foot), q(L, D_, top))
    loft("cornice", q(L + over, D_ + over, top - .5), q(L + 2 * over, D_ + 2 * over, top))
    r = max(L - D_, .4)
    eave, ridge = q(L + 2 * over, D_ + 2 * over, top), q(r, .05, top + rise)
    loft("tile", eave, ridge)
    for i in range(4):  # courses of tiles, ridges
        a, b, c_, d_ = eave[i], eave[(i + 1) % 4], ridge[i], ridge[(i + 1) % 4]
        for g in (.25, .5, .75):
            tubes("tileline", [(a + (c_ - a) * g + [0, 0, .03], b + (d_ - b) * g + [0, 0, .03])], .05, 4)
        tubes("tileline", [(a, c_)], .12, 5)
    tubes("tileline", [(ridge[0], ridge[1])], .12, 5)  # closes the roof at the top
    for s, t, w_, l_ in ((u, -v, L, D_), (u, v, L, D_), (v, -u, D_, L), (v, u, D_, L)):
        n = max(1, int(w_ / 4)) if rise > 2 else 0
        p = np.asarray(c)[:2] + t * (l_ / 2 + .02) + s * ((np.arange(n) + .5) / n - .5)[:, None] * w_
        boxes("window", np.column_stack([p, np.full(n, top - 3.6)]), np.tile(s, (n, 1)), (1.5, .16, 2.0))


# the entrance: a warm wall between two wings with tiled roofs, a pavilion in the middle, a white terrace above it
six = side(6)
loft("terrace", yard.at(d1 + 1.2, DECK)[six], yard.at(IN6, DECK)[six], closed=False)
loft("parapet", yard.at(d1 + 1.15, h1 - .5)[six], yard.at(d1 + 1.15, h1 + 1.)[six], yard.at(d1 + 2.6, h1 + 1.)[six], yard.at(d1 + 2.6, DECK)[six], closed=False)
a, b, u, out = wall(six, IN6, DECK, GZ, "warm", n=13)
mid = (a + b) / 2
for q in (0, -1):
    i = six[q]
    c = (yard.at(IN6 - 1.5, 0)[i] + yard.at(OUT, 0)[i]) / 2
    inward = u if q == 0 else -u
    hip(c + inward * 3.2, out, (12.5, 11), GZ, DECK + 5.4)
hip(mid + out * .6, u, (9, 5), GZ, DECK + 3.2, rise=2.2)
for s in (-1, 1):
    hip(mid + u * s * 17 + out * -1.2, u, (8, 4), DECK, DECK + 3., rise=1.8)
# small tiled roofs along the outer terraces, one at each corner of the octagon
for k in (1, 2, 3, 4, 5, 0):
    ids = side(k)
    p0 = yard.at(OUT - 2.6, 0)[ids[0]]
    t = yard.at(OUT, 0)[ids[-1]] - yard.at(OUT, 0)[ids[0]]
    hip(p0, t, (9, 7), GZ, DECK + 3.6, rise=2.6)
# white sails on the terraces
def sail(c, u, size, h0, h1_):
    u = np.asarray(u, float)[:2] / np.linalg.norm(np.asarray(u)[:2])
    v = np.array([-u[1], u[0]])
    t = np.linspace(-1, 1, 7)[:-1]
    sq = np.vstack([np.column_stack([t, 0 * t - 1]), np.column_stack([0 * t + 1, t]), np.column_stack([-t, 0 * t + 1]), np.column_stack([0 * t - 1, -t])])
    e = 1 - np.abs(sq).min(1)  # 0 at the corners, 1 in the middle of a side
    rings = []
    for f, g in ((1, 0), (.72, .16), (.45, .40), (.22, .70), (.05, 1)):
        p = sq * f * size / 2 * (1 - .10 * e * f)[:, None]
        rings.append(np.column_stack([np.asarray(c)[:2] + u * p[:, :1] + v * p[:, 1:], h0 + (h1_ - h0) * g + .35 * e * f]))
    loft("sail", *rings)
    tubes("frame", [((*np.asarray(c)[:2], DECK), (*np.asarray(c)[:2], h1_ + .5))], .1, 6)
    for i in (0, 6, 12, 18):
        tubes("frame", [((*rings[0][i][:2], DECK), rings[0][i])], .09, 6)


for s in (-26, -18.5, -9.5, 9.5, 18.5, 26):
    p = yard.at(25.8, 0)[six]
    sail(mid + u * s + (p[0] - a) @ out * out, u, 7.4, DECK + 2.6, DECK + 5.8)
for k in (4, 5, 7, 0):
    ids = side(k)
    A, B = yard.at(OUT - 4.6, 0)[ids[0]], yard.at(OUT - 4.6, 0)[ids[-1]]
    for f in ((.28, .44, .60, .76) if k % 2 == 0 else (.36, .52, .68)):
        if (k, f) != (5, .68) and (k, f) != (7, .36):
            sail(A + (B - A) * f, B - A, 6.6, DECK + 2.3, DECK + 5.2)

pts = [yard.at(d3 + .6, 0)[side(k)[0]] for k in (0, 1, 2, 3, 4, 5)] 
masts([p[:2] for p in pts], [h3 - .5] * 6, h3 + 8.5, [-p[:2] for p in pts])

paints(both("#123528", "#1a4334"), both("#cfcbc1", "#efece4"))
paint("sand", both("#c9a27c", "#e6c8a2"), .9, "#e0a066", both(.10, 0), spec=.1)
paint("sandlight", both("#d3bda2", "#f0e2cc"), .9, "#e0b080", both(.08, 0), spec=.1)
paint("warm", both("#d09a62", "#ecbd82"), .9, "#e8a050", both(.16, 0), spec=.1)
paint("cornice", both("#d6cbbb", "#f7efe2"), .8, spec=.1)
paint("tile", both("#b0533a", "#c4603f"), .85, "#a8442c", both(.08, 0), spec=.1)
paint("tileline", both("#8a3d2a", "#a04c32"), .9, spec=0)
paint("terrace", both("#a9a5a2", "#e4ddd2"), .9, spec=.05)
paint("sail", both("#dfe5f0", "#ffffff"), .8, "#e8efff", both(.18, 0), spec=.1)
paint("back", both("#22463a", "#2c5a49"), .85, spec=.1)
paint("frame", both("#c3cbdb", "#f3f5f7"), .6)
paint("glowrim", "#f2f5f9", .5, "#e6f0ff", both(1.1, 0))
def plan(d):
    p, q = yard.at(OUT + d, 0)[:, :2], yard.at(IN6 + d, 0)[:, :2]
    return np.vstack([p[side(7, 0, 1, 2, 3, 4, 5)], (p[six[0]] + u[:2] * 9.5), (p[six[0]] * 0 + q[six[0]] + u[:2] * (9.5 + 3.5)), q[six[-1]] - u[:2] * 13, p[six[-1]] - u[:2] * 9.5])


finish("indianwells", [([plan(0)], .7, .65), ([plan(1)], 2.1, .48)], GZ)
