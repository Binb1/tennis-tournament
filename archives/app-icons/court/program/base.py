import io, json, os, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image, ImageCms, ImageDraw, ImageFilter
TOOL = "/Applications/Xcode.app/Contents/Applications/Icon Composer.app/Contents/Executables/ictool"
# ground: the icon round the court. run: the floor outside the lines. court: inside them. line: a white with a little of the court in it
T = {
  "clay":   dict(ground=("#e8623a", "#c8421c"), run=("#bd4522", "#9c3214"), court=("#a93a19", "#85270c"), line="#fff1ea", bands=.025, kind="clay"),
  "grass":  dict(ground=("#2fa043", "#12802c"), run=("#1d7f31", "#0f6423"), court=("#187a2e", "#0a5a1d"), line="#effbea", bands=.15, kind="grass"),
  "ao":     dict(ground=("#22a5f7", "#0a7fe6"), run=("#0f74d4", "#0a5cb8"), court=("#0d57b8", "#07409a"), line="#edf6ff", bands=0, kind="hard"),
  "usopen": dict(ground=("#35a86a", "#178a4c"), run=("#1f7f49", "#14683a"), court=("#1f57c4", "#143f9f"), line="#eef4ff", bands=0, kind="hard"),
  "indoor": dict(ground=("#7a55f0", "#5a33d6"), run=("#5330c4", "#4323a8"), court=("#4220aa", "#31148c"), line="#f3eeff", bands=0, kind="hard"),
}
hx = lambda c: np.array([int(c[i:i + 2], 16) for i in (1, 3, 5)], float)
rgb = lambda c: "srgb:" + ",".join(f"{v / 255:.5f}" for v in hx(c)) + ",1.00000"
def soft(x0, y0, x1, y1, r, k=2.5):
    "a rectangle with Apple's soft corners, as points"
    r = min(r * 1.25, (x1 - x0) / 2, (y1 - y0) / 2); q = np.linspace(0, np.pi / 2, 26); c, s = np.cos(q) ** (2 / k), np.sin(q) ** (2 / k)
    return [(x1 - r + r * a, y1 - r + r * b) for a, b in zip(c, s)] + [(x0 + r - r * a, y1 - r + r * b) for a, b in zip(c[::-1], s[::-1])] + [(x0 + r - r * a, y0 + r - r * b) for a, b in zip(c, s)] + [(x1 - r + r * a, y0 + r - r * b) for a, b in zip(c[::-1], s[::-1])]
P = lambda pts, close=True: "M" + "L".join(f"{x:.1f} {y:.1f}" for x, y in pts) + ("Z" if close else "")
svg = lambda b: f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">{b}</svg>'
# The court. w, h: its size. up: standing. lane: the side lanes (real .125). serve: from the net to the service line (real .539 of a half)
def geo(d):
    w, h = d["w"], d["h"]; cx, cy = 512, d.get("cy", 512); return cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2
def marks(d):
    x0, y0, x1, y1 = geo(d); cx, cy = 512, (y0 + y1) / 2; up = d.get("up") or d.get("half"); L, W = (y1 - y0, x1 - x0) if up else (x1 - x0, y1 - y0)
    if d.get("half"): # net at the top, baseline at the bottom
        e = W / 2 - d.get("lane", 0) * W; s = y0 + d.get("serve", .539) * L; t = y0 - d.get("out", 0); k = d.get("tick", 0)
        c = d["r"] * 1.25; a = d.get("lane", 0) * W; b = c - c * (1 - max(1 - a / c, 0) ** 2.5) ** .4 # the side lines stop on the round corner
        o = [((cx - e, t + b), (cx - e, y1 - b)), ((cx + e, t + b), (cx + e, y1 - b))] if d.get("lane") else []
        o += [((cx - e, s), (cx + e, s)), ((cx, t), (cx, s))] + ([((cx, y1 - k), (cx, y1))] if k else []); return o, ((x0 - d.get("over", 0), y0), (x1 + d.get("over", 0), y0))
    s = d.get("serve", .539) * L / 2; a = d.get("lane", 0) * W; e = W / 2 - a; f = (lambda u, v: (cx + v, cy + u)) if up else (lambda u, v: (cx + u, cy + v)); o = []
    if a: o += [(f(-L / 2, -e), f(L / 2, -e)), (f(-L / 2, e), f(L / 2, e))]
    o += [(f(-s, -e), f(-s, e)), (f(s, -e), f(s, e)), (f(-s, 0), f(s, 0))]
    if d.get("mid"): o += [(f(-L / 2, 0), f(-L / 2 + 34, 0)), (f(L / 2 - 34, 0), f(L / 2, 0))]
    return o, (f(0, -W / 2 - d.get("over", 0)), f(0, W / 2 + d.get("over", 0)))
