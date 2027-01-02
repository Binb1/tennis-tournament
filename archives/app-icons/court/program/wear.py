"The court alone, fine grain, with what a match leaves on it. wear: 0 none, 1 light, 2 medium, 3 a full match."
import json, os, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image
import mat
from mat import INSET, corner
from mat import T, P, D, G4, soft, hx, rgb, mask, grad, noise, grp, export, X, Y, CLOUD, SAND, SAND2, SPECK, PIT, blur, rnd, bend, passes, svg, lines
step = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))
unit = lambda a: a / (a.std() * 3)
FBM = unit(rnd(260, 260) + .6 * rnd(110, 110) + .4 * rnd(46, 46) + .28 * rnd(18, 18)); FBM2 = unit(rnd(180, 120) + .6 * rnd(70, 50) + .45 * rnd(24, 20) + .3 * rnd(9, 9))
CRUMB = unit(blur(rnd(3, 3), 1) + .8 * blur(rnd(7, 7), 1))  # what breaks a mark into crumbs
BASE = G4[3]
def stroke(f, x, y, ang, ln, w, curve, power):
    "one mark: a soft tapered curve, added to the field f. Sizes in icon pixels"
    n = int(ln / 1.5) + 2; t = np.linspace(0, 1, n); a = ang + curve * (t - .5); px = x + np.cumsum(np.cos(a)) * ln / n; py = y + np.cumsum(np.sin(a)) * ln / n
    ww = w * (.35 + .65 * np.sin(np.pi * np.clip(t * .9 + .06, 0, 1))); pp = power * np.sin(np.pi * np.clip(t * .8 + .12, 0, 1)) ** .8
    for cx, cy, s, v in zip(px * 2, py * 2, ww * 2, pp):
        r = int(s * 2.6) + 2; i0, i1, j0, j1 = max(int(cy) - r, 0), min(int(cy) + r, 2048), max(int(cx) - r, 0), min(int(cx) + r, 2048)
        if i0 >= i1 or j0 >= j1: continue
        yy, xx = np.mgrid[i0:i1, j0:j1]; g = v * np.exp(-((xx - cx) ** 2 + (yy - cy) ** 2) / (2 * (s * .55) ** 2)); f[i0:i1, j0:j1] = np.maximum(f[i0:i1, j0:j1], g)
def slides(seed, n, spread, w, ln, flat): # mostly sideways at the baseline, where players slide and push
    f = np.zeros((2048, 2048)); q = np.random.default_rng(seed)
    for _ in range(n):
        side = q.choice([-1, 1]); x = 512 + side * abs(q.normal(95, 85)); y = BASE - abs(q.normal(26, spread)); a = q.normal(0 if q.random() < flat else side * .9, .34)
        stroke(f, x, y, a, q.uniform(*ln), q.uniform(*w), q.normal(0, .5), q.uniform(.35, 1))
    return f
def balls(seed, n): # where the ball landed: a short oval, in the boxes and deep
    f = np.zeros((2048, 2048)); q = np.random.default_rng(seed)
    for _ in range(n):
        y = q.uniform(230, 500) if q.random() < .6 else q.uniform(620, BASE - 30); stroke(f, q.uniform(290, 734), y, q.normal(np.pi / 2, .35), q.uniform(9, 16), q.uniform(3.6, 5), 0, q.uniform(.5, 1))
    return f
