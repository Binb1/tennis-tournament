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
    """One person, 1 wide: a body with shoulders, and a round head: the face turned to the court, the hair above and behind."""
    h = .38 if up else 0
    return (lathe([(-.3, .42, .36, .05), (.18, .50, .40, .03), (.50 + h, .53, .36, 0), (.66 + h, .50, .30, 0), (.76 + h, .34, .22, 0), (.82 + h, .14, .13, 0)], 12),
            lathe([(.74 + h, .10, .10, .02), (.80 + h, .20, .20, .03), (.91 + h, .255, .265, .03), (1.02 + h, .255, .265, .02), (1.13 + h, .19, .20, .01), (1.19 + h, .03, .03, 0)], 10))


def hairy(b, up):
    """Which points of the head are hair (1) and which are face (0)."""
    h = .38 if up else 0
    return np.clip(((b[:, 2] - h - 1.02) * 5.5 - b[:, 1] * 2.6) + .35, 0, 1)


HAIR = [("#1d130e", 30), ("#38241a", 26), ("#6a4628", 14), ("#b08a52", 10), ("#8d8a88", 7), ("#e9e6df", 9), ("#0e0e12", 4)]  # the white ones: caps
WORD = []  # the words written in the seats, as hd.py makes them: a picture, and where it lies
ARMS = .25  # of the people who stand: how many raise their arms
GLOW = .40  # of the letters
GAIN, NEAR = 1.08, .28  # more light on the clothes: everywhere, and next to the court


# What people wear: colour, share, and how much more of it near the court.
FAMILIES = {
    "laver": [("#0d4299", 24), ("#1b62bb", 20), ("#0b2658", 18), ("#d3d8de", 13, .5), ("#cfc5b2", 6, .5), ("#7faede", 10, .3), ("#111a2c", 6), ("#b84a3c", 2, .6), ("#c79a4c", 1, .5)],
    "chatrier": [("#c9b28c", 24), ("#dccdb0", 20), ("#8f7a5c", 12), ("#e9e7e0", 21, .5), ("#22304f", 13), ("#7f93ad", 4), ("#a3492a", 6, .6)],
    "centre": [("#15522d", 22), ("#247440", 18), ("#0b2f1a", 20), ("#d9dbd3", 16, .5), ("#d3c8ac", 9, .4), ("#66429a", 6, .4), ("#1b2a40", 5), ("#93b09c", 4)],
    "ashe": [("#152961", 22), ("#1f4ab2", 22), ("#0b1537", 16), ("#d3d6dc", 17, .5), ("#cfc6b6", 7, .4), ("#b4323a", 6, .6), ("#7f9fd2", 6), ("#1b1f28", 4)]}
SKIN = "#d8b49c"
FACE = .50  # how much of the face is skin, the rest the colour of the clothes
CALLS, HEADS = [], []


def material():
    """Each person has a colour of his own. Where the word falls, they all wear its ink: the word is a fine picture, seen from the
    camera on the slope of the stand, and every point of the crowd asks it, so that the letters have a true edge."""
    if "crowd" in bpy.data.materials:
        return bpy.data.materials["crowd"]
    m = bpy.data.materials.new("crowd")
    m.use_nodes = True
    t = m.node_tree
    b = t.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = .85
    b.inputs["Specular IOR Level"].default_value = .1
    a = t.nodes.new("ShaderNodeAttribute")
    a.attribute_name = "Color"
    t.links.new(a.outputs["Color"], b.inputs["Base Color"])
    return m


