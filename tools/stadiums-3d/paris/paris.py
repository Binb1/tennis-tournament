"""Paris La Defense Arena with its roof cut open: python paris.py live|day [width] [samples] [pose]. x: along the court. Metres.
The outline is made regular (a rounded rectangle) and the office wing at one end is left out."""
import sys

import numpy as np

import kit
from base import FX, FY, court, places, wall
from kit import Yard, boxes, by_angle, lin, loft, paint, path, strip, tubes, z
from look import lights, mats

light = sys.argv[1]
night = light == "live"
W = int(sys.argv[2]) if len(sys.argv) > 2 else 800
kit.start(night)
kit.FAMILY, kit.PERSON = "paris", .47
kit.POSE = sys.argv[4] if len(sys.argv) > 4 else "full"
SEAT = "#2c3466" if night else "#2b3154"
mats(night, seat=SEAT, under="#171b33", band="#0c4a3c", glow="#3fe3b4")
paint("stair", "#141833" if night else "#1b2040", .8)
court(night, "#35a582", "#737a84")

# ------------------------------------------------------------- stands, right up under the roof
yard = Yard(FX, FY, 5.5, step=.5)
wall(yard, night)
GX = FX - 5.5
D1, H1, M, seat = 13.0, 9.6, 33, .30
DS = D1 / M
write = kit.words("PARIS", FY + 1.6 + 4.05 * DS, 26 * DS, 15, seat)
kit.stand(yard, 1.6, 1.9, M + 2, DS, H1 / M, "seat", "stair", "step", places(yard, [-GX, GX], [-9.4, 0, 9.4]), gap=.62, wide=seat, rise_seat=.22,
          write=write, letters="letters", people=SEAT, levels=(0, .42))
d1, h1 = 1.6 + D1, 1.9 + H1
loft("violet", yard.at(d1 + .7, h1 + .9), yard.at(d1 + .7, h1 + 2.0), yard.at(d1 + 1.2, h1 + 2.0))
loft("ribbon", yard.at(d1 + .66, h1 + 1.2), yard.at(d1 + .66, h1 + 1.8))
U, D2, H2 = 30, 17.0, 10.8
kit.stand(yard, d1 + 1.1, h1 + 1.7, U, D2 / U, H2 / U, "seat", "stair", "step", places(yard, [-GX, -GX / 3, GX / 3, GX], [-9.4, 0, 9.4]), gap=.62, wide=.45,
          rise_seat=.22, people=SEAT, levels=(.48, 1))

# ------------------------------------------------------------- the shell: one smooth skin from the cut down to the eave
A = np.linspace(0, 2 * np.pi, 480, endpoint=False)
AX, AY = 72., 62.
out = by_angle(Yard(AX, AY, 27).at(0)[:, :2], A)
hole = by_angle(Yard(52.5, 45.5, 27).at(0)[:, :2], A)
grow = lambda ring, d: ring * (1 + d / np.linalg.norm(ring, axis=1))[:, None]
ZE, ZT = 18.4, 27.2
skin = lambda s: z(hole + (out - hole) * s, ZE + (ZT - ZE) * (1 - s ** 2.6) ** .62)
S_ = np.unique(np.append(1 - np.linspace(1, 0, 26) ** 1.7, (.66, .80)))
loft("roof", *[skin(s) for s in S_][::-1])
loft("lip", z(hole, ZT), z(hole, ZT - .7), z(grow(hole, .5), ZT - .9), z(grow(hole, .5), ZT - 2.0))
loft("lipglow", z(grow(hole, .46), ZT - .95), z(grow(hole, .46), ZT - 1.5))
loft("under", z(grow(hole, .5), ZT - 2.0), z(out * .985, ZE - 1.2))
path("lip", skin(0), .16, closed=True, sides=6)
for s in (.30, .62):
    path("seam", skin(s) + [0, 0, .02], .07, closed=True, sides=4)
k = np.arange(0, 480, 12)
for a, b in zip(S_[S_ < .98][:-1], S_[S_ < .98][1:]):  # on the same rings as the roof, so that no line sinks into it
    strip("rib", skin(a)[k], skin(b)[k], .10, .05)
near = np.arctan2(out[:, 1], out[:, 0])
for g, n, off in ((-90, 8, 0), (90, 8, 0), (0, 6, 0), (180, 6, 0)):  # the groups of dark louvres near the edge
    for i in range(n):
        q = (i - (n - 1) / 2) * 5.0 + np.sign(i - (n - 1) / 2) * 3
        if g in (-90, 90):
            j = np.hypot(out[:, 0] - q, np.where(np.sign(out[:, 1]) == np.sign(g), 0, 999)).argmin()
        else:
            j = np.hypot(out[:, 1] - q, np.where(np.sign(out[:, 0]) == (1 if g == 0 else -1), 0, 999)).argmin()
        loft("louvre", *[skin(v)[[j - 1, j, (j + 1) % 480]] + [0, 0, .06] for v in S_[(S_ >= .659) & (S_ <= .801)]], closed=False)

