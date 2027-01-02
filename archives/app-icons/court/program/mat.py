"One shape (the court alone). tex: the surface. glass: the lines and what lies on the court."
import json, os, shutil, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from base import T, P, soft, svg, hx, rgb, mask, grad, noise, fog, grp, lines, marks, geo, export, X, Y, N2, CLOUD
INSET = 152 # from the edge of the icon to the middle of the outer line
corner = lambda inset: 256 * (1 - inset / 512) # Apple's own corner (320 px once softened), made smaller with the shape: glass and court have the icon's shape
D = dict(half=1, tick=54, lane=.143, n=7, w=1024 - 2 * INSET, h=1024 - 2 * INSET, r=corner(INSET), lw=26)
R = np.random.default_rng(9); G4 = geo(D)
FX, FY = np.meshgrid(np.fft.rfftfreq(2048), np.fft.fftfreq(2048))
blur = lambda a, s: np.fft.irfft2(np.fft.rfft2(a) * np.exp(-2 * (np.pi * s) ** 2 * (FX ** 2 + FY ** 2)), (2048, 2048))
def lit(h, k=1.): "a height map seen in light from the top left"; g = (h - np.roll(np.roll(h, -2, 0), -1, 1)); return np.clip(g / (g.std() * 3 + 1e-9), -1, 1) * k
def rnd(sx, sy): return np.asarray(Image.fromarray((R.random((2048 // sy + 2, 2048 // sx + 2)) * 255).astype("uint8")).resize((2048, 2048), 3), float) / 255 - .5
F1, F2, F3 = rnd(1, 1), rnd(3, 3), rnd(8, 8)
GRIT = lit(blur(F1, 1.3) * 3 + blur(F2, 1.5)); DUST = lit(blur(F1, 2.2) * 5 + F2 * .9 + F3 * .8)
bend = lambda a, amp, per: np.take_along_axis(a, np.clip((X * 2 + amp * np.sin(Y / per)).astype(int), 0, 2047), 1)
COMB = lit(bend(rnd(5, 900) + .7 * rnd(13, 1200) + .15 * F1, 7, 150)); ROLL = lit(rnd(1, 90) + .5 * rnd(4, 160)); BLADES = lit(bend(rnd(2, 14) + .6 * rnd(4, 26), 5, 60))
def passes(n, soften=5, both=False):
    s = D["w"] / n; b = np.tanh(soften * np.cos(np.pi * (X - 512) / s)); return b * np.tanh(soften * np.sin(np.pi * (Y - G4[1]) / s)) if both else b
def marks_map(kind): # what a match leaves: slides at the baseline, ball marks, worn grass
    im = Image.new("F", (2048, 2048)); d = ImageDraw.Draw(im); q = np.random.default_rng(3)
    for _ in range(34):
        x, y = 512 + q.normal(0, 120), G4[3] - abs(q.normal(40, 46)); l, a = q.uniform(26, 90), q.normal(1.45, .28); dx, dy = np.cos(a) * l, np.sin(a) * l
        d.line([(x * 2, y * 2), ((x + dx) * 2, (y - dy) * 2)], fill=float(q.uniform(.4, 1)), width=int(q.uniform(5, 15)))
    for _ in range(16):
        x, y = q.uniform(260, 764), q.uniform(200, 800); im2 = q.uniform(7, 10); d.ellipse([(x - im2 * .7) * 2, (y - im2) * 2, (x + im2 * .7) * 2, (y + im2) * 2], fill=-1.)
    return blur(np.asarray(im), 3.5)
MARKS = marks_map(0); WORN = np.exp(-((X - 512) / 170) ** 2 - ((Y - G4[3] + 20) / 74) ** 2) * (1 + 2.2 * CLOUD[..., 0])
def real(k): # the site's own surface, only its detail
    a = np.asarray(Image.open(f"../one/f/surf/object-{k}.png").convert("RGB").resize((2048, 2048)), float).mean(2); return np.clip(a / (blur(a, 60) + 1) - 1, -.5, .5)
q = np.random.default_rng(21); SPK = q.random((2048, 2048)); SPECK = blur((SPK > .9965) * 1., 1.1); PIT = blur((SPK < .0045) * 1., 1.3); SPECK, PIT = SPECK / SPECK.max(), PIT / PIT.max()
SAND = blur(q.normal(0, 1, (2048, 2048)), 1.0); SAND /= SAND.std() * 3; SAND2 = blur(q.normal(0, 1, (2048, 2048)), 2.6); SAND2 /= SAND2.std() * 3
TURF = blur(bend(rnd(3, 12), 4, 50) + bend(rnd(5, 20), 5, 70) * .8, .9); TURF /= TURF.std() * 3
def arcs(cx, cy, s, fine): # a wide brush pulled in half circles
    r = np.hypot(X - cx, (Y - cy) * .92); w = np.tanh(2.2 * np.sin(np.pi * r / s)); ring = np.interp(r.ravel(), np.arange(0, 1600, 2.2), np.random.default_rng(5).normal(0, 1, len(np.arange(0, 1600, 2.2)))).reshape(r.shape); return .7 * w + fine * ring
SWEEP = arcs(512, G4[3] + 240, 62, .28)
def shadow(soften): # the roof of the stand on the court: lit below, shade above, with a curved edge
    e = 372 + ((X - 300) / 1024) ** 2 * 240 + (X - 512) * .10; return 1 / (1 + np.exp(-(Y - e) / soften))
def surface(c, k, tex, night):
    kind = c["kind"]; im = grad(c["court"]); d = 0 * X; C = CLOUD[..., 0]
    if kind == "grass" and tex != "swept": d += .15 * passes(7)
    sand = {"clay": .17 * SAND + .12 * SAND2 + .34 * SPECK - .22 * PIT, "grass": .26 * TURF + .05 * SAND, "hard": .13 * SAND + .05 * SAND2 + .22 * SPECK}[kind]
    if tex == "clean": d += .05 * N2[..., 0]
    if tex == "sand": d += sand * 1.15 + .12 * C
    if tex == "real": d += 1.2 * real(k) * (1.3 if kind == "hard" else 1) + .25 * sand + .08 * C
    if tex == "swept": d += .45 * sand + {"clay": .075 * SWEEP, "grass": .085 * passes(7, 5) + .085 * np.tanh(5 * np.sin(np.pi * (Y - G4[1]) / (D["w"] / 7))), "hard": .055 * SWEEP}[kind] + .05 * C
    if tex == "sun": d += .8 * sand + .06 * C
    im = im * (1 + d[..., None])
    lamp = lambda a, b, s: (a + b * np.exp(-((X - 512) ** 2 + (Y - 440) ** 2) / 2 / s ** 2))[..., None]
    if tex == "sun" and not night: im = im * (.76 + .64 * shadow(5))[..., None] * np.array([1.04, 1.0, .93]) ** shadow(5)[..., None]
    else: im = im * (lamp(.72, .98, 250) if night else lamp(1, .2, 260))
    pts = soft(*G4, D["r"]); a = mask(pts)
    if not RAISED: s1 = np.roll(mask(pts, 26), 22, 0); s2 = mask(pts, 60); im = im * (1 - .5 * (1 - s1) - .28 * (1 - s2))
    return Image.fromarray(np.dstack([np.clip(im, 0, 255), a * 255]).astype("uint8"), "RGBA")
RAISED = False
ref = lambda a, b: {"refractivity": {"enabled": True, "depth": a, "strength": b}}
def layers(put, c, glass):
    x0, y0, x1, y1 = G4; plate = lambda g, r: f'<path fill="#fff" d="{P(soft(x0 - g, y0 - g, x1 + g, y1 + g, r))}"/>'; L = lambda lw, col=None: lines({**D, "lw": lw}, col or c["line"])
    if glass == "solid": put("lines", L(26)); return [grp("lines", 1, .18, .55)]
    if glass == "clear": put("lines", L(32, "#ffffff")); return [grp("lines", .97, .5, .8)]
    if glass == "liquid": put("lines", L(42, "#ffffff")); return [{**grp("lines", .46, .35, .95, **ref(1, 1)), "lighting": "individual"}]
    if glass == "frost": put("lines", L(34, "#ffffff")); return [{**grp("lines", .84, .22, .8), "blur-material": .9}]
    if glass == "halo": put("core", L(16, "#ffffff")); put("halo", L(44, "#ffffff")); return [grp("core", 1, 0, .25), {**grp("halo", .34, .4, .7, **ref(.6, .6)), "lighting": "individual"}]
    if glass == "frame": put("lines", L(24)); put("frame", f'<path fill-rule="evenodd" fill="#fff" d="{P(soft(x0 - 52, y0 - 52, x1 + 52, y1 + 52, 124))}{P(soft(x0 - 12, y0 - 12, x1 + 12, y1 + 12, 84))}"/>'); return [grp("lines", 1, .2, .6), grp("frame", .3, .45, .8)]
    if glass == "glow": put("lines", L(26, "#ffffff")); return [{**grp("lines", 1, .25, 1), "shadow": {"kind": "layer-color", "opacity": .8}}]
    if glass == "block": put("lines", L(26)); return [grp("lines", 1, .25, .6)]
def build(p, k, tex, glass):
    c = T[k]; shutil.rmtree(p, ignore_errors=True); os.makedirs(p + "/Assets"); put = lambda n, b: open(f"{p}/Assets/{n}.svg", "w").write(svg(b)); G = layers(put, c, glass)
    for n, q in (("day", 0), ("night", 1)): shutil.copy(f"{OUT}/surf/{k}-{tex}-{n}.png", f"{p}/Assets/{n}.png")
    block = glass == "block"
    G.append({"name": "court", "layers": [{"name": "court", "image-name-specializations": [{"value": "day.png"}, {"appearance": "dark", "value": "night.png"}], "glass": block, "position": {"scale": .5, "translation-in-points": [0, 0]}}], "shadow": {"kind": "neutral", "opacity": .9} if block else {"kind": "none", "opacity": 0}, "specular": block, "translucency": {"enabled": False, "value": .5}})
    g = lambda q: {"linear-gradient": [rgb(q[0]), rgb(q[1])], "orientation": {"start": {"x": .5, "y": 0}, "stop": {"x": .5, "y": 1}}}
    json.dump({"fill-specializations": [{"value": g(c["ground"])}, {"appearance": "dark", "value": g(("#23272f", "#0e1014"))}], "groups": G, "supported-platforms": {"squares": "shared"}}, open(p + "/icon.json", "w"), indent=2)
if __name__ == "__main__":
    OUT = sys.argv[1]; ts, xs, gs = (a.split(",") for a in sys.argv[2:5]); rs = sys.argv[5].split(",") if len(sys.argv) > 5 else ["Default"]; os.makedirs(OUT + "/surf", exist_ok=True)
    for k in ts:
        for x in xs:
            for n, q in (("day", 0), ("night", 1)): surface(T[k], k, x, q).save(f"{OUT}/surf/{k}-{x}-{n}.png", compress_level=1)
    todo = [(k, x, g) for k in ts for x in xs for g in gs]
    with ThreadPoolExecutor(6) as ex:
        list(ex.map(lambda q: build(f"{OUT}/{'-'.join(q)}.icon", *q), todo))
        list(ex.map(lambda q: export(f"{OUT}/{'-'.join(q[0])}.icon", f"{OUT}/{'-'.join(q[0])}{'' if q[1] == 'Default' else '-' + q[1]}.png", q[1]), [(q, r) for q in todo for r in rs]))
