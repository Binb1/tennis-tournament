"""Qizhong, Shanghai: python shanghai.py live|day [width] [samples] [pose]. x: along the court, y: across. Metres."""
import sys

import numpy as np

import kit
from base import FX, FY, Turn, court, places, wall
from kit import Yard, boxes, lin, loft, paint, path, strip, tubes, z
from look import lights, mats

light = sys.argv[1]
night = light == "live"
W = int(sys.argv[2]) if len(sys.argv) > 2 else 800
kit.start(night)
kit.FAMILY = "shanghai"
kit.PERSON = .46
kit.POSE = sys.argv[4] if len(sys.argv) > 4 else "full"
SEAT = "#1a5fc0" if night else "#1b56a8"
mats(night, seat=SEAT, under="#0d3468", band="#0f6b50", glow="#46e0a4")
paint("stair", "#17325f" if night else "#234675", .8)
court(night, "#6a4fc0", "#3b8247")

# ------------------------------------------------------------- stands: straight round the court, then a full circle
yard = Yard(FX, FY, 5.5, step=.5)
wall(yard, night)
GX = FX - 5.5
D1, H1, M, seat = 12.6, 9.2, 32, .30
DS = D1 / M
write = kit.words("SHANGHAI", FY + 1.6 + 5.05 * DS, 23 * DS, 15, seat)
kit.stand(yard, 1.6, 1.9, M + 2, DS, H1 / M, "seat", "stair", "step", places(yard, [-GX, GX], [-9.4, 0, 9.4]), gap=.62, wide=seat, rise_seat=.22,
          write=write, letters="letters", people=SEAT, levels=(0, .42))
d1, h1 = 1.6 + D1, 1.9 + H1
RIM, ZR = 55., 24.5
a = yard.at(d1 + 1.1)[:, :2]
ring = a / np.linalg.norm(a, axis=1)[:, None] * RIM
up = Turn(a, ring, 20.)
loft("blueband", yard.at(d1 + .7, h1 + .9), yard.at(d1 + .7, h1 + 2.0), yard.at(d1 + 1.2, h1 + 2.0))
loft("ribbon", yard.at(d1 + .66, h1 + 1.2), yard.at(d1 + .66, h1 + 1.8))
U = 28
t = np.linspace(0, 2 * np.pi, 21)[:-1] + .08
an = np.arctan2(a[:, 1], a[:, 0])
up_stairs = np.unique([np.abs(np.angle(np.exp(1j * (an - q)))).argmin() for q in t])
kit.stand(up, 0, h1 + 1.7, U, 20. / U, (ZR - h1 - 2.4) / U, "seat", "stair", "step", up_stairs, gap=.62, wide=.45, rise_seat=.22, people=SEAT, levels=(.48, 1))

# ------------------------------------------------------------- the drum: glass foot, bowl, ring of lattice
T = np.linspace(0, 2 * np.pi, 361)[:-1]
C = lambda r, h: z(np.column_stack([r * np.cos(T), r * np.sin(T)]), h)
loft("rimtop", C(RIM + 3.6, ZR), C(RIM - .6, ZR + .2), C(RIM - .6, ZR - 1.2))
loft("deck", C(RIM + 3.6, ZR - 1.0), C(RIM + 3.6, ZR))
loft("dark", C(RIM + 1.2, 12), C(RIM + 1.2, ZR - 1.0), C(RIM + 3.6, ZR - 1.0))
for i in range(8):  # light behind the lattice, strongest at the foot
    hs = np.linspace(14.6, ZR - 1.2, 9)
    loft(f"blue{i}", C(RIM + 1.4, hs[i]), C(RIM + 1.4, hs[i + 1]))
loft("deck", C(RIM - 4, 9.8), C(RIM + 2.0, 12.2), C(RIM + 4.4, 13.2), C(RIM + 4.4, 14.4), C(RIM + 1.4, 14.6))
loft("window", C(RIM - 3, 1.4), C(RIM - 3, 9.9))
loft("plinth", C(RIM - 1.8, 0), C(RIM - 1.8, 1.2), C(RIM - 3, 1.2))
for h in (1.2, 4.0, 6.8):
    loft("mullion", C(RIM - 2.7, h), C(RIM - 2.7, h + .22), C(RIM - 3, h + .22))
m = np.arange(0, 360, 4)
tubes("mullion", np.stack([C(RIM - 2.7, 1)[m], C(RIM - 2.7, 10)[m]], 1), .09, 6)
m = np.arange(0, 360, 12)
tubes("deck", np.stack([C(RIM - 1.0, 0)[m], C(RIM + 2.2, 12.4)[m]], 1), .28)
foot, top = C(RIM + 4.0, 14.4), C(RIM + 3.4, ZR - .8)
m = np.arange(0, 360, 6)
tubes("steel", np.concatenate([np.stack([foot[m], top[(m + 3) % 360]], 1), np.stack([foot[(m + 6) % 360], top[(m + 3) % 360]], 1)]), .15, 6)

