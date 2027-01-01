"""The floor of the court, painted flat from above: 40 x 23 m, 100 points a metre, lines included.

`paint(surface, court, surround)` gives an sRGB picture (0 to 1). Try one alone: ./run.sh courts.py  ->  work/floor-*.png
"""
import numpy as np
from PIL import Image

PX = 100
W, H = 20.6, 11.8  # half sizes, metres
NX, NY = int(2 * W * PX), int(2 * H * PX)
A, B = 11.885, 5.485  # half court


def hexa(h):
    return np.array([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)])


def cloud(rng, size, stretch=(1, 1)):
    """Soft noise around 0: `size` metres between two bumps, stretched along x or y."""
    n = (max(3, int(2 * H / size / stretch[1])), max(3, int(2 * W / size / stretch[0])))
    g = rng.normal(0, 1, n).astype("float32")
    return np.asarray(Image.fromarray(g).resize((NX, NY), Image.BICUBIC))


def look_up(rng, u, v):
    """Soft noise read at any coordinates (one bump per unit): for brush strokes that turn."""
    g = rng.normal(0, 1, (512, 512)).astype("float32")
    i, j = np.floor(u).astype(int), np.floor(v).astype(int)
    a, b = u - i, v - j
    a, b = a * a * (3 - 2 * a), b * b * (3 - 2 * b)
    at = lambda p, q: g[p % 512, q % 512]
    return (at(i, j) * (1 - a) + at(i + 1, j) * a) * (1 - b) + (at(i, j + 1) * (1 - a) + at(i + 1, j + 1) * a) * b


def blend(c, other, amount):
    return c + (other - c) * np.clip(amount, 0, 1)[..., None]


def strokes(rng, c, n, where, long, wide, turn, tint, force):
    """Little smears: marks of the ball, slides."""
    for _ in range(n):
        x, y = where(rng)
        l, w, t = rng.uniform(*long), rng.uniform(*wide), rng.normal(0, turn)
        r = int((l + .1) * PX)
        cx, cy = int((x + W) * PX), int((y + H) * PX)
        if not (r < cx < NX - r and r < cy < NY - r):
            continue
        yy, xx = np.mgrid[-r:r, -r:r] / PX
        u, v = xx * np.cos(t) + yy * np.sin(t), -xx * np.sin(t) + yy * np.cos(t)
        m = np.exp(-(u / l * 2) ** 4 - (v / w * 2) ** 2) * rng.uniform(.4, 1) * force
        s = np.s_[cy - r:cy + r, cx - r:cx + r]
        c[s] = blend(c[s], tint, m)


def lines(c, x, y, rng, wide=.09, dusty=.0):
    """All the lines, soft at the edge by one point."""
    def bar(x0, y0, x1, y1, w=wide):
        d = np.maximum(np.maximum(x0 - x, x - x1), np.maximum(y0 - y, y - y1)) - w / 2
        return np.clip(.5 - d * PX / 1.5, 0, 1)
    S = 4.115
    m = np.zeros_like(x)
    for s in (-1, 1):
        for b in (bar(s * A, -B, s * A, B, wide * 1.5), bar(-A, s * B, A, s * B), bar(-A, s * S, A, s * S), bar(s * 6.4, -S, s * 6.4, S),
                  bar(min(s * A, s * (A - .35)), 0, max(s * A, s * (A - .35)), 0)):
            m = np.maximum(m, b)
    m = np.maximum(m, bar(-6.4, 0, 6.4, 0))
    if dusty:
        m *= 1 - dusty * np.clip(.5 + cloud(rng, .35) * .6, 0, 1)
    return blend(c, np.array([.97, .965, .94]), m)


