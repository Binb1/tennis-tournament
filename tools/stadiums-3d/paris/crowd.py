"""A full stand as an effect: soft blobs that touch on every side, no rows, no seats, no figures. Copy this file beside your kit.

    import crowd
    crowd.crowd(at, facing, size, "#1b78ca", letters=on, height=h, pose=pose, box=(w, d, tall), family="laver")   # once per stand, after kit.start()
    crowd.map_pass("work/laver-map.webp", "work/laver-seats.json")   # pose "map": instead of the render, once the camera is set

pose: "empty" (a smooth cloth in the colour of the seats, the seats just show), "full", "up" (the same people, higher and
brighter), "map". People are strewn evenly over the surface of the stand and not on the seats: the size and the
spacing of your seats do not matter. Only the letters stay on their seats. Same seats in the same order = same people."""
import json

import bpy
import numpy as np
from mathutils import Vector, kdtree


def lin(h):
    c = np.array([int(h.lstrip("#")[i:i + 2], 16) / 255 for i in (0, 2, 4)])
    return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)


def lathe(levels, n):
    """A little turned shape: rings (z, half width, half depth, shift forwards)."""
    t = np.arange(n) / n * 2 * np.pi + np.pi / n
    v = np.concatenate([np.column_stack([w * np.cos(t), d * np.sin(t) + f, 0 * t + z]) for z, w, d, f in levels])
    i, j = [q.ravel() for q in np.meshgrid(np.arange(len(levels) - 1), np.arange(n), indexing="ij")]
    return v, np.column_stack([i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j])


def shapes(up):
    """One person, 1 wide: a soft body, and a small head that only gives a lighter top."""
    h = .38 if up else 0
    return (lathe([(-.3, .40, .34, 0), (.30, .50, .42, 0), (.56 + h, .46, .38, 0), (.76 + h, .30, .26, 0), (.84 + h, .03, .03, 0)], 8),
            lathe([(.68 + h, .18, .18, .03), (.84 + h, .25, .25, .03), (.99 + h, .20, .20, .03), (1.08 + h, .02, .02, .03)], 6))


# What people wear: colour, share, and how much more of it near the court.
FAMILIES = {
    "laver": [("#0d4299", 24), ("#1b62bb", 20), ("#0b2658", 18), ("#d3d8de", 13, .5), ("#cfc5b2", 6, .5), ("#7faede", 10, .3), ("#111a2c", 6), ("#b84a3c", 2, .6), ("#c79a4c", 1, .5)],
    "chatrier": [("#c9b28c", 24), ("#dccdb0", 20), ("#8f7a5c", 12), ("#e9e7e0", 21, .5), ("#22304f", 13), ("#7f93ad", 4), ("#a3492a", 6, .6)],
    "centre": [("#15522d", 22), ("#247440", 18), ("#0b2f1a", 20), ("#d9dbd3", 16, .5), ("#d3c8ac", 9, .4), ("#66429a", 6, .4), ("#1b2a40", 5), ("#93b09c", 4)],
    "shanghai": [("#123f94", 24), ("#1f62c0", 19), ("#0b2458", 18), ("#d3d8de", 14, .4), ("#cfc5b2", 6, .3), ("#b0303a", 9, 2.2), ("#8fb2de", 6), ("#161d30", 4)],
    "paris": [("#23305f", 24), ("#3d3a8a", 20), ("#141a36", 20), ("#cfd2dc", 15, .5), ("#cbbfae", 8, .5), ("#7a63c8", 7), ("#8a4a3a", 3, .6), ("#12141c", 3)],
    "ashe": [("#152961", 22), ("#1f4ab2", 22), ("#0b1537", 16), ("#d3d6dc", 17, .5), ("#cfc6b6", 7, .4), ("#b4323a", 6, .6), ("#7f9fd2", 6), ("#1b1f28", 4)]}
SKIN = "#d8b49c"
CALLS, HEADS = [], []


