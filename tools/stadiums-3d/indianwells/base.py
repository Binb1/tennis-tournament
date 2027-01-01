"""What every stadium of round 11 shares: the court, the net, the wall round it, the usual paints, the end."""
import sys

import bpy
import numpy as np
from PIL import Image

import courts
import kit
from kit import boxes, carpet, loft, paint, path, picture, tubes
from look import lights, mats

light = sys.argv[1]
night = light == "live"
W = int(sys.argv[2]) if len(sys.argv) > 2 else 800
SAMPLES = int(sys.argv[3]) if len(sys.argv) > 3 else 32
K, FX, FY = 1.47, 29.4, 16.3  # the court is too big, on purpose (as in Laver)
both = lambda a, b: a if night else b


def begin(seat, under, band, glow="#cfe0ff"):
    kit.start(night)
    kit.POSE = sys.argv[4] if len(sys.argv) > 4 else "full"
    mats(night, seat=seat, under=under, band=band, glow=glow)


def court(kind, inside, around, gain=1.72):
    px = 48
    x, y = np.meshgrid((np.arange(int(FX * 2 * px)) + .5) / px - FX, FY - (np.arange(int(FY * 2 * px)) + .5) / px)
    u, v = x / K, y / K
    f4 = courts.paint(kind, inside, around)
    u0, v0 = round((courts.W - FX / K) * courts.PX), round((courts.H - FY / K) * courts.PX)
    f4 = f4[v0:-v0, u0:-u0][::-1]
    f4 = np.dstack([np.asarray(Image.fromarray(f4[..., k].astype("float32")).resize(x.shape[::-1], Image.LANCZOS)) for k in range(3)])
    f4 = np.clip(f4, 0, 1)
    c = np.where(f4 <= .04045, f4 / 12.92, ((f4 + .055) / 1.055) ** 2.4)
    if night:
        pool = sum(np.exp(-((x - a) / 9.5) ** 2 - ((y - b) / 6.5) ** 2) for a in (-13, 13) for b in (-5, 5))
        c = c * (gain + .4 * gain * pool / pool.max())[..., None]
    c = c * (1 - both(.30, .22) * (np.exp(-((u - .12) / .16) ** 2) * (np.abs(v) < 6.4))[..., None])
    c = c * (1 - .45 * np.exp(-((u - .1) / .7) ** 2 - ((v - 7.5) / .7) ** 2)[..., None])
    paint("floor", "#05080c", .7, picture=picture("floor", c), power=1 if night else 0, spec=.1)
    carpet("floor", FX, FY, .05)
    paint("tape", "#ffffff", .6, "#ffffff", both(.6, 0))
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


def border(yard, closed=True):
    """The low wall round the court: colour of the tournament, a thin white line, plain boards."""
    loft("band", yard.at(.02, 0), yard.at(.02, 1.5), yard.at(.5, 1.5), yard.at(1.6, 1.5))
    path("glowband", yard.at(.05, 1.52), .07, closed=closed, sides=6)
    for x in (-14, 0, 14):
        for s in (-1, 1):
            loft("board", np.array([(x - 1.9, s * (FY - .01), .25), (x + 1.9, s * (FY - .01), .25)]), np.array([(x - 1.9, s * (FY - .01), 1.3), (x + 1.9, s * (FY - .01), 1.3)]), closed=False)
    for s in (-1, 1):
        loft("board", np.array([(s * (FX - .01), -1.9, .25), (s * (FX - .01), 1.9, .25)]), np.array([(s * (FX - .01), -1.9, 1.3), (s * (FX - .01), 1.9, 1.3)]), closed=False)


def straight(yard, xs):
    """The straight stairs must fall on a point of the ring (Poly): nudge the points of the long sides."""
    for q in xs:
        for k in (2, 6):
            ids = np.nonzero(yard.side == k)[0]
            i = ids[np.abs(yard.core[ids, 0] - q).argmin()]
            yard.core[i, 0] = q
            yard.vel[i] = yard.nor[i]


def places(yard, xs, ys, cut=(0,), wedge=(), gy=7.):
    """Stairs of a Poly: at these x and y on the straight parts, at the corners, and at places of the cut corners and fans."""
    got = []
    for k in range(8):
        ids = np.nonzero(yard.side == k)[0]
        t = np.linspace(-1, 1, yard.n)
        half = np.linalg.norm(yard.core[ids[-1]] - yard.core[ids[0]]) / 2
        own = {0: ys, 4: ys, 2: xs, 6: xs}.get(k, ())
        g = (gy, yard.gx)[k // 2 % 2]
        want = [q / half for q in own] if k % 2 == 0 else list(cut)
        if k % 2 == 0:
            want += [s * (g + (half - g) * f) / half for f in wedge if k % 4 == 0 for s in (-1, 1)]
        got += [ids[0]] + [ids[np.abs(t - q).argmin()] for q in want]
    return np.unique(got)


def cap(mat, yard, i, d0, h0, d1, h1, low, up=.6, t=.35):
    """The end wall of a stand that stops at point i of the ring."""
    d = np.linspace(d0, d1, 12)
    h = np.linspace(h0, h1, 12) + up
    top = np.array([yard.at(a, b)[i] for a, b in zip(d, h)])
    al = np.array([-yard.nor[i][1], yard.nor[i][0], 0]) * t
    base = top * [1, 1, 0] + np.outer(np.broadcast_to(low, 12), [0, 0, 1])
    loft(mat, base - al, top - al, top + al, base + al, closed=False)


def masts(at, h0, h1, face, n=4, r=.22):
    """Slim light masts with a rack of lamps. at: (x, y); face: flat directions the lamps look to."""
    for (x, y), f, lo in zip(at, face, np.broadcast_to(h0, len(at))):
        f = np.asarray(f, float) / np.linalg.norm(f)
        a = np.array([-f[1], f[0]])
        tubes("mast", [((x, y, lo), (x, y, h1))], r, 8)
        for k in range(2):
            tubes("mast", [((*(np.array([x, y]) - a * n * .62), h1 - .3 - k * 1.3), (*(np.array([x, y]) + a * n * .62), h1 - .3 - k * 1.3))], .1, 6)
            c = np.array([x, y]) + f * .3 + a * ((np.arange(n) - (n - 1) / 2) * 1.2)[:, None]
            boxes("flood", np.column_stack([c, np.full(n, h1 - .75 - k * 1.3)]), np.tile(a, (n, 1)), (.95, .35, .8))


def paints(stair, stands_line="#c9cbce"):
    paint("stair", stair, .8)
    paint("mast", both("#c3cbdb", "#e6e9ed"), .5)
    paint("board", "#f1f4f8", .6, "#eef6ff", both(.7, 0))
    paint("flood", both("#f2f5f9", "#98a4b3"), .5, "#f2f8ff", both(6, 0))
    paint("lip", both("#8e9cb4", "#b4bfcc"), .8, spec=.1)
    paint("edge", "#f2f5f9", .7)
    paint("deck", both("#dfe4ea", "#eceff3"), .7)
    paint("parapet", stands_line, .8)


def finish(name, feet, ground, margin=38):
    H, S, middle = kit.fit(W, margin)
    G = 200.
    kit.add("plaza", [(-G, -G, ground - .02), (G, -G, ground - .02), (G, G, ground - .02), (-G, G, ground - .02)], [(0, 1, 2, 3)])
    kit.flush()
    bpy.data.objects["plaza"].visible_camera = False
    lights(night, (52, 32), 22, .22)
    kit.shoot(f"{name}-{light}-{kit.POSE}", W, H, S, middle, SAMPLES, feet, ground)