def write(seats, off, ink):
    """Puts the last word on the stand of these seats (the ones that the word touches)."""
    word = WORD[-1]
    k, c = np.polyfit(seats[:, 1], seats[:, 2] + off, 1)  # the slope: height = k y + c
    print(f"  the word lies on its slope to {np.abs(seats[:, 2] + off - k * seats[:, 1] - c).max():.2f} m")
    t = material().node_tree
    new = lambda kind: t.nodes.new("ShaderNode" + kind)
    d = word["eye"]  # towards the camera
    # A point p is seen on the slope at p + s d, with s = (k y + c - z) / (dz - k dy).
    den = d[2] - k * d[1]
    s_ = np.array([0, k, -1]) / den
    h, w = word["image"].shape
    x_, y_ = np.array([1, 0, 0]) + d[0] * s_, np.array([0, 1, 0]) + d[1] * s_
    rows = [(x_ * word["ax"] / w, (word["bx"] + word["ax"] * d[0] * c / den) / w),
            (-y_ * word["ay"] / h, 1 - (word["by"] + word["ay"] * d[1] * c / den) / h), (s_, c / den)]
    place, uv, got = new("NewGeometry"), new("CombineXYZ"), []
    for v, e in rows:
        q, plus = new("VectorMath"), new("Math")
        q.operation = "DOT_PRODUCT"
        q.inputs[1].default_value, plus.inputs[1].default_value = v, e
        t.links.new(place.outputs["Position"], q.inputs[0]), t.links.new(q.outputs["Value"], plus.inputs[0])
        got.append(plus.outputs[0])
    t.links.new(got[0], uv.inputs[0]), t.links.new(got[1], uv.inputs[1])
    im = bpy.data.images.new("word", w, h, float_buffer=True)
    im.colorspace_settings.name = "Non-Color"
    im.pixels.foreach_set(np.dstack([word["image"][::-1]] * 3 + [np.ones((h, w))]).astype("float32").ravel())
    im.pack()
    tex, ramp = new("TexImage"), new("MapRange")
    tex.image, tex.extension, tex.interpolation = im, "CLIP", "Cubic"
    t.links.new(uv.outputs[0], tex.inputs["Vector"]), t.links.new(tex.outputs["Color"], ramp.inputs[0])
    ramp.inputs[1].default_value, ramp.inputs[2].default_value = .35, .65
    close, both = new("Math"), new("Math")  # only on this stand
    close.operation, both.operation = "COMPARE", "MULTIPLY"
    close.inputs[1].default_value, close.inputs[2].default_value = 0, 3.
    t.links.new(got[2], close.inputs[0]), t.links.new(close.outputs[0], both.inputs[0]), t.links.new(ramp.outputs[0], both.inputs[1])
    pale, color, mix = new("Attribute"), new("VectorMath"), new("Mix")
    pale.attribute_name, color.operation, color.inputs[0].default_value, mix.data_type = "pale", "SCALE", ink, "RGBA"
    dull = new("VectorMath")  # half of its light is its own, so that it is as white at the top as near the lamps
    dull.operation, dull.inputs["Scale"].default_value = "SCALE", .55
    t.links.new(color.outputs[0], dull.inputs[0])
    b = t.nodes["Principled BSDF"].inputs["Base Color"]
    t.links.new(pale.outputs["Fac"], color.inputs["Scale"])
    t.links.new(b.links[0].from_socket, mix.inputs[6]), t.links.new(dull.outputs[0], mix.inputs[7])
    glow = new("VectorMath")
    glow.operation = "SCALE"
    t.links.new(color.outputs[0], glow.inputs[0]), t.links.new(both.outputs[0], glow.inputs["Scale"])
    t.links.new(glow.outputs[0], t.nodes["Principled BSDF"].inputs["Emission Color"])
    t.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = GLOW
    t.links.new(both.outputs[0], mix.inputs[0]), t.links.new(mix.outputs[2], b)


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


