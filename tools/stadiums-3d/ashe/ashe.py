"""Arthur Ashe Stadium: python ashe.py live|day [width] [samples].  x: along the court, y: across. Metres; court at 0."""
import sys

import bpy
import numpy as np
from PIL import Image

import courts
import kit
from kit import Poly, boxes, carpet, lin, loft, paint, path, picture, strip, tubes, z
from look import lights, mats

light = sys.argv[1]
night = light == "live"
W = int(sys.argv[2]) if len(sys.argv) > 2 else 800
kit.start(night)
kit.POSE = sys.argv[4] if len(sys.argv) > 4 else "full"
SEAT = "#2a55b0" if night else "#294b9c"  # navy-royal, as in the photos
mats(night, seat=SEAT, under="#1b3168", band="#254a9c", glow="#cfe0ff")

# ------------------------------------------------------------- court: too big, on purpose (as in Laver)
K = 1.47
FX, FY = 29.4, 16.3
px = 48
x, y = np.meshgrid((np.arange(int(FX * 2 * px)) + .5) / px - FX, FY - (np.arange(int(FY * 2 * px)) + .5) / px)
u, v = x / K, y / K
# The painted floor of round 4 (grain, ball marks, scuffs behind the baselines, lines): colour by day, glow at night.
f4 = courts.paint("hard", "#2059b4" if night else "#2a68c8", "#437140" if night else "#4f8049")
u0, v0 = round((courts.W - FX / K) * courts.PX), round((courts.H - FY / K) * courts.PX)
f4 = f4[v0:-v0, u0:-u0][::-1]
f4 = np.dstack([np.asarray(Image.fromarray(f4[..., k].astype("float32")).resize(x.shape[::-1], Image.LANCZOS)) for k in range(3)])
f4 = np.clip(f4, 0, 1)
c = np.where(f4 <= .04045, f4 / 12.92, ((f4 + .055) / 1.055) ** 2.4)
if night:  # soft pools of light, two on each half, never white
    pool = sum(np.exp(-((x - a) / 9.5) ** 2 - ((y - b) / 6.5) ** 2) for a in (-13, 13) for b in (-5, 5))
    c = c * (1.72 + .68 * pool / pool.max())[..., None]
under_net = np.exp(-((u - .12) / .16) ** 2) * (np.abs(v) < 6.4)
c = c * (1 - (.30 if night else .22) * under_net[..., None])
chair = np.exp(-((u - .1) / .7) ** 2 - ((v - 7.5) / .7) ** 2)[..., None]
c = c * (1 - .45 * chair)
paint("floor", "#05080c", .7, picture=picture("floor", c), power=1 if night else 0, spec=.1)
carpet("floor", FX, FY, .05)

paint("tape", "#ffffff", .6, "#ffffff", .6 if night else 0)
paint("bench", "#e9eef4", .6)
paint("post", "#1b2430", .5)
paint("mesh", "#0b1a2c", .9)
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

# ------------------------------------------------------------- stands: eight-sided like the building
GX, GY = 20., 7.
yard = Poly(FX, FY, 4.6, gx=GX, gy=GY, n=81)
loft("band", yard.at(.02, 0), yard.at(.02, 1.5), yard.at(.5, 1.5))
path("glowband", yard.at(.05, 1.52), .07, closed=False, sides=6)
for k in range(8):  # plain white boards, one or two for each side
    c_ = yard.at(-.03, 0)[yard.side == k]
    mid, d_ = (c_[0] + c_[-1]) / 2, (c_[-1] - c_[0]) / np.linalg.norm(c_[-1] - c_[0])
    for o in {2: (-14, 0, 14), 6: (-14, 0, 14), 0: (0,), 4: (0,)}.get(k, ()):
        a, b = mid + d_ * (o - 1.9), mid + d_ * (o + 1.9)
        loft("board", np.array([a, b]) + [0, 0, .25], np.array([a, b]) + [0, 0, 1.3], closed=False)
