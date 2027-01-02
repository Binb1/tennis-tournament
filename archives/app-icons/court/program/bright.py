"Glass edge, strong marks, a deep court. The look of the app is a: python bright.py <folder> clay,ao,usopen,grass a Default,Dark,TintedDark"
import json, os, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image
import wear as W
from wear import T, D, G4, X, Y, BASE, FAR, NEAR, TEE, FBM, FBM2, CRUMB, TURF, SAND, SAND2, SPECK, PIT, CLOUD, soft, hx, rgb, mask, grad, passes, step, mix, slides, balls, export, svg
# by day: ground and court of each terrain
DAY = {
  "a": {"clay": (("#f6845a", "#e25a2c"), ("#c03f16", "#9c2f0c")), "grass": (("#48bb5b", "#259f40"), ("#1d8a35", "#0f6b24")), "ao": (("#4dbcff", "#2197f7"), ("#1464cd", "#094cab")), "usopen": (("#4bc083", "#27a563"), ("#2560d6", "#1848b2")), "indoor": (("#9574fa", "#7450ec"), ("#4f2ac2", "#3b1c9e"))},
  "b": {"clay": (("#f6845a", "#e25a2c"), ("#cb4519", "#a9350f")), "grass": (("#48bb5b", "#259f40"), ("#21923a", "#127328")), "ao": (("#4dbcff", "#2197f7"), ("#176bd5", "#0b52b4")), "usopen": (("#4bc083", "#27a563"), ("#2967db", "#1b4eb9")), "indoor": (("#9574fa", "#7450ec"), ("#552fc9", "#401fa6"))},
  "bright": {"clay": (("#f0764a", "#d94f22"), ("#d24a1c", "#b23a12")), "grass": (("#3bb04f", "#1c9138"), ("#26993f", "#15792c")), "ao": (("#3ab2fb", "#178df0"), ("#1a72dc", "#0e59bd")), "usopen": (("#3fb878", "#1f9c5a"), ("#2f6fe2", "#1f56c2")), "indoor": (("#8b69f6", "#6a44e4"), ("#5c34d0", "#4623b0"))},
  "vivid":  {"clay": (("#f98a5c", "#ea5f2e"), ("#e65a26", "#c94616")), "grass": (("#4cc25c", "#27a444"), ("#35b04c", "#1d8f37")), "ao": (("#57c2ff", "#2b9ffa"), ("#2a88f0", "#1569d6")), "usopen": (("#52c98a", "#2aae69"), ("#4585f5", "#2c69dc")), "indoor": (("#9d80fb", "#7a57f0"), ("#7148e6", "#5630ca"))},
}
def place(marks): # x, y (middle of the mark), angle, length, width, curve, power: each one put by hand
    f = np.zeros((2048, 2048))
    for x, y, a, ln, w, cv, pw in marks: W.stroke(f, x - np.cos(a) * ln / 2, y - np.sin(a) * ln / 2, a, ln, w, cv, pw)
    return f
