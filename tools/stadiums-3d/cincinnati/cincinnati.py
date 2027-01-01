"""Center Court, Cincinnati, rebuilt in 2025: round-cornered white bands, an open bowl, the tall press tower on one end."""
import numpy as np

import kit
from base import *
from kit import Yard, boxes, fill, loft, paint, path, strip, tubes, z

SEAT = both("#2f66b4", "#2f62aa")
kit.PERSON = .395
kit.crowd.SKIN = "#aeb2ba"
kit.FAMILY = [("#17356e", 22), ("#2f6fc4", 24), ("#101d3a", 14), ("#dfe3e8", 14, .7), ("#6fa8e0", 12, .3), ("#cfc3ac", 7, .5), ("#c2473c", 4, .6), ("#1b222c", 3)]
begin(SEAT, "#1a2f5c", both("#1c3f86", "#20458c"), "#dcebff")
court("hard", both("#2a63b8", "#3a76c6"), both("#5a9a62", "#6aa872"))

R0 = 5.5
yard = Yard(FX, FY, R0, step=.5)
yard.vel, yard.wall, yard.gx = yard.nor, 1e9, FX - R0
n = len(yard.core)
border(yard)
GX = FX - R0 - .8


def spots(xs, ys, turn):
    c, m = yard.at(0), yard.nor
    flat = [np.where(m[:, 1] * g > .999, np.abs(c[:, 0] - v), 1e9).argmin() for g in (-1, 1) for v in xs]
    ends = [np.where(m[:, 0] * g > .999, np.abs(c[:, 1] - v), 1e9).argmin() for g in (-1, 1) for v in ys]
    t = np.radians([90 * k + a for k in range(4) for a in turn])
    return np.unique(flat + ends + [((m - [np.cos(a), np.sin(a)]) ** 2).sum(1).argmin() for a in t])


M, DS, RS, seat = 38, 13.3 / 38, 8. / 38, .30
foot = FY + 1.6 + DS * .05
write = kit.words("CINCINNATI", foot + 7.5 * DS, 21.7 * DS, 15, seat, track=1)
print("word", write.width, "of", 2 * GX)
kit.stand(yard, 1.6, 1.9, M + 2, DS, RS, "seat", "stair", "step", spots([-GX, GX], [-9.4, 0, 9.4], (30, 60)), gap=.73, wide=seat, rise_seat=.22,
          write=write, letters="letters", people=SEAT, levels=(0, .45))
d1, h1 = 1.6 + M * DS, 1.9 + M * RS

# the upper tier, all round but for the tower at one end
TW = 10.6
c0 = yard.at(0)
gone = (yard.nor[:, 0] > .999) & (np.abs(c0[:, 1]) <= TW)
first = np.nonzero(gone)[0]
start = max(i for i in range(n) if gone[i] and not gone[(i + 1) % n])
ring = (start + 1 + np.arange(n - gone.sum())) % n
TOWER = (ring[-1] + 1 + np.arange(gone.sum())) % n
loft("dark", yard.at(d1 + 1.1, h1 - .2)[ring], yard.at(d1 + 1.1, h1 + 1.)[ring], closed=False)
loft("parapet", yard.at(d1 + .45, h1 + .8)[ring], yard.at(d1 + .45, h1 + 1.7)[ring], yard.at(d1 + .7, h1 + 1.7)[ring], yard.at(d1 + .7, h1 + .8)[ring], closed=False)
d2, h2, UN = d1 + .7, h1 + 1.5, 25
UD, UR = 14.6 / UN, 11.2 / UN
kit.stand(yard, d2, h2, UN, UD, UR, "seat", "stair", "step", spots([-GX, -GX / 3, GX / 3, GX], [-9.4, 0, 9.4], (22, 45, 68)), gap=.73, wide=seat, rise_seat=.22,
          people=SEAT, levels=(.5, 1), keep=ring)
d3, h3 = d2 + UN * UD, h2 + UN * UR
for i in (ring[0], ring[-1]):
    cap("concrete", yard, i, d1 + .4, h2 - .3, d3 + .4, h3, h1 - 1, .9, .4)