SLIDE, SLIDE2, SCUFF, BALL = slides(4, 30, 64, (5, 11), (50, 150), .8), slides(11, 26, 90, (2, 4.5), (30, 100), .6), slides(29, 20, 66, (1.5, 3.), (34, 96), .7), balls(8, 13)
COMBED = unit(blur(bend(rnd(7, 620) + .6 * rnd(19, 900), 9, 130), 1.2))
NEAR = np.exp(-((X - 512) / 250) ** 2 - ((Y - BASE + 24) / 88) ** 2); FAR = np.exp(-((Y - BASE + 10) / 150) ** 2); TEE = np.exp(-((X - 512) / 120) ** 2 - ((Y - 545) / 60) ** 2)
CRUMBS = .45 + .55 * step(-.25, .3, CRUMB + .3 * FBM2)
TURF = blur(bend(rnd(2, 9), 4, 50) + .7 * bend(rnd(3, 15), 5, 70), .8); TURF /= TURF.std() * 3
mix = lambda im, c, a: im * (1 - np.clip(a, 0, 1)[..., None]) + hx(c) * np.clip(a, 0, 1)[..., None]
POWER = {0: 0, 1: .55, 2: 1, 3: 1.5}
def floor(c, wear, night):
    kind, w = c["kind"], POWER[wear]; im = grad(c["court"]); C = CLOUD[..., 0]
    if kind == "clay":
        im = im * (1 + .19 * SAND + .13 * SAND2 + .36 * SPECK - .24 * PIT + .12 * C)[..., None]
        im = mix(im, "#d2683d", w * .36 * step(.0, .9, FBM * .7 + .5 * FAR + .25 * COMBED - .14) * (.75 + .5 * SAND2))      # loose dust, more of it at the back
        im = im * (1 - w * .20 * step(.0, .55, FBM2 * .6 + .7 * NEAR - .35))[..., None]                            # damp, scraped ground
        im = im * (1 - w * .30 * np.roll(SLIDE, (5, 3), (0, 1)) * CRUMBS)[..., None]; im = mix(im, "#e88a60", w * .50 * SLIDE * CRUMBS); im = mix(im, "#ea9069", w * .42 * SLIDE2 * CRUMBS)
        im = im * (1 - w * .22 * np.roll(BALL, (3, 2), (0, 1)))[..., None]; im = mix(im, "#eb9a74", w * .42 * BALL * CRUMBS)
    elif kind == "grass":
        im = im * (1 + .135 * passes(7, 3.2) + .17 * TURF + .05 * SAND + .10 * C)[..., None]; im = mix(im, "#5aa02e", .16 * step(-.1, .6, FBM))  # some blades are more yellow
        LINE = np.exp(-((X - 512) / 300) ** 4 - ((Y - BASE + 8) / 62) ** 2); worn = step(.18, 1.05, LINE * .80 + .62 * FBM2 + .34 * TURF - .05) * step(.02, .3, LINE) + .5 * step(.4, 1., TEE * .7 + .5 * FBM2 + .2 * TURF)
        im = mix(im, "#8f8f45", w * .58 * worn); im = mix(im * (1 + .1 * w * worn * TURF)[..., None], "#8d6b3f", w * .50 * step(.55, 1.15, LINE * .85 + .6 * FBM2 + .34 * TURF - .02) * step(.1, .5, LINE))
        im = mix(im, "#9fb04e", w * .3 * SLIDE2 * CRUMBS)
    else:
        im = im * (1 + .145 * SAND + .06 * SAND2 + .24 * SPECK + .07 * C)[..., None]
        im = mix(im, c["pale"], w * .11 * step(.0, 1.2, NEAR * .9 + .4 * FBM + .2 * SAND2)); im = im * (1 + .018 * w * COMBED)[..., None]   # the paint is polished where they stand
        im = im * (1 - w * .40 * SCUFF * (.6 + .4 * CRUMBS))[..., None]; im = mix(im, c["pale"], w * .26 * SLIDE2 * CRUMBS); im = mix(im, c["pale"], w * .34 * BALL * CRUMBS)
    lamp = lambda a, b, s: (a + b * np.exp(-((X - 512) ** 2 + (Y - 440) ** 2) / 2 / s ** 2))[..., None]
    im = im * (lamp(.74, .94, 265) if night else lamp(1, .2, 280)); pts = soft(*G4, D["r"]); a = mask(pts); s1 = np.roll(mask(pts, 26), 22, 0); s2 = mask(pts, 60)
    return Image.fromarray(np.dstack([np.clip(im * (1 - .5 * (1 - s1) - .28 * (1 - s2)), 0, 255), a * 255]).astype("uint8"), "RGBA")
def dust(c, wear): # what lies on the white lines
    w = POWER[wear]; kind = c["kind"]; col = {"clay": "#c2572f", "grass": "#7d9a4a", "hard": "#3c4a66"}[kind]; k = {"clay": .34, "grass": .26, "hard": .22}[kind]
    f = {"clay": step(.1, .8, .5 * FAR + .6 * FBM2 + .3 * CRUMB - .12) + .9 * SLIDE * CRUMBS, "grass": step(.35, .8, NEAR + .45 * FBM2 + .2 * CRUMB - .15), "hard": .9 * SCUFF * CRUMBS + .4 * SLIDE2 * CRUMBS}[kind]
    a = np.clip(w * k * f, 0, .5) * mask(soft(G4[0] - 13, G4[1] - 13, G4[2] + 13, G4[3] + 13, corner(INSET - 13)))[..., 0]; return Image.fromarray(np.dstack([np.broadcast_to(hx(col), (2048, 2048, 3)), a * 255]).astype("uint8"), "RGBA")