loft("band", yard.at(.5, 1.5), yard.at(1.6, 1.5))


def places(xs, ys, cut=(0,), wedge=()):
    """Stairs: at these x and y on the straight parts, at the eight corners, at these places of the cut corners (-1..1)
    and of the fans between the last straight stair and the corner (0..1)."""
    got = []
    for k in range(8):
        ids = np.nonzero(yard.side == k)[0]
        t = np.linspace(-1, 1, yard.n)
        half = np.linalg.norm(yard.core[ids[-1]] - yard.core[ids[0]]) / 2
        own = {0: ys, 4: ys, 2: xs, 6: (-GX, GX)}.get(k, ())
        g = (GY, GX)[k // 2 % 2]
        want = [q / half for q in own] if k % 2 == 0 else list(cut)
        if k % 2 == 0:
            want += [s * (g + (half - g) * f) / half for f in wedge if k % 4 == 0 for s in (-1, 1)]
        got += [ids[0]] + [ids[np.abs(t - q).argmin()] for q in want]
    return np.unique(got)


# The straight stairs must fall on a point of the ring: nudge the points.
for q in (-GX, -GX / 3, 0, GX / 3, GX):
    for k in (2, 6):
        ids = np.nonzero(yard.side == k)[0]
        i = ids[np.abs(yard.core[ids, 0] - q).argmin()]
        yard.core[i, 0] = q
        yard.vel[i] = yard.nor[i]
stairs = places([-GX, GX], [-GY, 0, GY], (0,))  # none through the word
stairs_up = places([-GX, -GX / 2, 0, GX / 2, GX], [-GY, 0, GY], (-.36, .36), (.5,))
D, R0 = .78, .46
TD = 17 * D
M = 24
DS = TD / M
foot = FY + 1.6 + DS * .05
seat = .43
write = kit.words("US OPEN", foot + 4 * DS, 16 * DS, 15, seat)
print("word", write.width)
kit.stand(yard, 1.6, 1.9, M, DS, 17 * R0 / M, "seat", "stair", "step", stairs, gap=.73, wide=seat, rise_seat=.22, write=write, letters="letters",
          people=SEAT, levels=(0, .45))
d1, h1 = 1.6 + TD, 1.9 + 17 * R0
# Between the tiers: a thin line of shade, a slim parapet, strips of screen in the middle of each side.
yard.wall = 53.
loft("dark", yard.at(d1, h1 - R0), yard.at(d1, h1), yard.at(d1 + 1.2, h1), yard.at(d1 + 1.2, h1 + .7), yard.at(d1 + .3, h1 + .55))
loft("parapet", yard.at(d1 + .3, h1 + .55), yard.at(d1 + .3, h1 + 1.3), yard.at(d1 + .55, h1 + 1.3), yard.at(d1 + .55, h1 + .9))
for k in range(8):
    ids = np.nonzero(yard.side == k)[0][20:-20]
    loft("ribbon", yard.at(d1 + .27, h1 + .72)[ids], yard.at(d1 + .27, h1 + 1.13)[ids], closed=False)
UN = 28
d2, h2 = d1 + .55, h1 + 1.1
UD, UR = (31. - d2) / UN, (22.9 - h2) / UN  # up to behind the edge of the roof, on all eight sides
kit.stand(yard, d2, h2, UN, UD, UR, "seat", "stair", "step", stairs_up, gap=.73, wide=seat, rise_seat=.22, people=SEAT, levels=(.5, 1))
d3, h3 = d2 + UN * UD, h2 + UN * UR
loft("step", yard.at(d3, h3 - UR), yard.at(d3, h3 + .3), yard.at(d3 + 1.5, h3 + .3))
print("top of the stands", d3, h3)

# ------------------------------------------------------------- roof: eight flat sides of white fabric round a square opening
R, CUT = 66., 32.7  # the real octagon (long sides 79 m, short ones 55 m, 157 m across), 0.84 times
GZ = -9.  # ground outside: the bowl is deep, the building tall
HX, HY, HC = 45., 45., 6.
ZE = 20.5
N = 41
oct_ = Poly(R, R, CUT, n=N)
loft("step", yard.at(d3 + 1.5, h3 + .3), Poly(R, R, CUT, n=yard.n).at(-5.5, ZE - 1.6))
hole = Poly(HX, HY, HC, n=N)
q = np.abs(hole.core)
on_y = np.isin(hole.side, (2, 6))
rise = np.where(on_y, 1.4 * (1 - (q[:, 0] / (HX - HC)) ** 2), np.where(np.isin(hole.side, (0, 4)), 1.4 * (1 - (q[:, 1] / (HY - HC)) ** 2), 0))
LB = 24.8  # height of the opening at its corners
LIP = LB + rise
E = lambda d, h: oct_.at(d, h)


def skin(f, up=0.):
    """The roof, from the eave (0) to the opening (1): a little swollen, like fabric under tension."""
    a, b = E(0, ZE), z(hole.core, LIP)
    p = a + (b - a) * f
    p[:, 2] += 1.1 * np.sin(np.pi * f) + up
    return p


loft("roof", *[skin(f) for f in np.linspace(0, 1, 9)])
loft("edge", E(0, ZE - .7), E(0, ZE))
loft("under", E(0, ZE - .7), E(-7, ZE - 1.2), z(hole.at(1.5)[:, :2], LIP - .9))
loft("lip", skin(1), skin(1) - [0, 0, .6])
loft("dark", skin(1) - [0, 0, .6], z(hole.at(1.4)[:, :2], LIP - .9))
# White lattice under the edge of the opening.
low = z(hole.at(.25)[:, :2], LIP - 1.7)
top = z(hole.at(.25)[:, :2], LIP - .55)
path("steel", low, .13, sides=6)
for k in range(8):
    ids = np.nonzero(hole.side == k)[0]
    ids = ids[::2] if k % 2 == 0 else ids[::10]
    tubes("steel", np.concatenate([np.stack([low[ids[:-1]], top[ids[1:]]], 1)[::2], np.stack([top[ids[:-1]], low[ids[1:]]], 1)[1::2]]), .075, 5)
# Seams of the fabric.
fs = np.linspace(0, 1, 9)
S9 = [skin(f) for f in fs]
for k in range(8):
    ids = np.nonzero(oct_.side == k)[0]
    pick = ids[::4] if k % 2 == 0 else ids[::8]
    for i in pick:
        line = np.array([r_[i] for r_ in S9])
        strip("seam", line[:-1], line[1:], .15)

path("seam", skin(.5, .03), .055, sides=4)

# ------------------------------------------------------------- the two halves of the moving roof: the same skin, one step higher, parked on two rails
F0, F1, I0, I1 = .10, .70, 4, 36  # from the eave to the opening; edges on the seams
for k in (2, 6):
    ids = np.nonzero(oct_.side == k)[0]
    own = ids[I0:I1 + 1]
    fp = np.linspace(F0, F1, 9)
    rows = [skin(f, .95)[own] for f in fp]
    loft("panel", *rows, closed=False)
    ring = np.vstack([rows[0], [r_[-1] for r_ in rows], rows[-1][::-1], [r_[0] for r_ in rows[::-1]]])
    loft("edge", ring, ring - [0, 0, .42])
    mid = ring.mean(0)
    foot_ = (ring - mid) * [.985, .95, 1] + mid
    loft("dark", foot_ - [0, 0, .42], foot_ - [0, 0, 1.1])
    for i in own[4:-1:4]:
        line = np.array([skin(f, .95)[i] for f in fp])
        strip("seam", line[:-1], line[1:], .13, .03)
    path("seam", skin(.5, .98)[own], .05, sides=4)
    for i in (own[0], own[-1]):  # rails, from the eave to the opening
        path("rail", np.array([skin(f, .22)[i] for f in np.linspace(.02, .985, 15)]), .2, sides=6)
arch = lambda x_: 1.4 * (1 - (np.asarray(x_) / (HX - HC)) ** 2)

# ------------------------------------------------------------- outside: blue steel, raking bowl, glass, brick
paint("blue", "#8aa2cc" if night else "#48658c", .5, "#6d8ec8", .20 if night else 0)
paint("brick", "#b4584a" if night else "#94463b", .85, "#a8402c", .07 if night else 0, spec=.1)
paint("bowl", "#232d40" if night else "#4b5a70", .8)
# steel ring under the eave
ta, tb = E(-1.0, ZE - 1.0), E(-2.2, ZE - 3.6)
path("blue", tb, .24, sides=6)
for k in range(8):
    ids = np.nonzero(oct_.side == k)[0]
    n_ = 12 if k % 2 == 0 else 8
    pick = ids[np.linspace(0, N - 1, n_ + 1).round().astype(int)]
    tubes("blue", np.concatenate([np.stack([ta[pick[:-1]], tb[pick[1:]]], 1)[::2], np.stack([tb[pick[:-1]], ta[pick[1:]]], 1)[1::2]]), .13, 6)
B1, B2, B3 = GZ + 10.4, GZ + 14.6, ZE - 3.8
lean = lambda t: E(-9.4 + 5.8 * t, B2 + .6 + (B3 - B2 - .6) * t)  # the back of the bowl leans out
loft("glass", lean(0), lean(.36))
path("deck", lean(.37), .16, sides=6)
loft("bowl", lean(.36), E(-3.6, B3), E(-3.6, B3 + 2.6))
for k in range(8):
    ids = np.nonzero(oct_.side == k)[0]
    n_ = 12 if k % 2 == 0 else 8
    f = np.linspace(0, N - 1, n_ + 1)
    at = lambda d, h: np.column_stack([np.interp(f, np.arange(N), E(d, h)[ids][:, j]) for j in range(3)])
    tubes("blue", np.stack([at(-9.2, B2 + .6), at(-3.0, B3)], 1), .2, 6)
    f = np.linspace(0, N - 1, 2 * n_ + 1)
    tubes("mullion", np.stack([at(-9.9, B1), at(-9.9, B2)], 1), .08, 6)
for g in (.68,):
    path("blue", E(-9.2 + 6.2 * g, B2 + .6 + (B3 - B2 - .6) * g), .13, sides=6)
loft("deck", E(-9.8, B2 + .6), E(-8.6, B2 + .6), E(-8.6, B2 - .1), E(-10, B2 - .1))
loft("window", E(-10.1, B1), E(-10.1, B2))
path("mullion", E(-9.95, B1 + 2.6), .07, sides=5)
loft("deck", E(-9.8, B1 + .3), E(-8.7, B1 + .3), E(-8.7, B1 - .4), E(-9.6, B1 - .4))
loft("window", E(-9.9, GZ + 1), E(-9.9, B1 - .4))
loft("brick", E(-9.2, GZ), E(-9.2, GZ + 1.3), E(-9.9, GZ + 1.3))
loft("brick", E(-9.9, GZ + 6.0), E(-9.2, GZ + 6.0), E(-9.2, GZ + 7.0), E(-9.9, GZ + 7.0))
loft("brick", E(-9.9, B1 - 1.4), E(-9.2, B1 - 1.4), E(-9.2, B1 - .4), E(-9.9, B1 - .4))
for k in range(8):
    p = E(-9.55, GZ)[oct_.side == k]
    a, b = p[0], p[-1]
    l_ = np.linalg.norm(b - a)
    n_ = round(l_ / 4.0)
    d_ = ((b - a) / l_)[:2]
    boxes("brick", a + (b - a) * (np.arange(n_ + 1) / n_)[:, None], np.tile(d_, (n_ + 1, 1)), (1.3, .8, B1 - .4 - GZ))
    m_ = a + (b - a) * ((np.arange(n_) + .5) / n_)[:, None]
    boxes("mullion", m_, np.tile(d_, (n_, 1)), (.12, .2, B1 - .4 - GZ))

# Eight great legs, one at each corner: a V from one foot to the eave on both sides.
foot8 = E(1.0, GZ)
eave = E(-1.6, ZE - 2.2)
FEET = []
for k in range(8):
    ids = np.nonzero(oct_.side == k)[0]
    prev = np.nonzero(oct_.side == (k - 1) % 8)[0]
    f = foot8[ids[0]]
    long_, short = (7, 10)
    a = eave[ids[long_ if k % 2 == 0 else short]]
    b = eave[prev[-1 - (short if k % 2 == 0 else long_)]]
    corner = eave[ids[0]]
    knee = E(-9.0, B2 + .3)[ids[0]]
    top_ = f + [0, 0, 1.0]
    tubes("blue", [(top_, a), (top_, b)], .48, 10)
    tubes("blue", [(top_, knee)], .3, 8)
    h_ = .62
    pa, pb = top_ + (a - top_) * h_, top_ + (b - top_) * h_
    tubes("blue", [(pa, corner), (pb, corner), (pa, pb)], .2, 6)
    d_ = E(1, 0)[ids[0]] - E(0, 0)[ids[0]]
    d_ = d_[:2] / np.linalg.norm(d_[:2])
    boxes("concrete", [f], [(-d_[1], d_[0])], (3.0, 3.0, 1.1))
    FEET.append(np.array([f[:2] + np.array([-d_[1], d_[0]]) * i * 1.5 + d_ * j * 1.5 for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]))

for g in (-1, 1):
    v = np.arange(-24, 25, 2.4)
    zl = LB + arch(v)
    boxes("flood", np.column_stack([v, np.full(len(v), g * (HY - .1)), zl - 1.95]), np.tile([1., 0], (len(v), 1)), (1.3, .35, .35))

paint("rail", "#66769a" if night else "#8f9cad", .6)
paint("stair", "#182e63" if night else "#1c3260", .8)
paint("pit", "#0c0f16" if night else "#23272f", .9)
paint("parapet", "#b3a58c" if night else "#b9ad99", .85)
paint("band", "#254a9c" if night else "#2a4d9e", .6, "#254a9c", .16 if night else 0)
paint("glowband", "#dfe8f6", .5, "#cfe0ff", .55 if night else 0)
paint("lip", "#8e9cb4" if night else "#b4bfcc", .8, spec=.1)
paint("panel", "#dde4ec" if night else "#dce3ea", .8, spec=.1)
paint("edge", "#f2f5f9", .7)
paint("rib", "#5d6780" if night else "#a7abb2", .8, spec=0)
paint("deck", "#dfe4ea" if night else "#eceff3", .7)
paint("ribbon", "#cfe3f2" if night else "#a9bed2", .5, "#c4e6ff", 1.0 if night else 0)
paint("board", "#f1f4f8", .6, "#eef6ff", .7 if night else 0)
paint("flood", "#f2f5f9" if night else "#98a4b3", .5, "#f2f8ff", 6 if night else 0)

G = 160.
kit.add("plaza", [(-G, -G, GZ - .02), (G, -G, GZ - .02), (G, G, GZ - .02), (-G, G, GZ - .02)], [(0, 1, 2, 3)])
kit.flush()
bpy.data.objects["plaza"].visible_camera = False
lights(night, (52, 32), 22, .22)
base = lambda d: E(d, 0)[:, :2]
grow = lambda q_, k_: q_.mean(0) + (q_ - q_.mean(0)) * k_
feet = [([base(-9)], .7, .65), ([base(-7.8)], 2.1, .48), (FEET, .35, .6), ([grow(q_, 1.35) for q_ in FEET], 1.1, .45)]
H = round(W * .80)
S = W / 1600 * 10.0
kit.shoot(f"ashe-{light}-{kit.POSE}", W, H, S, (W * .5, H * .53), int(sys.argv[3]) if len(sys.argv) > 3 else 48, feet, GZ)
