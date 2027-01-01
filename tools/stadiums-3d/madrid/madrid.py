"""Caja Magica, Madrid (Dominique Perrault): silver plates at several heights on a box of metal mesh that glows from inside;
the lid of the big court slid back and tilted open above its opening; two small courts in front; clay; red seats above, light grey below."""
import numpy as np

import bpy
import kit
from base import *
from kit import Poly, boxes, fill, loft, paint, path, strip, tubes, z

GREY, RED = both("#a8a69f", "#b4b8bc"), both("#c2262e", "#bf2a30")
kit.PERSON = .474
kit.LIGHT = both((1.15, 1.02), (1.05, .95))
kit.crowd.SKIN = "#dcb592"
# natural clothes, warm; the red of the seats only peeps through at the top
LOW = [("#dccfb6", 17, .3), ("#2c2f38", 20), ("#8b8f97", 15), ("#c69d74", 16, .5), ("#ecebe6", 11, .5), ("#33507d", 9), ("#b8453a", 6, .4), ("#6d4b38", 4), ("#74b9d6", 2)]
HIGH = [("#d8c8ae", 17), ("#2c2c35", 21), ("#b5322f", 14), ("#c0946c", 17), ("#e6e1d6", 9), ("#7f838c", 9), ("#33507d", 7), ("#6d4b38", 4), ("#74b9d6", 1)]
begin(GREY, "#4b4e54", both("#16233c", "#1b2b49"), "#cfe6f5")
court("clay", both("#cc6a2b", "#cf6b2e"), both("#b45822", "#ba5e28"), gain=1.28)


class Rect(Poly):
    """Four sides, corners at 45 degrees; the same names of sides as Poly (0 right, 2 far, 4 left, 6 near)."""

    def __init__(self, hx, hy, n=121, gx=0., gy=0.):
        V = np.array([(hx, -hy), (hx, hy), (-hx, hy), (-hx, -hy)], float)
        core, nor, vel, side = [], [], [], []
        for k in range(4):
            a, b = V[k], V[(k + 1) % 4]
            half = np.linalg.norm(b - a) / 2
            d = (b - a) / (2 * half)
            N = np.array([d[1], -d[0]])
            t = np.linspace(-half, half, n)
            g = (gy, gx)[k % 2]
            f = np.clip((np.abs(t) - g) / (half - g), 0, 1)
            core += list((a + b) / 2 + d * t[:, None])
            vel += list(N + d * (np.sign(t) * f)[:, None])
            nor += [N] * n
            side += [2 * k] * n
        self.core, self.nor, self.vel, self.side, self.n, self.gx = np.array(core), np.array(nor), np.array(vel), np.array(side), n, gx
        self.wall = 1e9


# ------------------------------------------------------------- round the court: a navy wall with light blue bands; the stands
GX, GY = 24., 12.
yard = Rect(FX, FY, gx=GX, gy=GY)
near = lambda k, v: (lambda ids: ids[np.abs(yard.core[ids] @ ((0, 1) if k % 4 == 0 else (1, 0)) - v).argmin()])(np.nonzero(yard.side == k)[0])
stair = lambda xs, ys: np.unique([near(k, v) for k in (2, 6) for v in xs] + [near(k, v) for k in (0, 4) for v in ys] + [np.nonzero(yard.side == k)[0][0] for k in (0, 2, 4, 6)])
loft("band", yard.at(.02, 0), yard.at(.02, 1.5), yard.at(.3, 1.5), yard.at(.3, 1.2), yard.at(1.6, 1.2))
quad = lambda a, b, h0, h1: (np.array([(*a, h0), (*b, h0)]), np.array([(*a, h1), (*b, h1)]))
for s in (-1, 1):
    for x in (-19.6, 0, 19.6):
        loft("board", *quad((x - 6.6, s * (FY - .01)), (x + 6.6, s * (FY - .01)), .3, 1.2), closed=False)
    loft("board", *quad((s * (FX - .01), -9), (s * (FX - .01), 9), .3, 1.2), closed=False)
M, DS, RS, seat = 24, 13.3 / 24, 8. / 24, .43
kit.FAMILY = LOW
kit.stand(yard, 1.6, 1.9, M + 2, DS, RS, "seat", "stair", "step", stair([-GX, -8, 8, GX], [-GY, -4, 4, GY]), gap=.62, wide=seat, rise_seat=.22, people=GREY, levels=(0, .45))
d1, h1 = 1.6 + M * DS, 1.9 + M * RS
loft("dark", yard.at(d1 + 1.1, h1 - .2), yard.at(d1 + 1.1, h1 + 1.))
loft("parapet", yard.at(d1 + .45, h1 + .8), yard.at(d1 + .45, h1 + 1.6), yard.at(d1 + .7, h1 + 1.6), yard.at(d1 + .7, h1 + .8))
yard.wall = 52.6
d2, h2, UN = d1 + .7, h1 + 1.5, 26
UD, UR = 14.8 / UN, 10. / UN
kit.FAMILY = HIGH
kit.stand(yard, d2, h2, UN, UD, UR, "seatred", "stair", "stepred", stair([-GX, -8, 8, GX], [-GY, -4, 4, GY]), gap=.62, wide=.43, rise_seat=.22, people=RED, levels=(.5, 1))
d3, h3 = d2 + UN * UD, h2 + UN * UR