def crowd(at, facing, size, seat, letters=None, height=0., pose="full", box=None, family=None, person=.43, ink="#f7f9fc", light=(1.0, .84), patch=1., shade=None, bright=1., **old):
    """at: the feet of the seats (n, 3). facing: flat direction towards the court (n, 2), any length. size: width of a seat
    in metres (one, or n). seat: colour of the seats, "#rrggbb". letters: True for the seats of the lettering, height: place
    in the stand, 0 at the court, 1 at the top (one, or n). box: width, depth and height of your seats.
    family: "laver", "chatrier", "centre", "ashe", or a list of (colour, share, how much more near the court).
    person: width of a person in metres: about 4.4 points of a picture 1600 wide. ink: colour of the letters.
    light: brightness near the court and at the top (heights 0 and 1), or an array with one value per seat. patch: how much people of one colour sit together.
    bright: more light on the letters. shade: colour of the dark between people."""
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
    near = nearest(at[white], spot)[1] < 1.35 if white.any() else np.zeros(len(who), bool)  # round the letters: only the first three colours
    keep = strew(spot, person * .70)
    who, spot, near = who[keep], spot[keep], near[keep]
    up0 = up
    m = len(who)

    # Their clothes: patches of 3 to 10 people with the same colour, by smooth noise.
    if family is None:
        family = [(seat, 60), ("#f4f5f6", 16, .5), ("#e9e0cf", 9, .5), ("#1a2438", 9), ("#c9503c", 6, .6)]
    wear = FAMILIES[family] if isinstance(family, str) else family
    rgb, share = np.array([lin(q[0]) for q in wear]), np.array([q[1] for q in wear], float)
    low = np.exp(-height[who] / .16)[:, None] * np.array([q[2] if len(q) > 2 else 0 for q in wear])
    score = patch * field(spot, rng, 1.0, len(wear)) + rng.gumbel(0, .8, (m, len(wear))) + 1.5 * low
    dark = (rgb @ [.21, .72, .07] < .30) & (np.arange(len(wear)) < 4)  # so that the word stands out
    dark = dark if dark.any() else np.arange(len(wear)) < 3
    score = np.where(near[:, None] & ~dark, -99, score)
    weight = np.zeros(len(wear))
    for _ in range(40):
        got = np.bincount(np.argmax(score + weight, 1), minlength=len(wear)) / m
        weight += .8 * np.log((share / share.sum() + .002) / (got + .002))
    shirt = rgb[np.argmax(score + weight, 1)]
    shirt = shirt * np.exp(rng.normal(-.12, .38, (m, 1)) + .14 * field(spot, rng, 3.))
    warm = np.exp(-height[who] / .13)[:, None] * [.22, .12, .02]
    dim = (light if isinstance(light, np.ndarray) else light[0] + (light[1] - light[0]) * height)[:, None]
    own = np.random.default_rng([12, len(CALLS)])
    skin = (lin(SKIN) + lin("#d8b49c")) / 2 * own.choice([1., .86, .62, .34], (m, 1), p=[.5, .28, .12, .10]) * np.exp(own.normal(0, .14, (m, 1)))
    face_ = skin * FACE + shirt * (1 - FACE)
    hair = np.array([lin(q[0]) for q in HAIR])[own.choice(len(HAIR), m, p=np.array([q[1] for q in HAIR]) / 100)]
    hair = hair * .68 + shirt * .32
    shine = GAIN + NEAR * np.exp(-height[who] / .2)[:, None]
    shirt, face_, hair = ((q * (1 + warm) * dim[who] * shine) for q in (shirt, face_, hair))
    joy = own.random(m) < ARMS
    pale = own.uniform(.84, 1., m)
    if pose == "up":
        shirt, face_, hair = shirt * 1.08, face_ * 1.15, hair * 1.1
    wide = person * rng.uniform(.88, 1.14, m)

    # When they come, 2 to 4 neighbours together, a little earlier near the stairs. Where they are: the angle.
    everyone, owner = spot, who
    seeds = rng.permutation(len(owner))[:max(len(owner) // 3, 1)]
    away = np.linalg.norm(np.diff(at, axis=0), axis=1) > 1.7 * size[1:]
    run = np.concatenate([[0], np.cumsum(away)])
    k = np.arange(n)
    inside = np.minimum(np.minimum(k - np.searchsorted(run, run), np.searchsorted(run, run, "right") - 1 - k) * size / 4, 1)
    drawn = .02 + .98 * np.clip(rng.random(len(seeds)) * .86 + .14 * inside[owner[seeds]], 0, 1)
    value = lambda p: np.column_stack([drawn[nearest(everyone[seeds], p)[0]], np.arctan2(p[:, 1], p[:, 0]) / (2 * np.pi) % 1, np.ones(len(p))])

    V, F, C, P = [], [], [], []

    def put(v, q, color, light_=.52):
        """v: (people, points, 3); light_: how white it is in a letter"""
        P.append(np.repeat(np.broadcast_to(light_, len(v)), v.shape[1]))
        F.append((q[None] + np.arange(len(v))[:, None, None] * v.shape[1]).reshape(-1, 4) + sum(map(len, V)))
        V.append(v.reshape(-1, 3))
        C.append(np.repeat(color, v.shape[1], 0) if color.ndim == 2 else color.reshape(-1, 3))

    # The cloth: covers seats and steps, so that nothing of them shows. In the colour of the seats when empty, dark under people.
    lay = (np.full(n, tall * .80) if pose == "empty" else tall * 1.03 + .4 * up)[:, None, None]
    corner = np.array([(x, y, z_) for z_ in (0, 1) for x, y in ((-.5, -.42), (.5, -.42), (.5, .60), (-.5, .60))])
    v = at[:, None] + flat[:, None] * (corner[None, :, :1] * size[:, None, None] * 1.03) + back[:, None] * corner[None, :, 1:2] + top * (corner[None, :, 2:] * (lay + .1) - .1)
    faces = np.array([(4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)])
    if pose == "map":
        put(v, faces, value(at))
    else:
        put(v, faces, (lin(seat) * .92 if pose == "empty" else lin(shade) if shade else lin(seat) * .16) * dim * np.ones((n, 1)))

    if pose != "empty":
        ahead = face[who]
        across = np.column_stack([ahead[:, 1], -ahead[:, 0]])
        ahead = ahead + across * own.normal(0, .35, (m, 1))  # nobody looks exactly the same way
        ahead = ahead / np.linalg.norm(ahead, axis=1)[:, None]
        across = np.column_stack([ahead[:, 1], -ahead[:, 0]])
        foot = spot + top * (tall * .5 + .4 * up0[who] + own.normal(0, .035, m))[:, None]
        colors = [value(spot)] * 2 if pose == "map" else (shirt, None)
        for shape in ([shapes(False), shapes(True)] if pose == "map" else [shapes(pose == "up")]):
            for (b, q), color in zip(shape, colors):
                if color is None:
                    k_ = hairy(b, pose == "up")[None, :, None]
                    color = np.clip(face_[:, None] * (1 - k_) + hair[:, None] * k_, 0, 1)
                w = b[None] * wide[:, None, None]
                w = np.concatenate([across[:, None] * w[..., :1] + ahead[:, None] * w[..., 1:2], w[..., 2:]], 2)
                put(w + foot[:, None], q, np.clip(color, 0, 1), pale)
        if pose == "map":
            HEADS.append(np.column_stack([foot + top * wide[:, None] * 1.0, colors[0][:, :2]]))
        if pose in ("up", "map"):  # arms in the air, sleeves and hands
            b, q = lathe([(0, .5, .5, 0), (.45, .45, .45, 0), (.55, .38, .38, 0), (.9, .36, .36, 0), (1., .44, .44, 0), (1.12, .05, .05, 0)], 6)
            hand = (b[:, 2] > .5)[None, :, None]
            who_ = np.flatnonzero(joy)
            reach = own.uniform(.55, .85, (len(who_), 2))
            lean = own.uniform(-.08, .40, (len(who_), 2))
            fore = own.uniform(0, .30, len(who_))
            for g in (0, 1):
                s_ = (-1, 1)[g]
                a0 = np.column_stack([np.full(len(who_), s_ * .44), 0 * fore, np.full(len(who_), 1.06)])
                way = np.column_stack([s_ * lean[:, g], fore, reach[:, g]])
                axis = way / np.linalg.norm(way, axis=1)[:, None]
                e0 = np.cross(axis, [0, 1., 0])
                e0 /= np.linalg.norm(e0, axis=1)[:, None]
                e1 = np.cross(axis, e0)
                p = a0[:, None] + way[:, None] * b[None, :, 2:] + .24 * (e0[:, None] * b[None, :, :1] + e1[:, None] * b[None, :, 1:2])
                p = p * wide[who_, None, None]
                p = np.concatenate([across[who_, None] * p[..., :1] + ahead[who_, None] * p[..., 1:2], p[..., 2:]], 2)
                color = colors[0][who_] if pose == "map" else np.clip(shirt[who_, None] * (1 - hand) + 1.15 * face_[who_, None] * hand, 0, 1)
                put(p + foot[who_, None], q, color, pale[who_])
    V, F, C, P = np.concatenate(V), np.concatenate(F), np.concatenate(C), np.concatenate(P)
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
    me.attributes.new("pale", "FLOAT", "POINT").data.foreach_set("value", P.astype("float32"))
    if white.any() and WORD and pose != "map":
        write(at[white], tall * .5 + .4 * np.median(up) + person * .55, [float(v) for v in np.clip(lin(ink) * bright, 0, 1)])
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