def material():
    if "crowd" in bpy.data.materials:
        return bpy.data.materials["crowd"]
    m = bpy.data.materials.new("crowd")
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = .85
    b.inputs["Specular IOR Level"].default_value = .1
    a = m.node_tree.nodes.new("ShaderNodeAttribute")
    a.attribute_name = "Color"
    m.node_tree.links.new(a.outputs["Color"], b.inputs["Base Color"])
    return m


def field(p, rng, length, n=1):
    """Smooth noise at the points p, about 0 +- 1, with patches of the given size in metres: n of them."""
    k = rng.normal(0, 1 / length, (n, 24, 3))
    return np.cos(np.einsum("ij,nkj->nik", p, k) * 1.6 + rng.uniform(0, 7, (n, 1, 24))).sum(2).T / 24 ** .5 * 2 ** .5


def strew(p, r):
    """Which points to keep so that none is nearer than r to another: even, but in no order."""
    cell, kept = {}, []
    g = np.floor(p / r).astype(int).tolist()
    q = p.tolist()
    around = [(a, b, c) for a in (-1, 0, 1) for b in (-1, 0, 1) for c in (-1, 0, 1)]
    for i, (a, b, c) in enumerate(g):
        x, y, z = q[i]
        if all((x - u) ** 2 + (y - v) ** 2 + (z - w) ** 2 >= r * r for da, db, dc in around for u, v, w in cell.get((a + da, b + db, c + dc), ())):
            cell.setdefault((a, b, c), []).append(q[i])
            kept.append(i)
    return np.array(kept, int)


def nearest(points, to):
    tree = kdtree.KDTree(len(points))
    for i, p in enumerate(points):
        tree.insert(Vector(p), i)
    tree.balance()
    got = [tree.find(Vector(p)) for p in to]
    return np.array([g[1] for g in got], int), np.array([g[2] for g in got])


def slope(at, face, side, size):
    """From each seat to the row behind: how far back, how far up."""
    tree = kdtree.KDTree(len(at))
    for i, p in enumerate(at):
        tree.insert(Vector(p), i)
    tree.balance()
    out, up = np.full(len(at), np.nan), np.full(len(at), np.nan)
    for i, p in enumerate(at):
        for q, k, d in tree.find_n(Vector(p), 26):
            v = np.array(q) - p
            b, s = -v[:2] @ face[i], abs(v[:2] @ side[i])
            if abs(b) > .18 and s < .8 * size[i]:
                out[i], up[i] = abs(b), v[2] * np.sign(b)
                break
    out, up = (np.where(np.isnan(q), np.nanmedian(q), q) for q in (out, up))
    return np.minimum(out, 1.6 * np.median(out)), np.minimum(up, 1.6 * np.median(up))


