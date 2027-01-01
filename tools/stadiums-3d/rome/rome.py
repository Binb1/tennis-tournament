"""Campo Centrale, Foro Italico: python rome.py empty|full|up|map live|day [width] [samples].  x: along the court, y: across. Metres."""
import sys

import bpy
import numpy as np

import courts
import kit
from kit import Yard, boxes, carpet, lin, loft, paint, path, picture, strip, tubes
from look import lights, mats

state, light = sys.argv[1:3]
night = light == "live"
W = int(sys.argv[3]) if len(sys.argv) > 3 else 800
kit.start(night)
kit.POSE = state
STONE, INK = "#c9c1b2" if night else "#d8d1c3", "#c02d36" if night else "#8c1f28"  # travertine; ROMA in the dark red of the city
mats(night, seat=STONE, under="#a39a8a" if night else "#bdb5a6", band="#26383a", glow="#fff0cf")

# ------------------------------------------------------------- clay: court 1.3 times too big, on purpose
K = 1.30
FX, FY = 25.0, 15.0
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


# ------------------------------------------------------------- the bowl: straight sides, corners in short facets, everything parallel to the court
yard = Yard(FX, FY, 4.5, step=.5, arc=7)
WALL = 1.5
loft("band", yard.at(0, 0), yard.at(0, WALL), yard.at(1.2, WALL))
path("glowband", yard.at(.04, WALL + .04), .10, closed=True, sides=6)
for g in (-1, 1):  # plain boards
    for xb in (-14, 14):
        boxes("board", [(xb, g * (FY - .04), .3)], [(1, 0)], (3.8, .06, .95))


def places(xs, ys, turns=()):
    """Stairs at these x on the long sides, these y on the short ones, and at these angles in the corners."""
    c, m_ = yard.at(0), yard.nor
    flat = [np.where(m_[:, 1] * g > .999, np.abs(c[:, 0] - v), 1e9).argmin() for g in (-1, 1) for v in xs]
    ends = [np.where(m_[:, 0] * g > .999, np.abs(c[:, 1] - v), 1e9).argmin() for g in (-1, 1) for v in ys]
    turn = [((m_ - [np.cos(t_), np.sin(t_)]) ** 2).sum(1).argmin() for t_ in np.radians(turns)]
    return np.unique(flat + ends + turn)


# Clothes: ivory, stone and grey, cut by dark blue and brown; small touches of the red of the city.
ROME = [("#f2e8d4", 25), ("#dfd1b8", 23), ("#fdfaf3", 14, .5), ("#c3b294", 14), ("#94836b", 8), ("#2a3042", 6), ("#4a3b2e", 4), ("#a83a2c", 4, .3), ("#9fb0c4", 2)]
code = lambda c: "#" + "".join(f"{round(255 * (v * 12.92 if v < .0031 else 1.055 * v ** (1 / 2.4) - .055)):02x}" for v in np.clip(c, 0, 1))
warmer = lambda by: [(code(lin(c) * by), *more) for c, *more in ROME] if night else ROME
S0 = 13.1


def glow(h, nor):
    """How bright each row is: at night the light comes from the court; the near stand turns its back to us."""
    near = np.clip(-nor[:, 1] * 2 - .9, 0, 1)
    if not night:
        return 1 - .10 * h - .08 * near
    far, back = 1.0 - .47 * h, np.maximum(.75 - 1.1 * h, .34)
    return far * (1 - near) + back * near


D1, Z1 = 8.8, 6.6  # the lower tier ends at the walkway that goes all the way round
D2, Z2 = 10.9, 8.2
D3, Z3 = 24.2, 20.4
more = dict(glow=glow, person=4.4 / S0, ink=INK, patch=2.0, shade="#40342a")
n0 = 20
kit.stand(yard, 1.2, 1.9, n0, (D1 - 1.2) / n0, (Z1 - 1.9) / n0, "seat", "stair", "step", places([-17, -6, 6, 17], [-8, 8]), gap=.6, wide=.43, rise_seat=.22,
          levels=(0, .3), people=STONE, family=warmer([1.06, .97, .86]), **more)
loft("walk", yard.at(D1, Z1 - .3), yard.at(D1, Z1 + .15), yard.at(D2 - .4, Z1 + .15))
loft("stone", yard.at(D2 - .4, Z1 + .15), yard.at(D2 - .4, Z2 + .35), yard.at(D2, Z2 + .35), yard.at(D2, Z2 - .4))
loft("ribbon", yard.at(D2 - .44, Z2 - .35), yard.at(D2 - .44, Z2 + .1))
n1 = 34
dd, dz = (D3 - D2) / n1, (Z3 - Z2) / n1
write = lambda p, w, d: np.zeros(len(p))  # no word in the seats
UP = code(lin(STONE) * [1.22, .98, .70]) if night else STONE  # the sky is blue: the stone makes up for it
paint("seat up", UP, .8)
paint("step up", code(lin(UP) * .7), .9)
kit.stand(yard, D2, Z2, n1, dd, dz, "seat up", "stair", "step up", places([-20, 20], [-9, 0, 9], [35, 62, 118, 145, 215, 242, 298, 325]), gap=.6, wide=.33, rise_seat=.22,
          write=write, letters="letters", levels=(.38, 1), people=UP, family=warmer([1.22, .98, .70]), **more)

# ------------------------------------------------------------- the rim: a pale raised walkway, open to the sky, with a low wall
RW = 2.0
loft("stone", yard.at(D3, Z3 - .5), yard.at(D3, Z3 + .25), yard.at(D3 + .3, Z3 + .25), yard.at(D3 + .3, Z3 - .1), yard.at(D3 + RW, Z3 - .1),
     yard.at(D3 + RW, Z3 + 1.0), yard.at(D3 + RW + .5, Z3 + 1.0), yard.at(D3 + RW + .5, Z3 - 2.3), yard.at(D3 + .6, Z3 - 2.6))