# ------------------------------------------------------------- eight petals, turned open like a flower
N1, N2 = 41, 13
TWIST = 20
R0, R1 = 67., 47.5
u = np.linspace(0, 1, N1)
bend = np.radians(-9 + 47 * u ** 1.35)
rad = R0 + (R1 - R0) * u ** .95
mid = np.column_stack([rad * np.cos(bend), rad * np.sin(bend)])
tan = np.gradient(mid, u, axis=0)
tan /= np.linalg.norm(tan, axis=1)[:, None]
nrm = np.column_stack([tan[:, 1], -tan[:, 0]])
half = np.interp(u, [0, .10, .25, .45, .65, .82, .93, 1], [18.0, 19.6, 18.6, 14.0, 8.4, 4.2, 1.8, .15])
half = np.convolve(np.pad(half, 3, "edge"), np.ones(7) / 7, "valid")
half[-1] = .1
ridge = np.interp(u, np.linspace(0, 1, 9), [26.4, 31.4, 35.4, 36.6, 35.6, 33.4, 31.2, 29.4, 28.2])
ridge = np.convolve(np.pad(ridge, 3, "edge"), np.ones(7) / 7, "valid")
low = np.interp(u, [0, .3, .6, 1], [24.4, 25.4, 26.6, 27.9])


def petal(turn):
    c, s = np.cos(turn), np.sin(turn)
    sides = []
    for g in (-1, 1):
        v = np.linspace(0, 1, N2)
        xy = mid[:, None] + nrm[:, None] * (g * half[:, None] * v)[..., None]
        xy = xy - tan[:, None] * (3.2 * (1 - v)[None] * np.exp(-(u / .22) ** 2)[:, None])[..., None]  # the outer edge has a point
        h = ridge[:, None] + (low - ridge)[:, None] * (v ** 1.0 * .72 + v ** 2 * .28)
        p = np.dstack([xy[..., 0] * c - xy[..., 1] * s, xy[..., 0] * s + xy[..., 1] * c, h])
        sides.append(p)
        rows = list(p) if g < 0 else list(p[::-1])
        loft("panel" if g > 0 else "panel2", *rows, closed=False)
        loft("petalunder", *[q - [0, 0, .7] for q in rows[::-1]], closed=False)
        for j in (4, 8):
            strip("rib", p[:-1, j], p[1:, j], .09, .05)
        for i in range(5, N1 - 8, 5):
            strip("rib", p[i, :-1], p[i, 1:], .09, .05)
        path("edge", p[:, -1] - [0, 0, .3], .34, sides=6)
        path("edge", p[0] - [0, 0, .3], .34, sides=6)
    path("edge", sides[0][:, 0] + [0, 0, .02], .16, sides=6)
    # What carries it: two arms from the ring of the drum.
    for i, g in ((14, -.45), (14, .45), (24, 0)):
        p = sides[0 if g < 0 else 1][i, int(abs(g) * (N2 - 1))]
        r = p[:2] / np.linalg.norm(p[:2])
        tubes("steel", [(np.append(r * (RIM + 1.5), ZR), p - [0, 0, .8])], .28)


for i in range(8):
    petal(i * np.pi / 4 + np.radians(TWIST))

# ------------------------------------------------------------- colours of this building
paint("panel", "#dfe4ec" if night else "#eef1f5", .6, spec=.2)
paint("panel2", "#c3ccdb" if night else "#dfe5ec", .6, spec=.2)
paint("petalunder", "#5a6684" if night else "#8d97a6", .8, "#5a7cff", .10 if night else 0)
paint("rib", "#7f8cab" if night else "#c3cad3", .8, spec=0)
paint("edge", "#f4f7fb", .6, "#dfe8ff", .16 if night else 0)
paint("rimtop", "#aab4c8" if night else "#dfe4ea", .8, spec=.1)
paint("deck", "#dfe4ea" if night else "#eceff3", .7)
for i in range(8):
    f = i / 7
    g = (lin("#7f8cff") * 1.25 * (1 - f) + lin("#3b3f9c") * .7 * f) if night else np.zeros(3)
    paint(f"blue{i}", "#1a2246" if night else "#5b7391", .2)
    q = kit.MATS[f"blue{i}"].node_tree.nodes["Principled BSDF"].inputs
    q["Emission Color"].default_value, q["Emission Strength"].default_value = (*g, 1), 1
paint("blueband", "#12479c", .5, "#1458c4", .5 if night else 0)
paint("ribbon", "#2f7be0", .5, "#3ea2ff", 1.35 if night else 0)

# ------------------------------------------------------------- ground: light only, never seen
import bpy
G = 170.
kit.add("plaza", [(-G, -G, -.02), (G, -G, -.02), (G, G, -.02), (-G, G, -.02)], [(0, 1, 2, 3)])
kit.flush()
bpy.data.objects["plaza"].visible_camera = False
lights(night, (52, 32), 24, .22)
c2 = lambda r: C(r, 0)[:, :2]
feet = [([c2(RIM - 1.5)], .8, .65), ([c2(RIM + 1)], 2.6, .5), ([c2(RIM + 9)], 7, .22)]
H = round(W * .70)
S = W / 1600 * 9.5
kit.shoot(f"shanghai-{light}-{kit.POSE}", W, H, S, (W * .505, H * .654), int(sys.argv[3]) if len(sys.argv) > 3 else 48, feet)
