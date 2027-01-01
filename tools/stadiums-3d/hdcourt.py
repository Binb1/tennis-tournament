"""The floor of the court in high quality: same place, size, colours and lines as courts.py, far more in it when seen close.
paint(c, ...) works on the numbers of the local courts.py (module `c`). All sizes in metres of a real court."""
import numpy as np
from PIL import Image

SUN = np.array([-.62, -.78])  # the light that shows the relief comes from the near left


def grain(c, rng, size, stretch=(1, 1), sharp=Image.BICUBIC):
    """Noise of mean 0 and spread 1, `size` between two bumps."""
    n = (max(3, int(2 * c.H / size / stretch[1])), max(3, int(2 * c.W / size / stretch[0])))
    g = np.asarray(Image.fromarray(rng.normal(0, 1, n).astype("float32")).resize((c.NX, c.NY), sharp))
    return g / g.std()


def relief(c, h, force):
    """Light and shade of a height map."""
    gy, gx = np.gradient(h)
    s = -(gx * SUN[0] + gy * SUN[1])
    return 1 + force * np.clip(s / (s.std() + 1e-9), -3, 3)


def edge(c, x, y, wide, rough=None):
    """How much white there is: the lines, sharp to half a centimetre."""
    def bar(x0, y0, x1, y1, w=wide):
        d = np.maximum(np.maximum(x0 - x, x - x1), np.maximum(y0 - y, y - y1)) - w / 2
        if rough is not None:
            d = d + rough
        return np.clip(.5 - d * c.PX / 1.2, 0, 1)
    A, B, S, m = c.A, c.B, 4.115, np.zeros_like(x)
    for s in (-1, 1):
        for b in (bar(s * A, -B, s * A, B, wide * 1.5), bar(-A, s * B, A, s * B), bar(-A, s * S, A, s * S), bar(s * 6.4, -S, s * 6.4, S),
                  bar(min(s * A, s * (A - .35)), 0, max(s * A, s * (A - .35)), 0)):
            m = np.maximum(m, b)
    return np.maximum(m, bar(-6.4, 0, 6.4, 0))


def arcs(c, rng, out, n, where, long, wide, turn, bend=.0):
    """Slides and scuffs, drawn into `out` (the strongest stays): each fades in and ends sharp, like a foot that stops."""
    for _ in range(n):
        px, py = where(rng)
        l, w, t, k = rng.uniform(*long), rng.uniform(*wide), rng.normal(0, turn) + np.pi * rng.integers(0, 2), rng.normal(0, bend)
        r = int((l * .6 + .1) * c.PX)
        cx, cy = int((px + c.W) * c.PX), int((py + c.H) * c.PX)
        if not (r < cx < c.NX - r and r < cy < c.NY - r):
            continue
        yy, xx = np.mgrid[-r:r, -r:r] / c.PX
        u, v = xx * np.cos(t) + yy * np.sin(t), -xx * np.sin(t) + yy * np.cos(t)
        v = v - k * u * u
        f = np.clip(u / l + .5, 0, 1)
        m = f ** .8 * np.clip((.5 - u / l) * l * 12, 0, 1) * np.exp(-(v / w * 2) ** 4) * rng.uniform(.35, 1)
        s = np.s_[cy - r:cy + r, cx - r:cx + r]
        out[s] = np.maximum(out[s], m)
    return out