SL, SL2, SC, BA = W.SLIDE, W.SLIDE2, W.SCUFF, W.BALL  # the chosen marks
SMOOTH = .74 + .26 * step(-.3, .3, CRUMB + .3 * FBM2)
BROKEN = W.CRUMBS
LINE = np.exp(-((X - 512) / 290) ** 4 - ((Y - BASE + 6) / 58) ** 2)
def floor(k, look, night):
    c = T[k]; kind = c["kind"]; court = c["court"] if night else DAY[look][k][1]; im = grad(court); C = CLOUD[..., 0]; w = 1.25
    pale = {"clay": "#f5a27c" if not night else "#ee9870", "hard": c.get("pale")}.get(kind)
    if kind == "clay":
        im = im * (1 + .115 * SAND + .05 * SAND2 + .24 * SPECK - .12 * PIT + .05 * C)[..., None]
        im = mix(im, "#e27a4c", w * .17 * step(.1, 1.1, FAR * .8 + .5 * FBM)); im = im * (1 - w * .16 * np.roll(SL, (5, 3), (0, 1)) * BROKEN)[..., None]
        im = mix(im, pale, w * .50 * SL * BROKEN); im = mix(im, pale, w * .46 * SL2 * BROKEN); im = im * (1 - w * .16 * np.roll(BA, (3, 2), (0, 1)))[..., None]; im = mix(im, pale, w * .5 * BA)
    elif kind == "grass":
        im = im * (1 + .125 * passes(7, 4) + .115 * TURF + .05 * C)[..., None]; im = mix(im, "#7cc043", .10 * step(-.1, .6, FBM))
        worn = step(.2, .95, LINE * .86 + .5 * FBM2 + .3 * TURF - .05) * step(.03, .3, LINE); im = mix(im, "#b3a552", w * .52 * worn); im = mix(im, "#a98250", w * .36 * step(.6, 1.15, LINE * .9 + .5 * FBM2 + .3 * TURF - .02) * step(.1, .5, LINE)); im = mix(im, "#c0cf68", w * .26 * SL2 * BROKEN)
    else:
        im = im * (1 + .085 * SAND + .03 * SAND2 + .18 * SPECK + .03 * C)[..., None]; im = mix(im, pale, w * .10 * step(.0, 1.2, NEAR * .95 + .3 * FBM))
        im = im * (1 - w * .44 * SC * BROKEN)[..., None]; im = mix(im, pale, w * .30 * SL2 * BROKEN); im = mix(im, pale, w * .20 * SL * BROKEN); im = mix(im, pale, w * .4 * BA)
    lamp = lambda a, b, s: (a + b * np.exp(-((X - 512) ** 2 + (Y - 440) ** 2) / 2 / s ** 2))[..., None]
    im = im * (lamp(.74, .94, 265) if night else lamp(1, .13, 300)); pts = soft(*G4, D["r"]); a = mask(pts); s1 = np.roll(mask(pts, 26), 22, 0); s2 = mask(pts, 60); p, q = (.5, .28) if night else (.42, .16)
    return Image.fromarray(np.dstack([np.clip(im * (1 - p * (1 - s1) - q * (1 - s2)), 0, 255), a * 255]).astype("uint8"), "RGBA")
def dust(k): # a little of the terrain on the baseline only
    kind = T[k]["kind"]; col = {"clay": "#d0683c", "grass": "#93a655", "hard": "#4a5a7c"}[kind]
    f = {"clay": .40 * step(.3, .95, NEAR * .7 + .5 * FBM2 + .2 * CRUMB - .05) + .42 * SL * BROKEN, "grass": .36 * step(.35, .9, LINE + .4 * FBM2 + .2 * CRUMB - .15), "hard": .24 * SC * SMOOTH}[kind]
    a = np.clip(f, 0, .45) * mask(soft(G4[0] - 13, G4[1] - 13, G4[2] + 13, G4[3] + 13, W.corner(W.INSET - 13)))[..., 0]; return Image.fromarray(np.dstack([np.broadcast_to(hx(col), (2048, 2048, 3)), a * 255]).astype("uint8"), "RGBA")
def build(p, k, look):
    c = T[k]; os.makedirs(p + "/Assets", exist_ok=True); put = lambda n, b: open(f"{p}/Assets/{n}.svg", "w").write(svg(b)); G = W.rim(put, c)
    pic = lambda n, names: {"name": n, "layers": [{"name": n, **names, "glass": False, "position": {"scale": .5, "translation-in-points": [0, 0]}}], "shadow": {"kind": "none", "opacity": 0}, "specular": False, "translucency": {"enabled": False, "value": .5}}
    floor(k, look, 0).save(p + "/Assets/day.png"); floor(k, look, 1).save(p + "/Assets/night.png"); dust(k).save(p + "/Assets/dust.png")
    G = [pic("dust", {"image-name": "dust.png"}), *G, pic("court", {"image-name-specializations": [{"value": "day.png"}, {"appearance": "dark", "value": "night.png"}]})]
    g = lambda q: {"linear-gradient": [rgb(q[0]), rgb(q[1])], "orientation": {"start": {"x": .5, "y": 0}, "stop": {"x": .5, "y": 1}}}
    json.dump({"fill-specializations": [{"value": g(DAY[look][k][0])}, {"appearance": "dark", "value": g(W.NIGHT.get(k, ("#23272f", "#0e1014")))}], "groups": G, "supported-platforms": {"squares": "shared"}}, open(p + "/icon.json", "w"), indent=2)
if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True); ks = sys.argv[2].split(","); ls = sys.argv[3].split(","); rs = sys.argv[4].split(","); todo = [(k, l) for k in ks for l in ls]
    for k, l in todo: build(f"{out}/{k}-{l}.icon", k, l)
    with ThreadPoolExecutor(6) as ex: list(ex.map(lambda q: export(f"{out}/{q[0]}-{q[1]}.icon", f"{out}/{q[0]}-{q[1]}{'' if q[2] == 'Default' else '-' + q[2]}.png", q[2]), [(*t, r) for t in todo for r in rs]))