# ------------------------------------------------------------- the plates of the roof
GZ = -4.
T, T2 = 23.6, 22.2  # the big court, the strip with the two small ones
X0, X1, Y1 = -58., 55., 68.
YM, Y0 = -47.5, -73.
HX, HN, HF = 47.5, -41.5, 42.4
rng = np.random.default_rng(4)
TONES = 4


def ring(a, b, c, d, h, tilt=0.):
    """A rectangle x a..b, y c..d at height h; tilt: how much higher the near edge is."""
    return np.array([(b, c, h + tilt), (b, d, h), (a, d, h), (a, c, h + tilt)], float)


def plate(a, b, c, d, h, planks, way, thick=0., tilt=0., fine=4):
    """Long panels side by side, each a slightly different grey, a dark joint between them, hairlines inside.
    way 'x' or 'y': the direction of the panels. thick: with a real edge all round."""
    H_ = lambda y: h + tilt * (d - y) / (d - c)
    for i in range(planks):
        f0, f1 = i / planks, (i + 1) / planks
        p = (a, b, c + (d - c) * f0, c + (d - c) * f1) if way == "x" else (a + (b - a) * f0, a + (b - a) * f1, c, d)
        q = np.array([(p[1], p[2], H_(p[2])), (p[1], p[3], H_(p[3])), (p[0], p[3], H_(p[3])), (p[0], p[2], H_(p[2]))])
        fill(f"tone{(i * 3 + int(abs(a) + abs(c))) % TONES}", q)
        for j in range(fine + 1):
            g = j / fine
            if way == "x":
                y = p[2] + (p[3] - p[2]) * g
                l_ = np.array([(a, y, H_(y))]), np.array([(b, y, H_(y))])
            else:
                x = p[0] + (p[1] - p[0]) * g
                l_ = np.array([(x, c, H_(c))]), np.array([(x, d, H_(d))])
            if j in (0, fine):
                if (i, j) not in ((0, 0), (planks - 1, fine)):
                    strip("joint", *l_, .28, .05)
            else:
                strip("hair", *l_, .07, .03)
    if thick:
        up, lo = ring(a, b, c, d, h, tilt), ring(a, b, c, d, h - thick, tilt)
        loft("fascia", lo, up)
        fill("lidunder", lo[::-1])


OV = 1.5  # the roof steps out over the mesh
plate(X0 - OV, -HX, YM, Y1, T, 2, "y")
plate(HX, X1 + OV, YM, Y1, T, 1, "y")
plate(-HX, HX, YM, HN, T, 1, "x", fine=2)
plate(-HX, HX, HF, Y1, T, 3, "x")
loft("fascia", ring(X0 - OV, X1 + OV, YM, Y1, T - 2.), ring(X0 - OV, X1 + OV, YM, Y1, T))
hole = lambda g, h: ring(-HX - g, HX + g, HN - g, HF + g, h)
loft("fascia", hole(0, T), hole(0, T - 1.1))
loft("under", hole(0, T - 1.1), hole(6, T - 1.1))
loft("dark", yard.at(d3, h3 - UR), yard.at(d3 + .1, T - 1.))

# the strip in front: roof, two openings, two small lids slid to both ends
A1, A2, C1, C2 = (-31., -8.), (7., 30.), -66., -52.
for a, b in ((X0 - OV, A1[0]), (A1[1], A2[0]), (A2[1], X1 + OV)):
    plate(a, b, Y0 - OV, YM, T2, 3 if b - a > 20 else 2, "y", fine=4)