def crowd(at, facing, size, seat, letters=None, height=0., pose="full", box=None, family=None, person=.43, ink="#f7f9fc", light=(1.0, .84), **old):
    """at: the feet of the seats (n, 3). facing: flat direction towards the court (n, 2), any length. size: width of a seat
    in metres (one, or n). seat: colour of the seats, "#rrggbb". letters: True for the seats of the lettering, height: place
    in the stand, 0 at the court, 1 at the top (one, or n). box: width, depth and height of your seats.
    family: "laver", "chatrier", "centre", "ashe", or a list of (colour, share, how much more near the court).
    person: width of a person in metres: about 4.4 points of a picture 1600 wide. ink: colour of the letters.
    light: brightness near the court and at the top."""
    CALLS.append(1)
    rng = np.random.default_rng([11, len(CALLS)])
    at = np.asarray(at, float).reshape(-1, 3)
    n = len(at)
    if not n:
        return
    face = np.broadcast_to(np.asarray(facing, float), (n, 2))
    face = face / np.linalg.norm(face, axis=1)[:, None]
    side = np.column_stack([face[:, 1], -face[:, 0]])
    size, height = (np.broadcast_to(np.asarray(q, float), n) for q in (size, height))
    white = np.zeros(n, bool) if letters is None else np.broadcast_to(np.asarray(letters, bool), n)
    tall = box[2] if box is not None else .4
    out, up = slope(at, face, side, size)
    back = np.column_stack([-face * out[:, None], up])
    flat = np.column_stack([side, np.zeros(n)])
    top = np.array([0, 0, 1.])

    # The people: many places by lot on the surface of the stand, of which only an even part is kept.
    many = int(np.ceil(np.median(size * np.hypot(out, up)) / person ** 2 * 16)) + 2
    who = np.concatenate([rng.permutation(n) for _ in range(many)])
    spot = at[who] + flat[who] * (rng.uniform(-.62, .62, len(who)) * size[who])[:, None] + back[who] * rng.uniform(-.35, .65, (len(who), 1))
    clear = ~white[who]
    near = np.zeros(len(who), bool)  # round the letters: only the first three colours of the family
    if white.any():
        far = nearest(at[white], spot)[1]
        near = far < 1.35
        clear[clear] = nearest(at[white], spot[clear])[1] > (np.median(size) + person) * .5
    who, spot, near = who[clear], spot[clear], near[clear]
    keep = strew(spot, person * .74)
    who, spot, near = who[keep], spot[keep], near[keep]
    m = len(who)

    # Their clothes: patches of 3 to 10 people with the same colour, by smooth noise.
    if family is None:
        family = [(seat, 60), ("#f4f5f6", 16, .5), ("#e9e0cf", 9, .5), ("#1a2438", 9), ("#c9503c", 6, .6)]
    wear = FAMILIES[family] if isinstance(family, str) else family
    rgb, share = np.array([lin(q[0]) for q in wear]), np.array([q[1] for q in wear], float)
    low = np.exp(-height[who] / .16)[:, None] * np.array([q[2] if len(q) > 2 else 0 for q in wear])
    score = 1.0 * field(spot, rng, 1.0, len(wear)) + rng.gumbel(0, .8, (m, len(wear))) + 1.5 * low
    score = np.where(near[:, None] & (np.arange(len(wear)) > 2), -99, score)
    weight = np.zeros(len(wear))
    for _ in range(40):
        got = np.bincount(np.argmax(score + weight, 1), minlength=len(wear)) / m
        weight += .8 * np.log((share / share.sum() + .002) / (got + .002))
    shirt = rgb[np.argmax(score + weight, 1)]
    shirt = shirt * np.exp(rng.normal(-.12, .38, (m, 1)) + .14 * field(spot, rng, 3.))
    warm = np.exp(-height[who] / .13)[:, None] * [.22, .12, .02]
    dim = (light[0] + (light[1] - light[0]) * height)[:, None]
    head = shirt * .75 + lin(SKIN) * .25 * np.exp(rng.normal(-.1, .5, (m, 1)))
    shirt, head = ((q * (1 + warm) * dim[who]) for q in (shirt, head))
    if pose == "up":
        shirt, head = shirt * 1.08, head * 1.35
    wide = person * rng.uniform(.88, 1.14, m)

    # When they come, 2 to 4 neighbours together, a little earlier near the stairs. Where they are: the angle.
    everyone, owner = np.vstack([spot, at[white]]), np.concatenate([who, np.nonzero(white)[0]])
    seeds = rng.permutation(len(owner))[:max(len(owner) // 3, 1)]
    away = np.linalg.norm(np.diff(at, axis=0), axis=1) > 1.7 * size[1:]
    run = np.concatenate([[0], np.cumsum(away)])
    k = np.arange(n)
    inside = np.minimum(np.minimum(k - np.searchsorted(run, run), np.searchsorted(run, run, "right") - 1 - k) * size / 4, 1)
    drawn = .02 + .98 * np.clip(rng.random(len(seeds)) * .86 + .14 * inside[owner[seeds]], 0, 1)
    value = lambda p: np.column_stack([drawn[nearest(everyone[seeds], p)[0]], np.arctan2(p[:, 1], p[:, 0]) / (2 * np.pi) % 1, np.ones(len(p))])

    V, F, C = [], [], []

    def put(v, q, color):
        """v: (people, points, 3)"""
        F.append((q[None] + np.arange(len(v))[:, None, None] * v.shape[1]).reshape(-1, 4) + sum(map(len, V)))
        V.append(v.reshape(-1, 3))
        C.append(np.repeat(color, v.shape[1], 0))

    # The cloth: covers seats and steps, so that nothing of them shows. In the colour of the seats when empty, dark under people.
    lay = (np.full(n, tall * .80) if pose == "empty" else tall * 1.03 + .4 * up)[:, None, None]
    corner = np.array([(x, y, z_) for z_ in (0, 1) for x, y in ((-.5, -.42), (.5, -.42), (.5, .60), (-.5, .60))])
    v = at[:, None] + flat[:, None] * (corner[None, :, :1] * size[:, None, None] * 1.03) + back[:, None] * corner[None, :, 1:2] + top * (corner[None, :, 2:] * (lay + .1) - .1)
    faces = np.array([(4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)])
    if pose == "map":
        put(v, faces, value(at))
    else:
        put(v, faces, np.where(white[:, None], lin(ink), lin(seat) * (.92 if pose == "empty" else .16) * dim))

    if pose != "empty":
        ahead = face[who]
        across = np.column_stack([ahead[:, 1], -ahead[:, 0]])
        foot = spot + top * (tall * .5 + .4 * up[who])[:, None]
        colors = [value(spot)] * 2 if pose == "map" else (shirt, head)
        for shape in ([shapes(False), shapes(True)] if pose == "map" else [shapes(pose == "up")]):
            for (b, q), color in zip(shape, colors):
                w = b[None] * wide[:, None, None]
                w = np.concatenate([across[:, None] * w[..., :1] + ahead[:, None] * w[..., 1:2], w[..., 2:]], 2)
                put(w + foot[:, None], q, np.clip(color, 0, 1))
        if pose == "map":
            HEADS.append(np.column_stack([foot + top * wide[:, None] * 1.0, colors[0][:, :2]]))
        if white.any():  # the letters: one low bump on each seat, all the same
            p, h = at[white], .30 if pose == "up" else .06
            b, q = lathe([(-.2, .50, .50, 0), (.50 + h, .50, .46, 0), (.72 + h, .32, .30, 0), (.76 + h, .02, .02, 0)], 8)
            w = b[None] * np.array([1, 1, 1.]) * size[white][:, None, None]
            w[..., 1] *= (np.hypot(out, up) / size)[white][:, None]
            w = np.concatenate([side[white][:, None] * w[..., :1] + face[white][:, None] * w[..., 1:2], w[..., 2:]], 2)
            put(w + (p + top * (tall * .8 + .3 * up[white])[:, None])[:, None], q, value(p) if pose == "map" else lin(ink) * rng.uniform(.74, 1, (len(p), 1)))
    V, F, C = np.concatenate(V), np.concatenate(F), np.concatenate(C)
    me = bpy.data.meshes.new("crowd")
    me.vertices.add(len(V))
    me.vertices.foreach_set("co", V.astype("float32").ravel())
    me.loops.add(F.size)
    me.loops.foreach_set("vertex_index", F.astype("int32").ravel())
    me.polygons.add(len(F))
    me.polygons.foreach_set("loop_start", np.arange(0, F.size, 4, dtype="int32"))
    me.polygons.foreach_set("loop_total", np.full(len(F), 4, "int32"))
    me.materials.append(material())
    me.update(calc_edges=True)
    me.color_attributes.new("Color", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.column_stack([C, np.ones(len(C))]).astype("float32").ravel())
    smooth = np.arange(len(F)) >= 5 * n
    me.polygons.foreach_set("use_smooth", smooth)
    bpy.context.scene.collection.objects.link(bpy.data.objects.new("crowd", me))
    print(f"  crowd: {m} people on {n} seats, {pose}, " + " ".join(f"{q[0]} {g:.0%}" for q, g in zip(wear, got)))


def map_pass(out, points=None, count=60):
    """Who is where, exact values (R when they come, G the angle, B 1), for the camera and size already set in the scene.
    out: the lossless webp; points: the json with visible heads."""
    from PIL import Image
    from bpy_extras.object_utils import world_to_camera_view
    s = bpy.context.scene
    for m in bpy.data.materials:
        m.use_nodes = True
        t = m.node_tree
        t.nodes.clear()
        o, e = t.nodes.new("ShaderNodeOutputMaterial"), t.nodes.new("ShaderNodeEmission")
        e.inputs["Color"].default_value = (0, 0, 0, 1)
        t.links.new(e.outputs[0], o.inputs["Surface"])
        if m.name == "crowd":
            a = t.nodes.new("ShaderNodeAttribute")
            a.attribute_name = "Color"
            t.links.new(a.outputs["Color"], e.inputs["Color"])
    for o in [o for o in s.objects if o.type == "LIGHT"]:
        bpy.data.objects.remove(o)
    s.world = None
    c = s.cycles
    c.samples, c.use_denoising, c.use_adaptive_sampling = 1, False, False
    c.pixel_filter_type, c.filter_width = "BOX", .01  # one ray through the middle of each point
    c.max_bounces = 0
    s.render.film_transparent = True
    s.render.image_settings.file_format, s.render.image_settings.color_mode, s.render.image_settings.color_depth = "OPEN_EXR", "RGBA", "32"
    s.render.filepath = out.rsplit(".", 1)[0] + ".exr"
    bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(s.render.filepath, check_existing=False)
    im.colorspace_settings.name = "Non-Color"
    w, h = im.size
    px = np.empty(w * h * 4, "float32")
    im.pixels.foreach_get(px)
    px = px.reshape(h, w, 4)[::-1, :, :3]
    px = (np.where(px[..., 2:] > .5, px, 0) * 255 + .5).astype("uint8")
    Image.fromarray(px, "RGB").save(out, lossless=True, exact=True, quality=100, method=6)
    print(f"  map: {(px[..., 2] > 0).mean():.1%} of the picture, {out}")
    if points:
        heads = np.concatenate(HEADS)
        uv = np.array([world_to_camera_view(s, s.camera, Vector(p)) for p in heads[:, :3]])
        x, y = uv[:, 0], 1 - uv[:, 1]
        i, j = np.clip((x * w).astype(int), 0, w - 1), np.clip((y * h).astype(int), 0, h - 1)
        seen = (x > 0) & (x < 1) & (y > 0) & (y < 1) & (np.abs(px[j, i, :2] - (heads[:, 3:] * 255 + .5).astype(int)) <= 1).all(1) & (px[j, i, 2] > 0)
        for a in range(-4, 5):  # well inside the stands, not on an edge
            for b in range(-4, 5):
                if abs(a) in (0, 4) and abs(b) in (0, 4):
                    seen &= px[np.clip(j + a - 1, 0, h - 3)[:, None] + np.arange(3), np.clip(i + b, 0, w - 1)[:, None], 2].any(1)
        p = np.column_stack([x, y]).astype(float)[seen]
        got = [int(np.random.default_rng(3).integers(len(p)))]  # far from one another
        rng, far = np.random.default_rng(5), np.full(len(p), 9.)
        for _ in range(count - 1):
            far = np.minimum(far, np.hypot(*((p - p[got[-1]]) * [1, h / w]).T))
            got.append(int(np.argmax(far * rng.uniform(.6, 1, len(p)))))
        json.dump([[round(float(v), 4) for v in q] for q in p[got]], open(points, "w"))
        print(f"  heads: {seen.sum()} seen, {count} kept")
