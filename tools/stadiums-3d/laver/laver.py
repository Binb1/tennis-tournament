"""Rod Laver Arena: python laver.py ao|name live|day [width] [samples].  x: along the court (north), y: across. Metres."""
import re
import sys

import numpy as np

import kit
from kit import NIGHT, Yard, boxes, by_angle, carpet, fill, lin, loft, paint, path, picture, strip, tubes, z
from look import lights, mats

word, light = sys.argv[1:3]
night = light == "live"
W = int(sys.argv[3]) if len(sys.argv) > 3 else 800

kit.start(night)
kit.FAMILY = "laver"
kit.POSE = sys.argv[5] if len(sys.argv) > 5 else "full"
SEAT = "#1b78ca" if night else "#1a69ba"
mats(night, seat=SEAT, under="#0d4076", band="#d9101c", glow="#ff4a50")
paint("stair", "#1d3f6d" if night else "#28507f", .8)

# ------------------------------------------------------------- the real outline, turned so that the court lies along x
MAP = """144.9779324,-37.8217389 144.9779363,-37.8217754 144.9779487,-37.821828 144.97798,-37.8219237 144.9780343,-37.8219947
144.9781067,-37.8220556 144.9781872,-37.8221043 144.978328,-37.8221438 144.9783877,-37.822161 144.9784874,-37.8221722
144.9785721,-37.8221817 144.9786566,-37.8221851 144.9787786,-37.8221732 144.9788779,-37.8221435 144.978967,-37.8221022
144.9790495,-37.822044 144.9791079,-37.8219772 144.9791521,-37.821902 144.9791617,-37.8218736 144.9791776,-37.8218215
144.979191,-37.8217484 144.9792031,-37.8216764 144.9792165,-37.8216043 144.9792292,-37.8215318 144.9792324,-37.8214888
144.9792346,-37.8214475 144.9792178,-37.8213665 144.9791823,-37.8212881 144.9791286,-37.8212161 144.9790576,-37.8211546
144.9789737,-37.8211043 144.9788805,-37.8210688 144.9788404,-37.821059 144.9785392,-37.8210233 144.9784741,-37.8210199
144.9784257,-37.821025 144.9783837,-37.8210354 144.9782837,-37.8210635 144.9781932,-37.821108 144.9781181,-37.8211636
144.9780544,-37.821232 144.9780102,-37.8213072 144.9779853,-37.8213887 144.9779713,-37.8214608 144.9779585,-37.8215333
144.9779458,-37.8216064 144.9779324,-37.821678"""
P = np.array([[float(v) for v in q.split(",")] for q in MAP.split()])
P = (P - [144.97859, -37.82157]) * [87930, 111320]
t = np.radians(90 - 8.3)  # the straight sides look 8.3 degrees east of north
P = P @ np.array([[np.cos(t), -np.sin(t)], [np.sin(t), np.cos(t)]])
P -= (P.max(0) + P.min(0)) / 2
A = np.linspace(0, 2 * np.pi, 480, endpoint=False)
r = np.hypot(*by_angle(P, A).T)
f = np.fft.rfft(r)
f *= np.exp(-(np.arange(len(f)) / 9.) ** 2)  # one clean curve
r = np.fft.irfft(f, len(A))
OUT = np.column_stack([r * np.cos(A), r * np.sin(A)])
edge = lambda k: OUT * (1 - (1 - k) * 57 / r[:, None])  # k: 1 = the outline; parallels to it
print("outline", OUT.max(0) - OUT.min(0))

# ------------------------------------------------------------- court: 1.47 times too big, on purpose
K = 1.47
FX, FY = 29.4, 16.3
kit.floor("hard", FX, FY, K, night)

# Net, chair, benches.
paint("tape", "#ffffff", .6, "#ffffff", .6 if night else 0)
paint("bench", "#e9eef4", .6)
paint("post", "#1b2430", .5)
paint("mesh", "#0b1a2c", .9)
b = kit.MATS["mesh"].node_tree.nodes["Principled BSDF"]
b.inputs["Alpha"].default_value = .55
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

# ------------------------------------------------------------- stands
yard = Yard(FX, FY, 5.5, step=.5)
n = len(yard.core)
loft("band", yard.at(.02, 0), yard.at(.02, 1.5), yard.at(.5, 1.5))
path("glowband", yard.at(.05, 1.52), .07, closed=True, sides=6)
c_, m_ = yard.at(-.03, .25), yard.nor
c2 = yard.at(-.03, 1.3)
al = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(c_, axis=0), axis=1))])
nb = 8
for i in range(nb):  # plain boards
    a0 = (i + .5) * al[-1] / nb
    g = np.nonzero((al >= a0 - 1.9) & (al <= a0 + 1.9))[0]
    loft("board", c_[g], c2[g], closed=False)