path("rimlight", yard.at(D3 + RW + .25, Z3 + 1.04), .10, closed=True, sides=6)

# ------------------------------------------------------------- outside: leaning ribs of concrete, dark bays between them, a stone foot
OUT = D3 + RW
loft("bay", yard.at(OUT - 3.6, 0), yard.at(OUT - 1.6, Z3 - 2.4))
for h in (4.6, 9.6, 14.2):  # galleries between the ribs
    o = OUT - 3.6 + h / 9.
    loft("walk", yard.at(o - .6, h), yard.at(o + 1.3, h), yard.at(o + 1.3, h - .5), yard.at(o - .6, h - .5))
loft("glassy", yard.at(OUT - 2.9, .9), yard.at(OUT - 2.5, 4.1))
loft("glassy", yard.at(OUT - 2.7, 5.2), yard.at(OUT - 2.35, 8.9))
loft("stone", yard.at(OUT - .9, 0), yard.at(OUT - .9, 1.1), yard.at(OUT - 3, 1.1))
ringy = yard.at(OUT)
run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(np.vstack([ringy, ringy[:1]]), axis=0), axis=1))])
N = 84
for t_ in (np.arange(N) + .5) / N * run[-1]:  # the ribs
    k = min(np.searchsorted(run, t_, "right") - 1, len(ringy) - 1)
    f = (t_ - run[k]) / max(run[k + 1] - run[k], 1e-9)
    k2 = (k + 1) % len(ringy)
    nor = yard.nor[k] * (1 - f) + yard.nor[k2] * f
    nor /= np.linalg.norm(nor)
    core = (yard.core[k] + yard.nor[k] * yard.r) * (1 - f) + (yard.core[k2] + yard.nor[k2] * yard.r) * f
    side = np.array([-nor[1], nor[0]]) * .32
    prof = [(OUT - 3.8, 0), (OUT - .5, 0), (OUT + .35, Z3 - 2.2), (OUT - 2.2, Z3 - 2.4)]
    v = [(*(core + nor * d + s_ * side), h) for s_ in (-1, 1) for d, h in prof]
    kit.add("rib", v, [(0, 1, 2, 3), (7, 6, 5, 4), (1, 5, 6, 2)])

# ------------------------------------------------------------- slim light masts on the rim, a press box on the left end, a dark screen
for x_, y_ in ((-22, 1), (22, 1), (-22, -1), (22, -1)):
    y0 = y_ * (FY + D3 + RW - .4)
    tubes("steel", [((x_, y0, Z3 - .2), (x_, y0 - y_ * .6, Z3 + 9.5))], .22)
    tubes("steel", [((x_ - 2.6, y0 - y_ * .6, Z3 + h), (x_ + 2.6, y0 - y_ * .6, Z3 + h)) for h in (8.3, 9.5)], .09)
    boxes("flood", [(x_ + q, y0 - y_ * .85, Z3 + h - .35) for q in (-2.1, -1.05, 0, 1.05, 2.1) for h in (8.3, 9.5)], [(1, 0)] * 10, (.85, .3, .75))
xb = -(FX + D3 + RW - .7)
boxes("stone", [(xb, 0, Z3 - .1)], [(0, 1)], (26, 2.6, 2.7))
boxes("glassy", [(xb + 1.32, 0, Z3 + .5)], [(0, 1)], (25, .06, 1.6))
boxes("glassy", [(xb - 1.32, 0, Z3 + .5)], [(0, 1)], (25, .06, 1.6))
boxes("roofslab", [(xb, 0, Z3 + 2.6)], [(0, 1)], (27, 3.6, .3))

paint("stair", "#8d8473" if night else "#a59c8b", .8)
paint("letters", INK, .6)
paint("walk", "#aba497" if night else "#d9d3c7", .8, spec=.1)
paint("stone", "#ddd0b8" if night else "#e9e4d9", .8, spec=.1)
paint("rib", "#c4b8a2" if night else "#dcd6ca", .85, spec=.1)
paint("roofslab", "#c5c9cf" if night else "#eef0f1", .7)
paint("bay", "#16181c" if night else "#5a5a5a", .9, spec=0)
paint("glassy", "#2a2520" if night else "#4d5b68", .3, "#ffd49a", .62 if night else 0)
paint("ribbon", "#d8d0c0", .5, "#ffe0b4", .72 if night else 0)
paint("rimlight", "#f4efe4", .5, "#fff0d2", 1.6 if night else 0)
paint("board", "#3a5558", .6, "#3f6266", .8 if night else 0)
paint("flood", "#f2f5f9" if night else "#aab3bd", .5, "#f2f8ff", 6 if night else 0)

# ------------------------------------------------------------- ground: light only, never seen; the shadow is drawn on the picture
G = 160.
kit.add("plaza", [(-G, -G, -.02), (G, -G, -.02), (G, G, -.02), (-G, G, -.02)], [(0, 1, 2, 3)])
kit.flush()
bpy.data.objects["plaza"].visible_camera = False
lights(night, (52, 32), 22, .22)
feet = [([yard.at(OUT - .3)[:, :2]], .7, .65), ([yard.at(OUT + .6)[:, :2]], 2.1, .48)]
H = round(W * .785)
kit.shoot(f"rome-{light}-{state}", W, H, W / 1600 * S0, (W * .5, H * .585), int(sys.argv[4]) if len(sys.argv) > 4 else 48, feet)