GLASSES = {"solid": lambda put, c: mat.layers(put, c, "solid"), "frame": lambda put, c: mat.layers(put, c, "frame")}
GAP = 46 # how far the glass goes round the court, in icon pixels: under 40 it turns into a blurry line on a phone
def rim(put, c):
    x0, y0, x1, y1 = G4; g = GAP; put("lines", lines({**D, "lw": 26}, c["line"])); put("frame", f'<path fill-rule="evenodd" fill="#fff" d="{P(soft(x0 - g, y0 - g, x1 + g, y1 + g, corner(INSET - g)))}{P(soft(x0 - 12, y0 - 12, x1 + 12, y1 + 12, corner(INSET - 12)))}"/>')
    glass = grp("frame", 1, .42, .65); q = glass["layers"][0]; del q["opacity"]; q["opacity-specializations"] = [{"value": .36}, {"appearance": "dark", "value": .24}]; return [grp("lines", 1, .18, .3), glass]
GLASSES["rim"] = rim
NIGHT = {"usopen": ("#1d5a3c", "#0c2c1d")}
def build(p, k, wear, glass):
    c = T[k]; os.makedirs(p + "/Assets", exist_ok=True); put = lambda n, b: open(f"{p}/Assets/{n}.svg", "w").write(svg(b)); G = GLASSES[glass](put, c)
    pic = lambda n, names: {"name": n, "layers": [{"name": n, **names, "glass": False, "position": {"scale": .5, "translation-in-points": [0, 0]}}], "shadow": {"kind": "none", "opacity": 0}, "specular": False, "translucency": {"enabled": False, "value": .5}}
    surf = lambda n: Image.open(f"{OUT}/surf/{k}-{wear}-{n}.png").save(f"{p}/Assets/{n}.png")
    surf("day"); surf("night"); G.append(pic("court", {"image-name-specializations": [{"value": "day.png"}, {"appearance": "dark", "value": "night.png"}]}))
    if wear: surf("dust"); G.insert(0, pic("dust", {"image-name": "dust.png"}))
    g = lambda q: {"linear-gradient": [rgb(q[0]), rgb(q[1])], "orientation": {"start": {"x": .5, "y": 0}, "stop": {"x": .5, "y": 1}}}
    json.dump({"fill-specializations": [{"value": g(c["ground"])}, {"appearance": "dark", "value": g(NIGHT.get(k, ("#23272f", "#0e1014")))}], "groups": G, "supported-platforms": {"squares": "shared"}}, open(p + "/icon.json", "w"), indent=2)
for k, v in (("ao", "#5f9be6"), ("usopen", "#7fa4ee"), ("indoor", "#9a7cec")): T[k]["pale"] = v
if __name__ == "__main__":
    OUT = sys.argv[1]; ts, ws, gs = sys.argv[2].split(","), [int(v) for v in sys.argv[3].split(",")], sys.argv[4].split(","); rs = sys.argv[5].split(",") if len(sys.argv) > 5 else ["Default"]; os.makedirs(OUT + "/surf", exist_ok=True)
    for k in ts:
        for w in ws:
            floor(T[k], w, 0).save(f"{OUT}/surf/{k}-{w}-day.png", compress_level=1); floor(T[k], w, 1).save(f"{OUT}/surf/{k}-{w}-night.png", compress_level=1); dust(T[k], w).save(f"{OUT}/surf/{k}-{w}-dust.png", compress_level=1)
    todo = [(k, w, g) for k in ts for w in ws for g in gs]; name = lambda q: f"{OUT}/{q[0]}-{q[1]}-{q[2]}"
    with ThreadPoolExecutor(6) as ex:
        list(ex.map(lambda q: build(name(q) + ".icon", *q), todo))
        list(ex.map(lambda q: export(name(q[0]) + ".icon", name(q[0]) + ("" if q[1] == "Default" else "-" + q[1]) + ".png", q[1]), [(q, r) for q in todo for r in rs]))