loft("band", yard.at(.5, 1.5), yard.at(1.6, 1.5))
GX = FX - 5.5
def places(xs, ys):
    """Stairs at these x on the long sides and these y on the short ones, and three in each corner."""
    c, m_ = yard.at(0), yard.nor
    flat = [np.where(m_[:, 1] * g > .999, np.abs(c[:, 0] - v), 1e9).argmin() for g in (-1, 1) for v in xs]
    ends = [np.where(m_[:, 0] * g > .999, np.abs(c[:, 1] - v), 1e9).argmin() for g in (-1, 1) for v in ys]
    turn = [((m_ - [np.cos(t_), np.sin(t_)]) ** 2).sum(1).argmin() for t_ in np.radians([30, 60, 120, 150, 210, 240, 300, 330])]
    return np.unique(flat + ends + turn)
stairs = places([-GX, -GX / 3, GX / 3, GX], [-9.4, 0, 9.4])
stairs_up = places([-GX, -GX * 2 / 3, -GX / 3, 0, GX / 3, GX * 2 / 3, GX], [-9.4, 0, 9.4])
D, R0 = .78, .44
TD = 17 * D  # depth of the lower tier
M, seat = 24, .43  # rows of the lower tier, width of a seat
DS = TD / M
foot = FY + 1.6 + DS * .05  # seats stand a little behind the front of their step
if word == "ao":
    n0, n1 = round(M * .11), round(M * .80)
    write = kit.words("AO", foot + n0 * DS, n1 * DS, 15, seat)
else:
    write = kit.words("AUSTRALIAN OPEN", foot + 11 * DS, 14 * DS, 15, seat)
RS = 17 * R0 / M
kit.stand(yard, 1.6, 1.9, M + 2, DS, RS, "seat", "stair", "step", stairs, gap=.62, wide=seat, rise_seat=.22, write=write, letters="letters",
          people=SEAT, levels=(0, .45))
d1 = 1.6 + 17 * D
h1 = 1.9 + 17 * R0
loft("dark", yard.at(d1 + 1.8, h1 - .4), yard.at(d1, h1 - .4))
loft("dark", yard.at(d1 + 1.8, h1 - .4), yard.at(d1 + 1.8, h1 + 1.6))
loft("blueband", yard.at(d1 + .7, h1 + 1.0), yard.at(d1 + .7, h1 + 2.3), yard.at(d1 + 1.1, h1 + 2.3), yard.at(d1 + 1.1, h1 + 1.6))
loft("ribbon", yard.at(d1 + .66, h1 + 1.45), yard.at(d1 + .66, h1 + 2.1))
U = round(16 * D / DS)
kit.stand(yard, d1 + 1.1, h1 + 1.9, U, DS, 16 * .56 / U, "seat", "stair", "step", stairs_up, gap=.62, wide=seat, rise_seat=.22,
          people=SEAT, levels=(.5, 1))

# ------------------------------------------------------------- ring roof: a thin shell, flat panels, hairlines to the centre
HX, HY = 40., 41.
ZE, ZI = 21.5, 24.2
hole = Yard(HX, HY, 12)
inn = by_angle(hole.at(0)[:, :2], A)
low = by_angle(hole.at(-1.1)[:, :2], A)
loft("edge", z(edge(1), ZE - .45), z(edge(1), ZE))
loft("roof", z(edge(1), ZE), z(inn, ZI))
loft("lip", z(inn, ZI), z(inn, ZI - .5), z(low, ZI - .7), z(low, ZI - 1.5))
loft("under", z(edge(1), ZE - .45), z(edge(.9), ZE - .5), z(low, ZI - 1.5))
k = np.linspace(0, len(A), 60, endpoint=False).astype(int)
strip("seam", z(inn, ZI)[k], z(edge(1), ZE)[k], .16)
q = .30
gut = z(inn * (1 - q) + edge(1) * q, ZI * (1 - q) + ZE * q + .05)
path("seam", gut, .07, closed=True, sides=4)

# ------------------------------------------------------------- outside: roof edge, blue-lit glass, white decks, dark glass, columns
B = lambda k, h: z(edge(k), h)
loft("dark", B(.90, ZE - .4), B(.90, 0))
hs = np.linspace(17.2, 20.7, 13)
for i in range(12):  # blue light, strongest at the foot of the glass
    loft(f"blue{i}", B(.978, hs[i]), B(.978, hs[i + 1]))
loft("dark", B(.978, 20.7), B(.90, 20.9))
loft("deck", B(.975, 17.0), B(1.022, 17.0), B(1.022, 16.0), B(.95, 15.9))
loft("glass", B(.985, 12.4), B(.985, 15.9))
loft("deck", B(.975, 12.2), B(1.016, 12.2), B(1.016, 11.4), B(.95, 11.3))
loft("window", B(.970, 1.4), B(.970, 8.9))
loft("glass", B(.970, 8.9), B(.970, 11.4))
loft("plinth", B(.992, 0), B(.992, 1.2), B(.970, 1.2))
for h in (1.2, 3.9, 6.5, 9.0):
    loft("mullion", B(.976, h), B(.976, h + .22), B(.970, h + .22))