# ------------------------------------------------------------- outside: eave, dark strip, white scales over glass that glows
o = lambda d, h: z(grow(out, d), h)
loft("edge", o(0, ZE - .9), o(0, ZE))
loft("under", o(-2.2, ZE - 1.0), o(0, ZE - .9))
loft("glass", o(-2.2, 15.6), o(-2.2, ZE - 1.0))
hs = np.linspace(4.4, 15.6, 11)
for i in range(10):
    loft(f"blue{i}", o(-2.0, hs[i]), o(-2.0, hs[i + 1]))
loft("deck", o(-2.0, 4.0), o(-.7, 4.0), o(-.7, 4.5), o(-2.0, 4.5))
loft("deck", o(-2.0, 15.4), o(-.9, 15.4), o(-.9, 15.8), o(-2.2, 15.8))
loft("window", o(-3.0, .5), o(-3.0, 4.0))
loft("dark", o(-3.0, 4.0), o(-2.0, 4.0))
loft("plinth", o(-1.6, 0), o(-1.6, .5), o(-3.0, .5))
c = o(-1.2, 0)
al = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(c, axis=0, append=c[:1]), axis=1))])
rng = np.random.default_rng(4)
nb = int(al[-1] / 1.75)
at = (np.arange(nb) + .5) * al[-1] / nb
xy = np.column_stack([np.interp(at, al, np.append(c[:, q], c[0, q])) for q in (0, 1)])
d = np.column_stack([np.interp(at + .5, al, np.append(c[:, q], c[0, q]), period=al[-1]) for q in (0, 1)]) - xy
d /= np.linalg.norm(d, axis=1)[:, None]
lay = np.radians(np.where(np.arange(nb) % 2, 13, -13))  # each scale is a little turned
d = np.column_stack([d[:, 0] * np.cos(lay) - d[:, 1] * np.sin(lay), d[:, 0] * np.sin(lay) + d[:, 1] * np.cos(lay)])
for lo, hi in ((4.5, 8.4), (8.4, 12.0), (12.0, 15.4)):
    wide = rng.choice([.55, .95, 1.35, 1.55], nb, p=[.15, .25, .35, .25])
    boxes("scale", np.column_stack([xy, np.full(nb, lo + .06)]), d, np.column_stack([wide, np.full(nb, .16), np.full(nb, hi - lo - .12)]))
m = np.arange(0, 480, 6)
tubes("mullion", np.stack([o(-2.8, .5)[m], o(-2.8, 4.0)[m]], 1), .10, 6)
m = np.arange(0, 480, 16)
tubes("deck", np.stack([o(-1.0, 0)[m], o(-1.0, 4.2)[m]], 1), .22)

# ------------------------------------------------------------- colours of this building
paint("roof", "#e4e8ee" if night else "#eef0f2", .7, spec=.12)
paint("lip", "#8e9cb4" if night else "#c3cbd4", .8, spec=.1)
paint("lipglow", "#4a40c0", .5, "#7a68ff", 1.5 if night else 0)
paint("rib", "#8b97b0" if night else "#d3d8dd", .8, spec=0)
paint("louvre", "#39435e" if night else "#7d8590", .7)
paint("edge", "#f2f5f9", .7)
paint("scale", "#eef2f8", .6, "#dfe6ff", .10 if night else 0)
paint("deck", "#dfe4ea" if night else "#eceff3", .7)
for i in range(10):  # violet at the foot, blue above
    f = i / 9
    g = (lin("#8a6cff") * (1 - f) + lin("#2f7cff") * f) * (1.25 - .55 * f) if night else np.zeros(3)
    paint(f"blue{i}", "#1b2350" if night else "#5a718f", .2)
    q = kit.MATS[f"blue{i}"].node_tree.nodes["Principled BSDF"].inputs
    q["Emission Color"].default_value, q["Emission Strength"].default_value = (*g, 1), 1
paint("violet", "#35308f", .5, "#4a3fd0", .5 if night else 0)
paint("ribbon", "#6a5ce0", .5, "#8574ff", 1.5 if night else 0)

# ------------------------------------------------------------- ground: light only, never seen
import bpy
G = 170.
kit.add("plaza", [(-G, -G, -.02), (G, -G, -.02), (G, G, -.02), (-G, G, -.02)], [(0, 1, 2, 3)])
kit.flush()
bpy.data.objects["plaza"].visible_camera = False
lights(night, (52, 32), 24, .22)
feet = [([grow(out, -1.2)], .7, .65), ([grow(out, .8)], 2.2, .48)]
H = round(W * .74)
S = W / 1600 * 9.4
kit.shoot(f"paris-{light}-{kit.POSE}", W, H, S, (W * .5, H * .565), int(sys.argv[3]) if len(sys.argv) > 3 else 48, feet)