def paint(surface, court, surround, small=False):
    rng = np.random.default_rng(3)
    y, x = np.mgrid[0:NY, 0:NX].astype("float32") / PX
    x, y = x - W + .005, y - H + .005
    court, surround = hexa(court), hexa(surround)
    grain = cloud(rng, .045) * .5 + cloud(rng, .11) * .6
    base = np.exp(-((np.abs(x) - A - .3) / 1.1) ** 2) * np.exp(-(np.abs(y) / 3.6) ** 4)  # where they stand to play
    if surface == "hard":
        inside = (np.abs(x) < A) & (np.abs(y) < B)
        c = np.where(inside[..., None], court, surround).astype("float32")
        tone = grain * .050 + cloud(rng, .4) * .020 + cloud(rng, 1.1) * .018 + cloud(rng, 3.2, (2, 1)) * .022
        c = c * (1 + tone)[..., None]
        c = blend(c, np.array([.80, .88, .93]), base * .16 * np.clip(.8 + cloud(rng, .5) * .5, 0, 2))
        strokes(rng, c, 90, lambda r: (r.choice([-1, 1]) * r.normal(8.5, 2.6), r.normal(0, 2.7)), (.12, .26), (.07, .13), .25, np.array([.86, .93, .80]), .16)
        strokes(rng, c, 90, lambda r: (r.choice([-1, 1]) * r.normal(12.3, .8), r.normal(0, 2.4)), (.25, .8), (.05, .09), 1.2, court * .35, .28)
        c = lines(c, x, y, rng, .20 if small else .09)
    elif surface == "clay":
        far = np.clip(np.maximum(np.abs(x) - A - 1, np.abs(y) - B - .5) / 4, 0, 1)
        c = blend(np.broadcast_to(court, x.shape + (3,)).astype("float32"), surround, far)
        # The net is dragged straight, along the length.
        y2 = y + cloud(rng, 7, (1.6, 1)) * .05  # by hand: never quite straight
        s = look_up(rng, y2 / .10, x / 9) * .5 + look_up(rng, y2 / .28 + 90, x / 14) * .6 + look_up(rng, y2 / .05 + 30, x / 5) * .3
        lane = np.tanh(np.sin(y2 / 1.9 * np.pi) * 2)
        c = c * (1 + s * .040 + lane * .018 + grain * .045 + cloud(rng, .6) * .015)[..., None]
        dust, damp = np.clip(cloud(rng, 2.6, (1.6, 1)) - .25, 0, 2), np.clip(cloud(rng, 3.4, (1.5, 1)) - .35, 0, 2)
        c = blend(c, np.array([.88, .56, .36]), dust * .08)
        c = blend(c, court * .60, damp * .10)
        c = blend(c, np.array([.90, .68, .52]), base * .50 * np.clip(.7 + cloud(rng, .45) * .7, 0, 2))
        strokes(rng, c, 120, lambda r: (r.choice([-1, 1]) * r.normal(12.2, .9), r.normal(0, 2.9)), (.4, 1.6), (.12, .26), .30, np.array([.91, .70, .54]), .32)
        strokes(rng, c, 120, lambda r: (r.choice([-1, 1]) * r.normal(12.0, 1.0), r.normal(0, 2.9)), (.3, 1.0), (.08, .16), .4, court * .55, .32)
        c = lines(c, x, y, rng, .20 if small else .125, .30)
    else:
        good = np.clip((17.4 - np.abs(x)) * 3, 0, 1) * np.clip((9.0 - np.abs(y)) * 3, 0, 1)
        c = blend(np.broadcast_to(surround, x.shape + (3,)).astype("float32"), court, good)
        band = np.tanh(np.sin((y + cloud(rng, 1.2, (4, 1)) * .03) / 1.3 * np.pi) * 5)
        blades = cloud(rng, .035, (3, 1)) * .55 + cloud(rng, .08, (2.6, 1)) * .55 + cloud(rng, .22, (1.5, 1)) * .35
        c = c * (1 + band * .135 + blades * .095 + cloud(rng, 1.6) * .03)[..., None]
        c = blend(c, np.array([.62, .68, .22]), np.clip(band, 0, 1) * .13)
        wear = base * 1.15 * np.clip(.62 + cloud(rng, .28) * .34 + cloud(rng, .9) * .32, 0, 1.4)
        c = blend(c, np.array([.68, .60, .36]) * (1 + grain * .08)[..., None], wear * .78)
        c = blend(c, np.array([.66, .62, .34]), np.exp(-(y / .5) ** 2) * np.clip(1 - np.abs(np.abs(x) - 7) / 5, 0, 1) * .12)
        c = lines(c, x, y, rng, .20 if small else .09, .18)
    return np.clip(c, 0, 1)


if __name__ == "__main__":
    for name, args in dict(hard=("hard", "#0072b8", "#04528c"), clay=("clay", "#bf4a22", "#a43c19"), grass=("grass", "#3b7a2b", "#2c6322")).items():
        im = Image.fromarray((paint(*args) * 255).astype("uint8"))
        im.save(f"work/floor-{name}.png")
    S = Image.new("RGB", (1500, 860 * 3))
    for i, n in enumerate(("hard", "clay", "grass")):
        im = Image.open(f"work/floor-{n}.png")
        S.paste(im.resize((1500, 859), Image.LANCZOS), (0, i * 860))
    S.save("work/floors.png")