# ------------------------------------------------------------- outside: two white bands, dark concourse between them, glass at the ground
GZ = -3.
EDGE = d3 + 4.6
B = h3 - .2
loft("white", yard.at(d3 - .1, h3 - .6), yard.at(d3 - .1, h3 + 1.), yard.at(d3 + .5, h3 + 1.1), yard.at(EDGE - .5, B + .9), yard.at(EDGE, B + .5), yard.at(EDGE + .25, B - 1.9), yard.at(EDGE - .4, B - 2.3))
loft("under", yard.at(EDGE - .4, B - 2.3), yard.at(d3 - .5, B - 2.6))
path("seam", yard.at(d3 + 1.9, h3 + 1.03), .05, closed=True, sides=4)
al = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(yard.at(d3 + 2), axis=0), axis=1))])
k_ = np.array([np.abs(al - v).argmin() for v in np.arange(60) / 60 * al[-1]])
strip("seam", yard.at(d3 + .5, h3 + 1.1)[k_], yard.at(EDGE - .5, B + .9)[k_], .09)
path("glowrim", yard.at(d3 - .12, h3 + 1.0), .09, closed=True, sides=6)
L2 = 9.4  # the lower band
loft("glass", yard.at(d3 + 1.0, L2 + 1), yard.at(d3 + 1.0, B - 2.5))
loft("window", yard.at(d3 + 1.05, L2 + 2.6), yard.at(d3 + 1.05, L2 + 5.6))
E2 = EDGE + 1.6
loft("deck", yard.at(d3 + 1., L2 + .7), yard.at(E2 - .3, L2 + .7))
loft("white", yard.at(E2 - .3, L2 + .7), yard.at(E2 - .3, L2 + 1.5), yard.at(E2, L2 + 1.5), yard.at(E2 + .2, L2 - .5), yard.at(E2 - .5, L2 - .9))
loft("under", yard.at(E2 - .5, L2 - .9), yard.at(d3 + 1.8, L2 - .9))
loft("window", yard.at(d3 + 2., GZ + .4), yard.at(d3 + 2., L2 - .9))
loft("concrete", yard.at(d3 + 2.1, GZ), yard.at(d3 + 2.1, GZ + .6))
loft("white", yard.at(d3 + 2.05, 3.2), yard.at(d3 + 2.9, 3.2), yard.at(d3 + 2.9, 3.8), yard.at(d3 + 2.05, 3.8))
al = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(yard.at(EDGE), axis=0), axis=1))])
col = np.array([np.abs(al - v).argmin() for v in np.arange(72) / 72 * al[-1]])
tubes("frame", np.stack([yard.at(E2 - .9, GZ)[col], yard.at(E2 - .9, L2 - .6)[col]], 1), .24, 8)
tubes("frame", np.stack([yard.at(EDGE - 1., L2 + .6)[col[::2]], yard.at(EDGE - 1., B - 2.2)[col[::2]]], 1), .17, 8)
m3 = np.array([np.abs(al - v).argmin() for v in np.arange(216) / 216 * al[-1]])
tubes("mullion", np.stack([yard.at(d3 + 2.05, GZ)[m3], yard.at(d3 + 2.05, L2 - .9)[m3]], 1), .06, 5)
tubes("mullion", np.stack([yard.at(d3 + 1.1, L2 + 2.6)[m3], yard.at(d3 + 1.1, L2 + 5.6)[m3]], 1), .06, 5)


def block(mat, x, y, h):
    loft(mat, *[np.array([(x[0], y[0], v), (x[1], y[0], v), (x[1], y[1], v), (x[0], y[1], v)]) for v in h])
    fill(mat, np.array([(x[0], y[0], h[1]), (x[1], y[0], h[1]), (x[1], y[1], h[1]), (x[0], y[1], h[1])], float))


# ------------------------------------------------------------- the tower: its own steep stand, then three floors of glass and white slabs
X = lambda d: FX + d
TN = 20
t0, th0 = d1 + .7, h1 + 3.6
TD, TR = 9.6 / TN, 10.4 / TN
kit.stand(yard, t0, th0, TN, TD, TR, "seat", "stair", "step", spots([], [-9.9, -3.3, 3.3, 9.9], ()), gap=.73, wide=seat, rise_seat=.22, people=SEAT, levels=(.5, .9), keep=TOWER)
loft("glass", yard.at(t0 + .2, h1 - .3)[TOWER], yard.at(t0 + .2, th0 - .4)[TOWER], closed=False)
loft("parapet", yard.at(t0 - .25, th0 - .7)[TOWER], yard.at(t0 - .25, th0 + .5)[TOWER], yard.at(t0, th0 + .5)[TOWER], yard.at(t0, th0 - .7)[TOWER], closed=False)
for i in (TOWER[0], TOWER[-1]):
    cap("concrete", yard, i, t0 - .2, th0, t0 + TN * TD + .3, th0 + TN * TR, h1 - 1, .8, .5)
