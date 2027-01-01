"""What every hard court of this family shares: the floor with its furniture, the wall round it, a bowl that turns round."""
import numpy as np

import kit
from kit import Yard, boxes, lin, loft, paint, path, tubes, z

K, FX, FY = 1.47, 29.4, 16.3


def court(night, inside, around, surface="hard"):
    kit.floor(surface, FX, FY, K, night, inside, around)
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


def wall(yard, night, boards=8):
    """The wall round the floor: band, light on its edge, plain boards."""
    paint("board", "#f1f4f8", .6, "#eef6ff", 1.1 if night else 0)
    loft("band", yard.at(.02, 0), yard.at(.02, 1.5), yard.at(.5, 1.5), yard.at(1.6, 1.5))
    path("glowband", yard.at(.05, 1.52), .07, closed=True, sides=6)
    c, c2 = yard.at(-.03, .25), yard.at(-.03, 1.3)
    al = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))])
    for i in range(boards):
        a = (i + .5) * al[-1] / boards
        g = np.nonzero((al >= a - 1.9) & (al <= a + 1.9))[0]
        loft("board", c[g], c2[g], closed=False)


def places(yard, xs, ys, turns=(30, 60)):
    """Stairs at these x on the long sides and these y on the short ones, and in each corner."""
    c, m = yard.at(0), yard.nor
    flat = [np.where(m[:, 1] * g > .999, np.abs(c[:, 0] - v), 1e9).argmin() for g in (-1, 1) for v in xs]
    ends = [np.where(m[:, 0] * g > .999, np.abs(c[:, 1] - v), 1e9).argmin() for g in (-1, 1) for v in ys]
    turn = [((m - [np.cos(t), np.sin(t)]) ** 2).sum(1).argmin() for t in np.radians([q + a for q in (0, 90, 180, 270) for a in turns])]
    return np.unique(flat + ends + turn)


class Turn:
    """Goes over from one ring (n, 2) to another in `deep` metres (measured where you like: only the share counts)."""

    def __init__(self, a, b, deep):
        self.a, self.b, self.deep = a, b, deep
        self.core = a
        self.nor = (b - a) / np.linalg.norm(b - a, axis=1)[:, None]

    def at(self, d, height=0.):
        return z(self.a + (self.b - self.a) * d / self.deep, height)