def lines(d, c):
    k = d["lw"]; m, net = marks(d); q = soft(*geo(d), d["r"])
    if d.get("out"): x0, y0, x1, y1 = geo(d); q = [(x1, y0 - d["out"])] + [v for v in q if v[1] > (y0 + y1) / 2] + [(x0, y0 - d["out"])]
    b = f'<g fill="none" stroke="{c}" stroke-width="{k}"><path d="{P(q, not d.get("out"))}"/>' + "".join(f'<path d="{P(q, False)}"/>' for q in m)
    if d.get("net") == "line": b += f'<path d="{P(net, False)}"/>'
    return b + "</g>"
def mask(pts, blur=0):
    im = Image.new("L", (2048, 2048)); ImageDraw.Draw(im).polygon([(x * 2, y * 2) for x, y in pts], fill=255)
    return np.asarray(im.filter(ImageFilter.GaussianBlur(blur)) if blur else im, float)[..., None] / 255
Y, X = np.mgrid[0:2048, 0:2048] / 2.; RND = np.random.default_rng(4)
def grad(c): t = np.clip((Y - 100) / 824, 0, 1)[..., None]; return hx(c[0]) * (1 - t) + hx(c[1]) * t
def noise(s, sx=1): a = Image.fromarray((RND.random((2048 // s + 1, 2048 // (s * sx) + 1)) * 255).astype("uint8")).resize((2048, 2048), 3); return np.asarray(a, float)[..., None] / 255 - .5
N1, N2 = noise(2), noise(420)
wide = lambda sx, sy: np.asarray(Image.fromarray((RND.random((2048 // sy + 1, 2048 // sx + 1)) * 255).astype("uint8")).resize((2048, 2048), 3), float)[..., None] / 255 - .5
def fog(*ss): return sum(noise(s) * s ** .5 for s in ss) / sum(s ** .5 for s in ss)
POWDER, CLOUD = fog(2, 4, 7), fog(60, 130, 260); DRAG, BLADE = .6 * wide(9, 700) + .8 * wide(34, 1024), wide(3, 9); SHEEN = np.clip(1 - np.abs((X + Y * .5 - 700) / 260), -1, 1)[..., None]
def sink(im, pts, depth): # the floor is lower than what is round it: the edge above throws a soft shadow on it
    a = mask(pts); sh = np.roll(mask(pts, 26), 22, 0); sh2 = mask(pts, 60); return im * (1 - depth * (1 - sh) - depth * .55 * (1 - sh2)), a
def floor(d, c, night):
    g = geo(d); base = d.get("floor") or g; fl = soft(*base, d.get("fr", d["r"])); im = grad(c["run"] if d.get("floor") else c["court"])
    if d.get("floor"): a = mask(soft(g[0], g[1] - d.get("out", 0), g[2], g[3], d["r"])); im = im * (1 - a) + grad(c["court"]) * a
    u = (X if not d.get("up") else Y) - 512; n = d.get("n", 8); step = (d["w"] if not d.get("up") else d["h"]) / n
    band = np.tanh(6 * (np.cos(np.pi * u / step) if d.get("half") else np.sin(np.pi * u / step)))[..., None]; im = im * (1 + c["bands"] * band)
    if c["kind"] == "clay": im = im * (1 + .035 * DRAG + .13 * POWDER + .16 * CLOUD)
    elif c["kind"] == "grass": im = im * (1 + .09 * BLADE + .05 * N2)
    else: im = im * (1 + .035 * N1 + .05 * N2 + .07 * SHEEN)
    if night: im = im * (.72 + .95 * np.exp(-((X - 512) ** 2 + (Y - 470) ** 2) / 2 / 250 ** 2))[..., None]
    else: im = im * (1 + .16 * np.exp(-((X - 512) ** 2 + (Y - 420) ** 2) / 2 / 260 ** 2))[..., None]
    im, a = sink(im, fl, d.get("depth", .5)); return Image.fromarray(np.dstack([np.clip(im, 0, 255), a * 255]).astype("uint8"), "RGBA")
def grp(n, op=1, tr=.2, sh=.5, glass=True, **k): return {"name": n, "layers": [{"name": n, "image-name": n + ".svg", "glass": glass, "opacity": op}], "shadow": {"kind": "neutral", "opacity": sh}, "specular": True, "translucency": {"enabled": tr > 0, "value": tr}, **k}
def build(p, d, c):
    shutil.rmtree(p, ignore_errors=True); os.makedirs(p + "/Assets"); put = lambda n, b: open(f"{p}/Assets/{n}.svg", "w").write(svg(b)); G = []
    if d.get("net") == "glass": x = marks(d)[1]; put("net", f'<path d="{P(x, False)}" stroke="#fff" stroke-width="{d.get("nw", 40)}" stroke-linecap="round"/>'); G.append(grp("net", 1, .35, .8))
    g = lambda q: {"linear-gradient": [rgb(q[0]), rgb(q[1])], "orientation": {"start": {"x": .5, "y": 0}, "stop": {"x": .5, "y": 1}}}; night = ("#23272f", "#0e1014")
    tiers = lambda: [(put(f"tier{n}", f'<path fill-rule="evenodd" fill="{c["line"]}" d="{P(soft(*o))}{P(soft(*i))}"/>'), G.append(grp(f"tier{n}", op, .5, .6))) for n, (o, i, op) in enumerate(d.get("tiers", []))]
    if d.get("plate"):
        tiers()
        put("plate", f'<path fill-rule="evenodd" fill="#fff" d="M-40 -40H1064V1064H-40Z{P(soft(*d["floor"], d["fr"]))}"/>'); q = grp("plate", 1, 0, .9); q["layers"][0]["fill-specializations"] = [{"value": g(c["ground"])}, {"appearance": "dark", "value": g(night)}]; G.append(q)
    put("lines", lines(d, c["line"])); G.append(grp("lines", 1, .18, .55))
    if not d.get("plate"): tiers()
    floor(d, c, 0).save(p + "/Assets/day.png"); floor(d, c, 1).save(p + "/Assets/night.png")
    G.append({"name": "court", "layers": [{"name": "court", "image-name-specializations": [{"value": "day.png"}, {"appearance": "dark", "value": "night.png"}], "glass": False, "position": {"scale": .5, "translation-in-points": [0, 0]}}], "shadow": {"kind": "none", "opacity": 0}, "specular": False, "translucency": {"enabled": False, "value": .5}})
    json.dump({"fill-specializations": [{"value": g(c["ground"])}, {"appearance": "dark", "value": g(night)}], "groups": G, "supported-platforms": {"squares": "shared"}}, open(p + "/icon.json", "w"), indent=2)
def export(p, f, r):
    q = subprocess.run([TOOL, p, "--export-image", "--output-file", f, "--platform", "iOS", "--rendition", r, "--width", "1024", "--height", "1024", "--scale", "1", "--design-generation", "27"], capture_output=True, text=True)
    if not os.path.exists(f): sys.exit(f + q.stdout[-300:] + q.stderr[-300:])
    im = Image.open(f); icc = im.info.get("icc_profile")
    if icc: ImageCms.profileToProfile(im.convert("RGBA"), ImageCms.ImageCmsProfile(io.BytesIO(icc)), ImageCms.createProfile("sRGB"), outputMode="RGBA").save(f)
ring = lambda a, b, r, k, op: ((a, b, 1024 - a, 1024 - b, r), (a + k, b + k, 1024 - a - k, 1024 - b - k, r - k), op)
from shapes import SHAPES
if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True); ids = list(SHAPES) if sys.argv[2] == "all" else sys.argv[2].split(","); ts = sys.argv[3].split(","); rs = sys.argv[4].split(",") if len(sys.argv) > 4 else ["Default"]
    todo = [(i, t) for i in ids for t in ts]
    with ThreadPoolExecutor(6) as ex:
        list(ex.map(lambda q: build(f"{out}/{q[0]}-{q[1]}.icon", SHAPES[q[0]], T[q[1]]), todo))
        list(ex.map(lambda q: export(f"{out}/{q[0]}-{q[1]}.icon", f"{out}/{q[0]}-{q[1]}{'' if q[2] == 'Default' else '-' + q[2]}.png", q[2]), [(*q, r) for q in todo for r in rs]))