td, tt = t0 + TN * TD, th0 + TN * TR
HW = 12.4
block("glass", (X(td - .3), X(td + 9)), (-HW + 1.2, HW - 1.2), (h1, tt + 5.4))
for k in range(3):  # floors, each a little wider than the one below
    lo = tt + 5.4 + k * 4.
    g = k * .8
    block("window", (X(td - .8 - g), X(td + 10.4)), (-HW - g + .5, HW + g - .5), (lo + .5, lo + 3.9))
    block("white", (X(td - 1.8 - g), X(td + 11.4)), (-HW - g, HW + g), (lo - .15, lo + .55))
    ys = np.linspace(-HW - g + .6, HW + g - .6, 13)
    tubes("mullion", [((X(td - .85 - g), v, lo), (X(td - .85 - g), v, lo + 3.9)) for v in ys], .09, 5)
    xs = np.linspace(X(td - .8 - g), X(td + 10.4), 7)
    tubes("mullion", [((v, s * (HW + g - .45), lo), (v, s * (HW + g - .45), lo + 3.9)) for v in xs for s in (-1, 1)], .09, 5)
lo = tt + 5.4 + 3 * 4.
block("white", (X(td - 4.4), X(td + 11.6)), (-HW - 2.8, HW + 2.8), (lo - .1, lo + .7))  # the roof, a thin blade
top = np.array([(X(td - 4.4), 0, lo + .72), (X(td + 11.6), 0, lo + .72)])
for v in np.linspace(-HW - 1, HW + 1, 6):
    strip("seam", (top[:1] + [0, v, 0]), (top[1:] + [0, v, 0]), .1, .02)
block("concrete", (X(td + 3), X(td + 9)), (-4, 4), (lo + .7, lo + 2.6))
for s in (-1, 1):  # stair towers down to the ground
    block("concrete", (X(td + 3.5), X(td + 9.5)), sorted((s * (HW - 4), s * (HW - .4))), (GZ, tt + 5.6))

# the suites above the far side, and a flat white roof over the opposite end
fy = FY + d3
block("window", (-17, 17), (fy + .8, fy + 7), (h3 + .9, h3 + 5.2))
tubes("mullion", [((v, fy + .75, h3 + 1), (v, fy + .75, h3 + 5.2)) for v in np.linspace(-17, 17, 18)], .09, 5)
block("white", (-19, 19), (fy - 1.8, fy + 8.2), (h3 + 5.2, h3 + 6.0))
block("white", (-18, 18), (fy + .1, fy + 7.4), (h3 + .6, h3 + 1.2))
xo = -FX - d3
block("white", (xo - 5.4, xo + 6.5), (-13.5, 13.5), (h3 + 4.4, h3 + 5.2))
for v in np.linspace(-9, 9, 4):
    strip("seam", np.array([(xo - 5.4, v, h3 + 5.22)]), np.array([(xo + 6.5, v, h3 + 5.22)]), .1, .02)
block("window", (xo - 4.4, xo - .6), (-12, 12), (h3 + .8, h3 + 4.4))
tubes("mullion", [((xo - 4.45, v, h3 + .9), (xo - 4.45, v, h3 + 4.4)) for v in np.linspace(-12, 12, 13)], .09, 5)
tubes("frame", [((xo + 5.6, v, h3 - 5.5), (xo + 5.6, v, h3 + 4.5)) for v in (-12.4, 12.4)], .16, 8)

ang = np.radians([42, 138, 222, 318, 100, 260])
pts = []
for a in ang[:4]:
    i = ((yard.nor - [np.cos(a), np.sin(a)]) ** 2).sum(1).argmin()
    pts.append(yard.at(EDGE - 1.6, 0)[i][:2])
masts(pts, h3, h3 + 14, [-p for p in pts], n=5)

paints(both("#152a55", "#1d376c"), both("#c9cfda", "#eef1f5"))
paint("white", both("#dfe5f0", "#ffffff"), .7, "#dfe8ff", both(.10, 0), spec=.15)
paint("frame", both("#c3cbdb", "#f3f5f7"), .6)
paint("glowrim", "#f2f5f9", .5, "#e6f0ff", both(1.1, 0))
rim = yard.at(E2, 0)[:, :2]
finish("cincinnati", [([yard.at(d3 + 2.6, 0)[:, :2]], .6, .5), ([rim], 1.6, .42)], GZ)