for a, b in (A1, A2):
    plate(a, b, Y0 - OV, C1, T2, 1, "x", fine=4)
    plate(a, b, C2, YM, T2, 1, "x", fine=3)
    loft("fascia", ring(a, b, C1, C2, T2), ring(a, b, C1, C2, T2 - 1.6))
    loft("under", ring(a, b, C1, C2, T2 - 1.6), ring(a - 3, b + 3, C1 - 3, C2 + 3, T2 - 1.6))
    r_ = lambda g, k, h: ring(a - g, b + g, C1 - k, C2 + k, h)
    n_ = 7
    for i in range(n_):  # a few rows of red seats down to the clay
        f = lambda v: (2.5 - 5.5 * v, 2.5 - 5.1 * v, T2 - 2.4 - 5.2 * v)
        p, q = f(i / n_), f((i + 1) / n_)
        loft("smallred", r_(*p), r_(p[0], p[1], q[2]), r_(*q))
    fill("smallclay", r_(-3., -2.6, T2 - 7.6))
    m_ = r_(-5.4, -3.9, T2 - 7.52)
    path("tape", m_, .05, closed=True, sides=4)
    tubes("tape", [((m_[0] + m_[3]) / 2 * [1, 1, 1], (m_[1] + m_[2]) / 2)], .05, 4)
loft("fascia", ring(X0 - OV, X1 + OV, Y0 - OV, YM, T2 - 1.8), ring(X0 - OV, X1 + OV, Y0 - OV, YM, T2))
plate(X0 - 7, A1[0] + 1.5, Y0 - 7.5, YM - 5.5, T2 + 3.6, 3, "y", thick=2.2)
plate(A2[1] - 1.5, X1 + 4., Y0 + 4.5, YM + 5, T2 + 4.6, 3, "y", thick=2.2)

# the big lid: over the far edge of the opening, its near edge lifted; lattice below, warm light
LX, LA, LB_, UP, LIFT, TH = 49.5, HF - 6.5, Y1 + 12., T + 3.2, 12.5, 2.8
plate(-LX, LX, LA, LB_, UP, 4, "x", thick=TH, tilt=LIFT)
und = lambda y: UP - TH + LIFT * (LB_ - y) / (LB_ - LA)
xs = np.linspace(-LX + 1.5, LX - 1.5, 13)
for y in (HF + 1.6, HF + 13.):  # two trusses across
    top_, low_ = und(y) - .3, T + .2
    tubes("lattice", [((-LX + 1.5, y, top_), (LX - 1.5, y, top_))], .2, 6)
    tubes("lattice", [((a, y, low_ if i % 2 else top_), (b, y, top_ if i % 2 else low_)) for i, (a, b) in enumerate(zip(xs[:-1], xs[1:]))], .17, 6)
for x in xs:
    tubes("lattice", [((x, LA + .6, und(LA + .6) - .3), (x, LB_ - 2, und(LB_ - 2) - .3))], .16, 5)
loft("glowwall", *quad((-LX + 2, HF + 15), (LX - 2, HF + 15), T, und(HF + 15)), closed=False)

# ------------------------------------------------------------- the box: a skin of metal mesh, lit from inside, on a recessed dark base
W0 = GZ + 4.6


def inside(L, h, seed):
    """What one sees through the mesh at night: floors, raking stands and warm light, brighter low down. Light values."""
    s = 8
    g = np.random.default_rng(seed)
    y, x = np.mgrid[0:int(h * s), 0:int(L * s)] / s
    up = y / h  # 0 at the top of the picture
    bays = np.repeat(g.uniform(.62, 1.25, int(L / 5.7) + 2), int(5.7 * s))[:x.shape[1]]
    I = (.10 + 1.0 * up ** 2.2) * bays
    for f in (.34, .67):  # floors
        I = I * (1 - .60 * np.exp(-((up - f) / .022) ** 4)) + .55 * np.exp(-np.clip(up - f - .02, 0, 1) / .05) * (up > f + .02) * bays
    d = np.abs((x + up * h * .8) % 11.4 - 5.7) / 1.25  # raking beams of the stands
    I = I * (1 - .38 * (d < .38))
    c = np.dstack([I * 1., I * .52, I * .17])
    return c.astype("float32")