m = np.linspace(0, len(A), 120, endpoint=False).astype(int)
tubes("mullion", np.stack([B(.976, 1)[m], B(.976, 11.4)[m]], 1), .09, 6)
tubes("mullion", np.stack([B(.989, 12)[m], B(.989, 16)[m]], 1), .09, 6)
tubes("mullion", np.stack([B(.982, 17)[m], B(.982, 20.7)[m]], 1), .07, 6)
m = np.linspace(0, len(A), 60, endpoint=False).astype(int)
tubes("deck", np.stack([B(1.004, 0)[m], B(1.004, 11.6)[m]], 1), .17)
path("steel", B(1.017, 18.0), .07, closed=True, sides=5)
tubes("steel", np.stack([B(1.017, 17)[m], B(1.017, 18.0)[m]], 1), .06, 5)

# ------------------------------------------------------------- the two halves of the sliding roof and their lattices
X0, X1, Y1 = 39.2, 58.6, 39.
N = 8  # bays
yy = np.linspace(-Y1, Y1, 2 * N + 1)


def bow(y, rise):
    return rise * (1 - (np.asarray(y) / Y1) ** 2)


def lid(x, y):
    """Height of a half: a long, low vault."""
    v = (x - X0) / (X1 - X0)
    return 25.2 + bow(y, 1.9) + 1.0 * np.sin(np.pi * np.clip(v, 0, 1)) - .9 * v


for s in (-1, 1):
    ys = np.linspace(-Y1, Y1, 57)
    cols = np.linspace(X0, X1, 13)
    rows = [np.column_stack([np.full(57, s * xx), ys, lid(xx, ys)]) for xx in cols]
    loft("panel", *(rows if s > 0 else rows[::-1]), closed=False)
    ring = np.vstack([rows[0], [r_[-1] for r_ in rows], rows[-1][::-1], [r_[0] for r_ in rows[::-1]]])
    down = ring - [0, 0, .85]
    loft("edge", ring, down)
    walls = "lip"
    foot = ring * [1, 1, 0] + [0, 0, 21.6]
    c0 = np.array([s * (X0 + X1) / 2, 0, 0])
    foot = (foot - c0) * [.90, .97, 1] + c0
    under = (down - c0) * [.90, .97, 1] + c0
    loft("dark", down, under)
    loft("lip", under, foot * [1, 1, 1])
    for yv in np.linspace(-Y1, Y1, 53)[1:-1]:  # fine standing seams, every metre and a half
        a = np.column_stack([s * cols, np.full(13, yv), lid(cols, yv)])
        strip("rib", a[:-1], a[1:], .09, .05)
    for xx in (X0 + 5.2, X1 - 5.2):
        a = np.column_stack([np.full(57, s * xx), ys, lid(xx, ys)])
        strip("seam", a[:-1], a[1:], .14, .07)
    # Lattice: two bent tubes above, three along the panel, thin diagonals between.
    TX = (X0 + 5.2, X1 - 5.2)
    top = {}
    yt = np.linspace(-Y1 + 4.1, Y1 - 4.1, N + 1)
    for xx in TX:
        zt = lid(xx, yt) + 3.4 + 5.2 * (1 - (yt / Y1) ** 2)
        top[xx] = np.column_stack([np.full(N + 1, s * xx), yt, zt])
        path("steel", top[xx], .30)
    yb = np.linspace(-Y1, Y1, N + 2)
    low_ = {xx: np.column_stack([np.full(N + 2, s * xx), yb, lid(xx, yb) + .35]) for xx in (X0 + .4, (X0 + X1) / 2, X1 - .4)}
    for p in low_.values():
        path("steel", p, .19)
    e0, em, e1 = low_.values()
    ta, tb = top.values()
    for t_, sides in ((ta, (e0, em)), (tb, (em, e1))):
        for e in sides:
            if e is em:  # calm in the middle: one bar for each knot
                tubes("steel", np.stack([e[:-1] if t_ is ta else e[1:], t_], 1), .09, 6)
            else:
                tubes("steel", np.concatenate([np.stack([e[:-1], t_], 1), np.stack([e[1:], t_], 1)]), .095, 6)
    tubes("steel", np.stack([ta, tb], 1), .10, 6)
    # The ends: the tubes come down outside the roof, to a knot that stands on angled legs.
    for g in (-1, 1):
        i = 0 if g < 0 else -1
        for t_, xk, foot_x in ((ta, X0 + 3.4, X0 + 1.5), (tb, X1 - 3.0, X1 - 4.0)):
            knot = np.array([s * xk, g * 52.5, 23.4])
            low1 = np.array([s * xk, g * 52.5, 21.0])
            tubes("steel", [(t_[i], knot)], .30)
            for e in (e0, em) if t_ is ta else (em, e1):
                tubes("steel", [(e[i], low1)], .20)
            tubes("steel", [(knot, low1), ((t_[i] + knot) / 2, (e0 if t_ is ta else e1)[i])], .10, 6)
            legs = [np.array([s * (foot_x + q), g * (53.4 + o), 0.]) for q, o in ((-1.6, 0), (1.6, 0), (0, 2.2))]
            tops = [low1 + [q * .55, o, 0] for q, o in ((-1, 0), (1, 0), (0, g * .9))]
            f_ = np.linspace(0, 1, 6)[:, None]
            L3 = [a + (b_ - a) * f_ for a, b_ in zip(tops, legs)]
            for l in L3:
                path("steel", l, .19)
                tubes("steel", [(l[0], knot)], .15)
            for a in range(3):
                b_ = (a + 1) % 3
                tubes("steel", np.concatenate([np.stack([L3[a][:-1], L3[b_][1:]], 1)]), .07, 5)
            boxes("concrete", [(s * foot_x, g * 54.2, 0)], [(1, 0)], (4., 3.4, .4))
        ka, kb = (np.array([s * xk, g * 52.5, 23.4]) for xk in (X0 + 3.4, X1 - 3.0))
        tubes("steel", [(ka, kb), (ka - [0, 0, 2.4], kb - [0, 0, 2.4])], .19)
        mids = ka + (kb - ka) * np.linspace(0, 1, 6)[:, None]
        tubes("steel", np.stack([mids[:-1] - [0, 0, 2.4] * (np.arange(5) % 2)[:, None], mids[1:] - [0, 0, 2.4] * (np.arange(1, 6) % 2)[:, None]], 1), .10, 6)