def paint(c, surface, court, surround, small=False):
    rng = np.random.default_rng(3)
    y, x = np.mgrid[0:c.NY, 0:c.NX].astype("float32") / c.PX
    x, y = x - c.W + .005, y - c.H + .005
    court, surround = c.hexa(court), c.hexa(surround)
    A, B = c.A, c.B
    G = lambda size, stretch=(1, 1): grain(c, rng, size, stretch)
    base = np.exp(-((np.abs(x) - A - .35) / 1.0) ** 2) * np.exp(-(np.abs(y) / 3.7) ** 4)  # where they stand to play
    zero = lambda: np.zeros_like(x)
    back = lambda s, w: (lambda r: (r.choice([-1, 1]) * r.normal(A + s, w), r.normal(0, 2.5)))
    wide = .20 if small else .09

    if surface == "hard":
        inside = (np.abs(x) < A) & (np.abs(y) < B)
        p = np.where(inside[..., None], court, surround).astype("float32")
        sand, fine = G(.05), G(.028)
        tone = .030 * sand + .024 * fine + .010 * G(.35) + .014 * G(1.3) + .020 * G(3.4, (2, 1))
        tone = tone + .010 * np.clip(G(.55, (40, 1)), -2, 2)  # the squeegee that spread the paint, along the court
        p = p * (1 + tone)[..., None] * relief(c, sand * .6 + fine * .4, .016)[..., None]
        spark = np.clip(G(.045) - 2.0, 0, 1)  # the grains of sand that shine
        p = c.blend(p, np.array([.85, .93, 1.0]), spark * .22)
        # Where they play the paint is polished and pale, with rubber on it.
        worn = base * np.clip(.62 + .30 * G(.5) + .22 * G(.16), 0, 1.6)
        p = c.blend(p, np.array([.72, .85, .95]), worn * .17)
        mid = np.exp(-((np.abs(x) - 7.6) / 2.6) ** 2) * np.exp(-(y / 3.4) ** 4)
        p = c.blend(p, np.array([.72, .85, .95]), mid * np.clip(.5 + .4 * G(.7), 0, 1.5) * .05)
        rubber = arcs(c, rng, zero(), 210, back(.5, .75), (.25, 1.0), (.035, .07), .9, .25)
        rubber = np.maximum(rubber, .6 * arcs(c, rng, zero(), 90, lambda r: (r.choice([-1, 1]) * r.normal(7.5, 2.8), r.normal(0, 2.6)), (.15, .6), (.03, .06), 1.2, .3))
        p = c.blend(p, p * .48, rubber * np.clip(.75 + .25 * G(.05), 0, 1) * .52)
        balls = zero()
        arcs(c, rng, balls, 260, lambda r: (r.choice([-1, 1]) * r.normal(8.3, 2.7), r.normal(0, 2.6)), (.12, .24), (.06, .10), .35)
        p = c.blend(p, np.array([.80, .90, .84]), balls * .17)
        m = edge(c, x, y, wide)
        m = m * (1 - .16 * np.clip(base * (1 + .6 * G(.12)), 0, 1)) * (1 - .25 * rubber)
        p = c.blend(p, np.array([.965, .97, .97]) * (1 + .012 * sand)[..., None], m)

    elif surface == "clay":
        far = np.clip(np.maximum(np.abs(x) - A - 1, np.abs(y) - B - .5) / 4, 0, 1)
        p = c.blend(np.broadcast_to(court, x.shape + (3,)).astype("float32"), surround, far)
        # The drag net: long strokes along the court, never quite straight, one lane beside the other.
        y2 = y + .05 * G(7, (1.6, 1)) * .6
        lane = np.sin(y2 / 1.55 * np.pi)
        s = c.look_up(rng, y2 / .085, x / 7) * .55 + c.look_up(rng, y2 / .26 + 90, x / 12) * .55 + c.look_up(rng, y2 / .045 + 30, x / 3.5) * .45
        s = s * np.clip(.75 + .35 * G(2.2, (2, 1)), .2, 1.5)
        powder, dustg = G(.045), G(.10)
        p = p * (1 + .046 * s + .016 * np.tanh(lane * 2) + .030 * powder + .022 * dustg + .018 * G(.6))[..., None]
        p = p * relief(c, s * 1.6 + powder * .35 + dustg * .5, .034)[..., None]
        crumbs = np.clip(G(.05) - 1.9, 0, 1)
        p = c.blend(p, np.array([.95, .70, .50]), crumbs * .30)
        dust, damp = np.clip(G(2.6, (1.6, 1)) * .8 - .2, 0, 2), np.clip(G(3.4, (1.5, 1)) * .8 - .3, 0, 2)
        p = c.blend(p, np.array([.88, .56, .36]), dust * .09)
        p = c.blend(p, court * .60, damp * .11)
        # Behind the baselines: trodden, pale, then the slides over it, each with the powder it pushes.
        tread = base * np.clip(.62 + .34 * G(.42) + .26 * G(.13), 0, 1.7)
        p = c.blend(p, np.array([.91, .69, .53]), tread * .44)
        slide = arcs(c, rng, zero(), 190, back(.35, .95), (.5, 1.9), (.12, .26), .30, .08)
        slide = np.maximum(slide, .45 * arcs(c, rng, zero(), 70, lambda r: (r.choice([-1, 1]) * r.normal(8.5, 2.4), r.normal(0, 3.2)), (.4, 1.3), (.08, .15), .8, .2))
        p = c.blend(p, np.array([.93, .72, .56]), slide * np.clip(.7 + .3 * powder, 0, 1.2) * .34)
        deep = arcs(c, rng, zero(), 170, back(.25, .9), (.35, 1.3), (.06, .12), .38, .12)
        p = c.blend(p, court * .50, deep * np.clip(.8 + .25 * powder, 0, 1.2) * .40)
        p = p * relief(c, np.asarray(Image.fromarray(slide * 2 - deep * 3).resize((c.NX // 3, c.NY // 3), Image.BOX).resize((c.NX, c.NY), Image.BICUBIC)), .026)[..., None]
        steps = arcs(c, rng, zero(), 900, lambda r: (r.choice([-1, 1]) * r.normal(A - .2, 2.0), r.normal(0, 3.2)), (.16, .30), (.08, .11), .5)
        p = c.blend(p, court * .62, steps * .20)
        balls = arcs(c, rng, zero(), 150, lambda r: (r.choice([-1, 1]) * r.normal(8.6, 2.3), r.normal(0, 2.6)), (.10, .20), (.06, .09), .3)
        p = c.blend(p, np.array([.95, .76, .60]), balls * .42)
        m = edge(c, x, y, wide if small else .125, (G(.06) * .006).astype("float32"))
        cover = np.clip(.11 + .12 * G(.30) + .07 * G(.07) + .30 * tread + .5 * np.maximum(slide, deep) * np.clip(base * 2, 0, 1), 0, .72)
        p = c.blend(p, np.array([.975, .955, .925]), m * (1 - cover))

    else:
        good = np.clip((17.4 - np.abs(x)) * 3, 0, 1) * np.clip((9.0 - np.abs(y)) * 3, 0, 1)
        p = c.blend(np.broadcast_to(surround, x.shape + (3,)).astype("float32"), court, good)
        way = (y + .014 * G(1.1, (4, 1))) / 1.3 * np.pi
        band = np.tanh(np.sin(way) * 9)
        # The nap: the blades lie to one side in a band and to the other in the next one. They catch the light or they do not.
        lean = [c.look_up(rng, (y + k * .55 * x) / .034, (x - k * .55 * y) / .105) for k in (-1, 1)]
        tuft = [c.look_up(rng, (y + k * .40 * x) / .085 + 77, (x - k * .40 * y) / .26) for k in (-1, 1)]
        f = np.clip(band * .5 + .5, 0, 1)
        blades = (lean[0] * (1 - f) + lean[1] * f) * .95 + (tuft[0] * (1 - f) + tuft[1] * f) * .75
        roll = np.cos(way * 16) * .5  # the knives and the roller, eight centimetres apart
        seam = np.exp(-(np.sin(way) / .09) ** 2)  # a darker thread between two bands
        cross = np.tanh(np.sin((x + .02 * G(1.3)) / 1.9 * np.pi) * 6)  # yesterday's mowing, the other way: just a hint
        p = p * (1 + band * .168 + cross * .020 + blades * .078 + roll * .018 - seam * .055 + .020 * G(.5) + .026 * G(1.9))[..., None]
        p = p * relief(c, blades, .050)[..., None]
        p = c.blend(p, np.array([.66, .74, .24]), np.clip(band, 0, 1) * (.105 + .03 * np.clip(blades, 0, 2)))
        p = c.blend(p, court * .42, np.clip(-blades - .9, 0, 1) * .34)  # the dark between the tufts
        p = c.blend(p, np.array([.60, .86, .32]), np.clip(blades - 1.05, 0, 1) * .28)  # tips in the light
        # Worn: the grass thins out tuft by tuft, straw first, then earth.
        need = .34 * G(.20) + .26 * G(.07) + .26 * G(.8) + .10 * blades
        wear = np.clip((base * 1.15 - .16 + .85 * need * np.clip(base * 2.4, 0, 1)) / 1.35, 0, 1)
        bare = np.clip((base * 1.10 - .70 + need) / 1.0, 0, 1) * np.clip(base * 1.6, 0, 1)
        straw = np.array([.74, .68, .36]) * (1 + .07 * blades + .05 * G(.05))[..., None]
        earth = np.array([.70, .58, .38]) * (1 + .06 * G(.05) + .05 * G(.3))[..., None]
        p = c.blend(p, straw, wear * .64)
        p = c.blend(p, earth, bare * .40)
        p = c.blend(p, court * 1.05, np.clip(G(.055) - .75, 0, 1) * wear * .45)  # green tufts that stay
        net = np.exp(-(np.abs(y) / 3.4) ** 4) * np.exp(-((np.abs(x) - 5.9) / 1.3) ** 2)
        p = c.blend(p, straw, np.clip(net * .9 - .45 + need * .6, 0, 1) * .22)
        m = edge(c, x, y, wide * 1.05, (G(.05) * .008).astype("float32"))
        m = m * np.clip(1 - .10 * np.clip(-blades, 0, 2) - .22 * np.clip(base * 1.3 + .3 * G(.2), 0, 1), .5, 1)
        p = c.blend(p, np.array([.965, .97, .94]), m)
    return np.clip(p, 0, 1)