def wall(a, b, top, seed):
    a, b = np.array(a, float), np.array(b, float)
    L = np.linalg.norm(b - a)
    u = (b - a) / L
    out = np.array([u[1], -u[0]])
    name = f"inside{seed}"
    paint(name, both("#1a1410", "#5c5f63"), .9, picture=kit.picture(name, inside(L, top - W0, seed) if night else inside(L, top - W0, seed).mean(2, keepdims=True).repeat(3, 2) * .55 + .03), power=1.05 if night else 0, spec=0)
    me = bpy.data.meshes.new(name)
    p, q = a - out * 1.6, b - out * 1.6
    me.from_pydata([(*p, W0), (*q, W0), (*q, top), (*p, top)], [], [(0, 1, 2, 3)])
    me.uv_layers.new().data.foreach_set("uv", [0, 0, 1, 0, 1, 1, 0, 1])
    me.materials.append(kit.MATS[name])
    bpy.context.scene.collection.objects.link(bpy.data.objects.new(name, me))
    loft("mesh2", *quad(a, b, W0, top), closed=False)
    n = round(L / .95)
    pts = a + (b - a) * (np.arange(n + 1) / n)[:, None]
    tubes("wire", [((*p_, W0), (*p_, top)) for p_ in pts], .055, 4)
    n = round(L / 5.7)
    pts = a + (b - a) * (np.arange(n + 1) / n)[:, None]
    tubes("rod", [((*(p_ + out * .05), W0), (*(p_ + out * .05), top)) for p_ in pts], .13, 6)
    tubes("rod", [((*(a + out * .05), v), (*(b + out * .05), v)) for v in (W0, top - .1)], .15, 6)
    tubes("column", [((*(p_ - out * .8), GZ), (*(p_ - out * .8), W0)) for p_ in pts], .3, 8)
    loft("base", *quad(a - out * 3.2 + u * 3.2, b - out * 3.2 - u * 3.2, GZ, W0), closed=False)
    loft("base", *[np.array([(*(a - out * g), W0), (*(b - out * g), W0)]) for g in (0, 3.2)], closed=False)


wall((X0, Y0), (X1, Y0), T2 - 1.7, 1)
wall((X0, YM), (X0, Y0), T2 - 1.7, 2)
wall((X0, Y1), (X0, YM), T - 1.9, 3)
wall((X1, Y0), (X1, YM), T2 - 1.7, 4)
wall((X1, YM), (X1, Y1), T - 1.9, 5)
wall((X1, Y1), (X0, Y1), T - 1.9, 6)

# lamps: a row of small warm ones under the far and the right edge of the opening
v = np.arange(-44, 45, 4.)
boxes("flood", np.column_stack([v, np.full(len(v), HF - .2), np.full(len(v), T - 1.6)]), np.tile([1., 0], (len(v), 1)), (.9, .3, .3))
v = np.arange(-36, 39, 4.)
boxes("flood", np.column_stack([np.full(len(v), HX - .2), v, np.full(len(v), T - 1.6)]), np.tile([0, 1.], (len(v), 1)), (.9, .3, .3))

paints(both("#4b4c50", "#83878c"), both("#8b8c8e", "#b9bcbf"))
paint("seatred", RED, .7, spec=.2)
paint("stepred", "#5c181b", .9, spec=.1)
paint("smallred", both("#a5322d", "#a83335"), .8, "#c03a28", both(.05, 0), spec=.1)
paint("smallclay", both("#d0702f", "#c9682f"), .8, "#d0702f", both(.30, 0), spec=.1)
paint("band", both("#16233c", "#1b2b49"), .6, spec=.2)
paint("board", both("#5fb9dc", "#86d2ee"), .6, "#5fb9dc", both(.62, 0))
for i, g in enumerate((.90, 1.01, .95, 1.06)):
    c = np.array(both((186, 176, 159), (196, 197, 196))) * g
    paint(f"tone{i}", "#%02x%02x%02x" % tuple(int(q) for q in c), .42, metal=.25, spec=.4)
paint("fascia", both("#cfc4b2", "#e2e4e4"), .5, spec=.3)
paint("joint", both("#2f3034", "#7d8083"), .7)
paint("hair", both("#625e57", "#a9abab"), .7)
paint("lidunder", both("#4a4540", "#6a6c6e"), .8, "#ffb873", both(.10, 0))
paint("glowwall", both("#33302e", "#55585b"), .9, "#ff9a42", both(.16, 0), spec=0)
paint("lattice", both("#d8cfc2", "#d9dbdc"), .5, "#ffd9a8", both(.35, 0))
paint("mesh2", both("#76746f", "#b9bbbc"), .5, metal=.2, spec=.4)
kit.MATS["mesh2"].node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = both(.30, .50)
paint("wire", both("#8f8a80", "#cfd2d2"), .5)
paint("rod", both("#77767a", "#b4b7b8"), .5)
paint("column", both("#6f7076", "#c4c7c9"), .6)
paint("base", both("#17171a", "#2b2d31"), .9, "#ffb060", both(.05, 0), spec=.1)
paint("flood", both("#fff4e2", "#a4a9ae"), .5, "#fff0d6", both(5, 0))
if night:
    kit.panel(3300, (1, .62, .30), (0, HF + 8, T + 5), (80, 10), 160)
    kit.panel(7000, (1, .80, .56), (0, 0, 21), (60, 40), 170)  # the clay sends warm light back to the stands
out = lambda g: ring(X0 - g, X1 + g, Y0 - g, Y1 + g, 0)[:, :2]
finish("madrid", [([out(-3)], .8, .62), ([out(.5)], 2.2, .5)], GZ)