# Lamps under the edge of the opening, on the long sides.
for g in (-1, 1):
    v = np.arange(-24, 25, 2.4)
    boxes("flood", np.column_stack([v, np.full(len(v), g * (HY - 1.0)), np.full(len(v), ZI - 1.95)]), np.tile([1., 0], (len(v), 1)), (1.3, .35, .35))

paint("lip", "#8e9cb4" if night else "#b4bfcc", .8, spec=.1)
paint("panel", "#b4bdca" if night else "#cdd4dc", .7, spec=.15)
paint("edge", "#f2f5f9", .7)
paint("rib", "#6f7c98" if night else "#b9c0c9", .8, spec=0)
paint("deck", "#dfe4ea" if night else "#eceff3", .7)
for i in range(12):
    f = (i / 11) ** .8
    g = (lin("#5cbcff") * 1.35 * (1 - f) + lin("#1c62b4") * .8 * f) if night else np.zeros(3)
    paint(f"blue{i}", "#16304c" if night else "#466f96", .2)
    q = kit.MATS[f"blue{i}"].node_tree.nodes["Principled BSDF"].inputs
    q["Emission Color"].default_value, q["Emission Strength"].default_value = (*g, 1), 1
paint("blueband", "#1458c4", .5, "#1458c4", .5 if night else 0)
paint("ribbon", "#2f7be0", .5, "#3ea2ff", 1.35 if night else 0)
paint("board", "#f1f4f8", .6, "#eef6ff", 1.1 if night else 0)
paint("flood", "#f2f5f9" if night else "#98a4b3", .5, "#f2f8ff", 6 if night else 0)

# ------------------------------------------------------------- ground: light only, never seen; the shadow is drawn on the picture
import bpy
G = 160.
kit.add("plaza", [(-G, -G, -.02), (G, -G, -.02), (G, G, -.02), (-G, G, -.02)], [(0, 1, 2, 3)])
kit.flush()
bpy.data.objects["plaza"].visible_camera = False
lights(night, (52, 32), 22, .22)
base = edge(.995)
pads = [np.array([(s * xx + u_, g * 54.2 + v_) for u_, v_ in ((-2, -1.7), (2, -1.7), (2, 1.7), (-2, 1.7))])
        for s in (-1, 1) for g in (-1, 1) for xx in (X0 + 1.5, X1 - 4.0)]
grow = lambda q, k_: q.mean(0) + (q - q.mean(0)) * k_
feet = [([edge(1.0)], .7, .65), ([edge(1.012)], 2.1, .48), (pads, .35, .6), ([grow(q, 1.35) for q in pads], 1.1, .45)]
H = round(W * .785)
S = W / 1600 * 10.1
kit.shoot(f"laver-{word}-{light}-{kit.POSE}", W, H, S, (W * .5, H * .556), int(sys.argv[4]) if len(sys.argv) > 4 else 48, feet)
