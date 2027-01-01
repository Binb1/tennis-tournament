"""Small tools shared by the scenes: shapes, materials, light, camera, picture. Metres, z up."""
import math
import os
import time

import crowd
import bpy
import numpy as np
from mathutils import Matrix, Vector
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
TURN, TILT = 24.2, 41.3  # measured on the football pictures (fit.py); they are seen with no perspective
PILES, MATS = {}, {}
FAMILY = None  # of the crowd
POSE = "full"  # of the crowd: empty, full, up, map
NIGHT = True


# ---------------------------------------------------------------- shapes
def add(mat, verts, faces, colors=None):
    """Keeps a piece for later: one object per material is made at the end. colors: light values, one per point."""
    PILES.setdefault(mat, []).append((np.asarray(verts, float).reshape(-1, 3), np.asarray(faces, int), colors))


def loft(mat, *rings, closed=True):
    """A skin over rings of n points each."""
    n = len(rings[0])
    i = np.arange(n if closed else n - 1)
    j = (i + 1) % n
    faces = [np.column_stack([k * n + i, k * n + j, (k + 1) * n + j, (k + 1) * n + i]) for k in range(len(rings) - 1)]
    add(mat, np.concatenate(rings), np.concatenate(faces))


def fill(mat, ring):
    """A flat lid."""
    n = len(ring)
    i = np.arange(n)
    add(mat, np.vstack([ring, ring.mean(0)]), np.column_stack([i, (i + 1) % n, np.full(n, n)]))


def tubes(mat, pairs, r, sides=8):
    """Straight round bars, all of one radius."""
    pairs = np.asarray(pairs, float).reshape(-1, 2, 3)
    a, b = pairs[:, 0], pairs[:, 1]
    d = b - a
    d /= np.linalg.norm(d, axis=1)[:, None]
    up = np.where(np.abs(d[:, 2:]) > .9, [[1., 0, 0]], [[0, 0, 1.]])
    u = np.cross(d, up)
    u /= np.linalg.norm(u, axis=1)[:, None]
    v = np.cross(d, u)
    t = np.arange(sides) / sides * 2 * np.pi
    ring = (u[:, None] * np.cos(t)[None, :, None] + v[:, None] * np.sin(t)[None, :, None]) * r
    verts = np.concatenate([a[:, None] + ring, b[:, None] + ring], 1)
    i, j = np.arange(sides), (np.arange(sides) + 1) % sides
    f = np.column_stack([i, j, j + sides, i + sides])
    add(mat, verts, (f[None] + np.arange(len(a))[:, None, None] * 2 * sides).reshape(-1, 4))


def path(mat, points, r, closed=False, sides=8):
    p = np.asarray(points, float)
    q = np.roll(p, -1, 0) if closed else p[1:]
    tubes(mat, np.stack([p[:len(q)], q], 1), r, sides)


BOX = np.array([(x, y, z) for z in (0, 1) for y in (-.5, .5) for x in (-.5, .5)])
BOX_F = np.array([(4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5), (0, 2, 3, 1)])


def boxes(mat, at, along, size):
    """Upright boxes standing on `at`; `along` is the flat direction of their first side."""
    at, along = np.asarray(at, float).reshape(-1, 3), np.asarray(along, float).reshape(-1, 2)
    size = np.broadcast_to(np.asarray(size, float), (len(at), 3))
    x = BOX[None, :, 0] * size[:, :1]
    y = BOX[None, :, 1] * size[:, 1:2]
    v = np.stack([at[:, :1] + x * along[:, :1] - y * along[:, 1:], at[:, 1:2] + x * along[:, 1:] + y * along[:, :1],
                  at[:, 2:] + BOX[None, :, 2] * size[:, 2:]], -1)
    add(mat, v, (BOX_F[None] + np.arange(len(at))[:, None, None] * 8).reshape(-1, 4))


def strip(mat, a, b, width, lift=.06):
    """A flat line laid on a surface, through points a[k] -> b[k] (lists of points along each line)."""
    p = np.asarray(a, float), np.asarray(b, float)
    d = p[1] - p[0]
    s = np.column_stack([-d[:, 1], d[:, 0]])
    s = s / np.linalg.norm(s, axis=1)[:, None] * width / 2
    s = np.column_stack([s, np.zeros(len(s))])
    up = np.array([0, 0, lift])
    v = np.stack([p[0] - s + up, p[0] + s + up, p[1] + s + up, p[1] - s + up], 1)
    add(mat, v, np.arange(len(d) * 4).reshape(-1, 4))


def z(ring, height):
    """Flat ring -> ring at a height."""
    return np.column_stack([ring[:, 0], ring[:, 1], np.broadcast_to(height, len(ring))])


class Yard:
    """Rounded rectangle and all its parallels. Sampled so that point i of each one is on the same normal."""

    def __init__(self, hx, hy, r, step=.6, arc=28):
        cx, cy = hx - r, hy - r
        core, nor = [], []
        for (sx, sy), a0 in zip(((1, 1), (-1, 1), (-1, -1), (1, -1)), (0, 90, 180, 270)):
            t = np.radians(np.linspace(a0, a0 + 90, arc))
            core += [(sx * cx, sy * cy)] * arc
            nor += list(np.column_stack([np.cos(t), np.sin(t)]))
            nx, ny = ((-sx * cx, sy * cy), (-sx, sy))[0]
            nx, ny = (nx, ny) if a0 in (0, 180) else (sx * cx, -sy * cy)
            m = int(math.hypot(nx - sx * cx, ny - sy * cy) / step)
            f = np.arange(1, m) / m
            core += list(np.column_stack([sx * cx + (nx - sx * cx) * f, sy * cy + (ny - sy * cy) * f]))
            nor += [nor[-1]] * (m - 1)
        self.core, self.nor, self.r = np.array(core), np.array(nor), r

    def at(self, d, height=0.):
        return z(self.core + self.nor * (self.r + d), height)


def by_angle(ring, angles):
    """The points of a flat closed curve seen from the centre at the given angles."""
    a = np.unwrap(np.arctan2(ring[:, 1], ring[:, 0]))
    k = 1 if a[-1] > a[0] else -1
    a, ring = a[::k], ring[::k]
    o = np.concatenate([[a[-1] - 2 * np.pi], a, [a[0] + 2 * np.pi]])
    rr = np.hypot(ring[:, 0], ring[:, 1])
    rr = np.concatenate([[rr[-1]], rr, [rr[0]]])
    t = (np.asarray(angles) - o[0]) % (2 * np.pi) + o[0]
    r = np.interp(t, o, rr)
    return np.column_stack([r * np.cos(angles), r * np.sin(angles)])


# ---------------------------------------------------------------- stands
def stand(yard, d0, z0, rows, depth, rise, seat, stair, step, stairs, gap=1.0, write=None, letters=None, wide=.62, rise_seat=.38,
          people=None, levels=(0, 1), glow=None, keep=None, **more):
    """people: colour of the seats, to put a crowd on them; levels: place of its first and last row in the whole stand (0 to 1).
    Rows of seats on steps. stairs: places along the curve (0..1 of the points) kept free, as grey steps."""
    n = len(yard.core)
    ks = np.asarray(stairs)
    inside = np.ones(n, bool)  # keep: only these points of the curve, in a row: a stand that is open on one side
    if keep is not None:
        inside[:] = False
        inside[keep] = True
    seats = []
    for i in range(rows):
        d, h = d0 + i * depth, z0 + i * rise
        a, b = yard.at(d, h), yard.at(d + depth, h)
        front = yard.at(d, h - rise)
        loft(step, *((front, a, b) if keep is None else (front[keep], a[keep], b[keep])), closed=keep is None)
        mid = yard.at(d + depth * .55, h)
        nxt = np.roll(mid, -1, 0)
        length = np.linalg.norm(nxt - mid, axis=1)
        s = np.concatenate([[0], np.cumsum(length)])
        cuts = np.sort(s[ks])
        spots = []
        for c0, c1 in zip(cuts, np.append(cuts[1:], cuts[0] + s[-1])):
            m = int((c1 - c0 - gap) / wide)
            if write and (np.interp([c0 + 1, c1 % s[-1] - 1], s[:-1], yard.nor[:, 1]) > .999).all():
                continue  # the stand with the word has its own seats, in straight columns
            if m > 0:
                spots.append((c0 + c1) / 2 + (np.arange(m) - (m - 1) / 2) * wide)
        t = np.concatenate(spots) % s[-1]
        k = np.clip(np.searchsorted(s, t, "right") - 1, 0, n - 1)
        f = ((t - s[k]) / np.maximum(length[k], 1e-9))[:, None]
        p = mid[k] * (1 - f) + nxt[k] * f
        ok = inside[k] & inside[(k + 1) % n]
        p, k, f = p[ok], k[ok], f[ok]
        nor = yard.nor[k] * (1 - f) + yard.nor[(k + 1) % n] * f
        nor /= np.linalg.norm(nor, axis=1)[:, None]
        along = np.column_stack([-nor[:, 1], nor[:, 0]])
        lit = np.zeros(len(p), bool)
        if write:
            far = np.nonzero(yard.nor[:, 1] > .9999)[0]
            x0, x1 = sorted(yard.core[ks[yard.nor[ks, 1] > .9999], 0][[0, -1]]) if len(far) else (0, 0)
            cols = (np.arange(np.ceil(x0 / wide), np.floor(x1 / wide)) + .5) * wide
            q = np.column_stack([cols, np.full(len(cols), mid[far[0], 1]), np.full(len(cols), h)])
            on = write(q, wide, depth) > .47
            free = np.abs(cols[:, None] - yard.core[ks[yard.nor[ks, 1] > .9999], 0][None]).min(1) > (gap + wide) / 2
            q, on = q[on | free], on[on | free]  # letters go over the stairs
            p, lit = np.vstack([p, q]), np.concatenate([lit, on])
            along = np.vstack([along, np.tile([-1., 0], (len(q), 1))])
        size = np.array([wide * .78, depth * .56, rise * .6 + rise_seat])
        for m, w in ((seat, ~lit), (letters, lit)):
            if w.any():
                boxes(m, p[w], along[w], size * ([1, 1, .75] if people else [1, 1, 1]))
        seats.append((p, along, lit, np.full(len(p), i / max(rows - 1, 1))))
        ks = ks[inside[ks]]
        q, nk = yard.at(d + depth * .5, h - .02)[ks], yard.nor[ks]
        boxes(stair, q, np.column_stack([-nk[:, 1], nk[:, 0]]), (gap * .82, depth, .10))
        boxes(stair, yard.at(d + depth * .25, h - .02)[ks], np.column_stack([-nk[:, 1], nk[:, 0]]), (gap * .82, depth * .5, rise * .5))
    if people:
        p, along, lit, up = (np.concatenate(q) for q in zip(*seats))
        h = levels[0] + (levels[1] - levels[0]) * up
        nor = np.column_stack([along[:, 1], -along[:, 0]])
        if glow:
            more["light"] = glow(h, nor)
        crowd.crowd(p, np.column_stack([-along[:, 1], along[:, 0]]), wide, people, lit, h, POSE, size * [1, 1, .75], **more)


def words(text, bottom, height, near, wide, slope=1.1, middle=0., font=f"{HERE}/../BigShoulders.ttf"):
    """A word in white seats on the far stand (y > near), drawn from the outlines of the title font at weight 800.
    bottom: y of its foot; height: of the capitals, in metres of depth; wide: width of a seat. Every letter starts on
    a seat, so that its uprights are clean. The answer for a seat: how much of it the letter covers (0 to 1)."""
    from PIL import ImageDraw, ImageFont
    f = ImageFont.truetype(font, 600)
    f.set_variation_by_axes([800, 72])
    top, foot = f.getbbox("H")[1::2]
    seat = wide / (height * slope / (foot - top))  # a seat, in points of the drawing
    spots, pen = [], 0
    for ch, nxt in zip(text, text[1:] + " "):
        b = f.getbbox(ch)
        if ch != " ":
            spots.append((ch, pen + round(b[0] / seat), b))
        pen += round((f.getlength(ch + nxt) - f.getlength(nxt)) / seat)
    end = spots[-1][1] + round((b[2] - b[0]) / seat)
    pad = 40
    im = Image.new("L", (int(end * seat) + 2 * pad, foot - top + 2 * pad))
    for ch, col, b in spots:  # each letter: a whole number of seats, so that A and O stay even on both sides
        one = Image.new("L", (b[2] - b[0], foot - top + 2 * pad))
        ImageDraw.Draw(one).text((-b[0], pad - top), ch, 255, f)
        im.paste(one.resize((round(round(one.width / seat) * seat), one.height), Image.LANCZOS), (round(pad + col * seat), 0))
    area = (np.asarray(im) / 255.).cumsum(0).cumsum(1)
    first = round(middle / wide - end / 2)  # column of seats where the word starts

    def cover(p, w, d):
        def at(v, u):
            v, u = np.clip(v - 1, 0, im.height - 1.001), np.clip(u - 1, 0, im.width - 1.001)
            i, j = v.astype(int), u.astype(int)
            f, g = v - i, u - j
            return (area[i, j] * (1 - f) + area[i + 1, j] * f) * (1 - g) + (area[i, j + 1] * (1 - f) + area[i + 1, j + 1] * f) * g
        u0 = pad + (p[:, 0] / w - .5 - first) * seat
        k_ = (foot - top) / height
        v1 = pad + (bottom + height - (p[:, 1] - d / 2)) * k_
        u1, v0 = u0 + seat, v1 - d * k_
        s = at(v1, u1) - at(v0, u1) - at(v1, u0) + at(v0, u0)
        return np.where(p[:, 1] > near, s / (seat * d * k_), 0)

    cover.width, cover.near = end * wide, near
    return cover


# ---------------------------------------------------------------- materials
def lin(c):
    """#rrggbb -> light, as numbers."""
    v = np.array([int(c[i:i + 2], 16) for i in (1, 3, 5)]) / 255
    return np.where(v <= .04045, v / 12.92, ((v + .055) / 1.055) ** 2.4)


def paint(name, color, rough=.55, glow=None, power=0., metal=0., picture=None, spec=.35):
    """A material. glow + power: it gives light. picture: colours come from an image (glow too)."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*lin(color), 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["Specular IOR Level"].default_value = spec
    if glow:
        b.inputs["Emission Color"].default_value = (*lin(glow), 1)
        b.inputs["Emission Strength"].default_value = power
    if picture is not None:
        t = m.node_tree.nodes.new("ShaderNodeTexImage")
        t.image, t.interpolation = picture, "Cubic"
        if not power:
            m.node_tree.links.new(t.outputs[0], b.inputs["Base Color"])
        else:  # it shines: the picture is what one sees, the lamps add nearly nothing
            m.node_tree.links.new(t.outputs[0], b.inputs["Emission Color"])
            b.inputs["Emission Strength"].default_value = power
    MATS[name] = m
    return name


def picture(name, rgb):
    """Array (h, w, 3), light values, first line = far side -> Blender image."""
    h, w = rgb.shape[:2]
    im = bpy.data.images.new(name, w, h, float_buffer=True)
    im.colorspace_settings.name = "Linear Rec.709"
    im.pixels.foreach_set(np.dstack([rgb[::-1], np.ones((h, w))]).astype("float32").ravel())
    im.update()
    im.pack()
    return im


def carpet(mat, hx, hy, height, part=(1, 1)):
    """A flat rectangle that carries a picture. part: how much of the picture it shows, from its middle."""
    u, v = part[0] / 2, part[1] / 2
    me = bpy.data.meshes.new(mat)
    me.from_pydata([(-hx, -hy, height), (hx, -hy, height), (hx, hy, height), (-hx, hy, height)], [], [(0, 1, 2, 3)])
    me.uv_layers.new().data.foreach_set("uv", [.5 - u, .5 - v, .5 + u, .5 - v, .5 + u, .5 + v, .5 - u, .5 + v])
    me.materials.append(MATS[mat])
    o = bpy.data.objects.new(mat, me)
    bpy.context.scene.collection.objects.link(o)


# Colours of the floors as one sees them on the screen by day (court, around it): measured on round 4.
FLOORS = {"hard": ("#128ade", "#1266ae"), "clay": ("#bd5a2b", "#ab4c22"), "grass": ("#4a9430", "#357f24")}


def floor(surface, hx, hy, k, night, court=None, around=None, posts=True, gain=(1.0, 1.0)):
    """The whole floor of a court, painted as in round 4 (courts.py), laid at z = .05; gives the name of its material.
    surface: hard, clay or grass; hx, hy: half sizes of the floor; k: how many times bigger than a real court.
    court, around: colours seen by day. By day the sun lights it; at night it shines by itself, in soft pools of light.
    gain: to make it brighter or darker, by day and at night."""
    import courts
    court, around = court or FLOORS[surface][0], around or FLOORS[surface][1]
    c = courts.paint(surface, court, around).astype(float)
    c = np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
    y, x = np.mgrid[0:courts.NY, 0:courts.NX] / courts.PX
    x, y = x - courts.W, y - courts.H
    dark = .34 * np.exp(-((x - .16) / .20) ** 2) * (np.abs(y) < 6.4) if posts else 0 * x  # shade of the net
    if posts:  # and of the umpire's chair
        dark = np.maximum(dark, .45 * np.exp(-((x - .1) / .6) ** 2 - ((y - 7.5) / .6) ** 2))
    c *= 1 - dark[..., None]
    if night:
        pool = sum(np.exp(-((x - a) / 6.2) ** 2 - ((y - b) / 5.0) ** 2) for a in (-10.5, 0, 10.5) for b in (-3.6, 3.6))
        pool = np.clip(pool / np.percentile(pool, 97), 0, 1)
        white = np.clip((c.min(2) - .55) / .25, 0, 1)[..., None]  # the lines
        c = c * (.92 + .42 * pool)[..., None] * gain[1] * 1.08 + .006 * pool[..., None]
        c = c * (1 - white) + white * np.maximum(c, .98)
    else:
        c = c * gain[0]
    name = f"floor-{surface}"
    paint(name, "#05080c", .7, picture=picture(name, c[::-1]), power=1 if night else 0, spec=0 if night else .1)
    MATS[name].node_tree.nodes["Image Texture"].extension = "EXTEND"
    carpet(name, hx, hy, .05, (hx / k / courts.W, hy / k / courts.H))
    return name


def flush():
    for mat, parts in PILES.items():
        me = bpy.data.meshes.new(mat)
        vs, idx, tot, base = [], [], [], 0
        for v, f, _ in parts:
            vs.append(v)
            idx.append((f + base).ravel())
            tot.append(np.full(len(f), f.shape[1]))
            base += len(v)
        vs, idx, tot = np.concatenate(vs), np.concatenate(idx), np.concatenate(tot)
        me.vertices.add(len(vs))
        me.vertices.foreach_set("co", vs.astype("float32").ravel())
        me.loops.add(len(idx))
        me.loops.foreach_set("vertex_index", idx.astype("int32"))
        me.polygons.add(len(tot))
        me.polygons.foreach_set("loop_start", np.concatenate([[0], np.cumsum(tot)[:-1]]).astype("int32"))
        me.polygons.foreach_set("loop_total", tot.astype("int32"))
        me.materials.append(MATS[mat])
        me.update(calc_edges=True)
        if parts[0][2] is not None:
            c = np.concatenate([q[2] for q in parts])
            me.color_attributes.new("Color", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.column_stack([c, np.ones(len(c))]).astype("float32").ravel())
        if mat in ("roof", "panel"):
            me.shade_smooth()
        else:
            me.shade_flat()
        o = bpy.data.objects.new(mat, me)
        bpy.context.scene.collection.objects.link(o)
        print(f"  {mat}: {len(tot)} faces")
    PILES.clear()


# ---------------------------------------------------------------- light, camera, picture
def start(night):
    global NIGHT
    bpy.ops.wm.read_factory_settings(use_empty=True)
    PILES.clear(), MATS.clear()
    NIGHT = night


def sun(power, color, at, soft):
    d = bpy.data.lights.new("sun", "SUN")
    d.energy, d.color, d.angle = power, color, math.radians(soft)
    o = bpy.data.objects.new("sun", d)
    o.matrix_world = Vector(at).to_track_quat("Z", "Y").to_matrix().to_4x4()
    bpy.context.scene.collection.objects.link(o)


def panel(power, color, at, size, spread=180):
    """A flat lamp that looks down and that the camera does not see."""
    d = bpy.data.lights.new("panel", "AREA")
    d.shape, d.size, d.size_y = "RECTANGLE", *size
    d.energy, d.color, d.spread = power, color, math.radians(spread)
    o = bpy.data.objects.new("panel", d)
    o.location = at
    o.visible_camera = False
    bpy.context.scene.collection.objects.link(o)


def sky(top, side, low, power):
    """Three colours: overhead, horizon, under the ground."""
    w = bpy.data.worlds.new("sky")
    w.use_nodes = True
    nt = w.node_tree
    bg = nt.nodes["Background"]
    co, sep, ramp = (nt.nodes.new(k) for k in ("ShaderNodeTexCoord", "ShaderNodeSeparateXYZ", "ShaderNodeValToRGB"))
    mapr = nt.nodes.new("ShaderNodeMapRange")
    mapr.inputs[1].default_value = -1
    nt.links.new(co.outputs["Generated"], sep.inputs[0])
    nt.links.new(sep.outputs[2], mapr.inputs[0])
    nt.links.new(mapr.outputs[0], ramp.inputs[0])
    nt.links.new(ramp.outputs[0], bg.inputs[0])
    e = ramp.color_ramp.elements
    e[0].position, e[0].color = .44, (*lin(low), 1)
    e[1].position, e[1].color = 1, (*lin(top), 1)
    m = e.new(.54)
    m.color = (*lin(side), 1)
    bg.inputs[1].default_value = power
    bpy.context.scene.world = w


def shoot(name, width, height, scale, middle, samples, feet=()):
    """scale: points per metre at this width; middle: where the origin falls (points from top left)."""
    s = bpy.context.scene
    t, e = math.radians(TURN), math.radians(TILT)
    back = Vector((-math.sin(t) * math.cos(e), -math.cos(t) * math.cos(e), math.sin(e)))
    cam = bpy.data.cameras.new("cam")
    cam.type, cam.ortho_scale, cam.clip_end = "ORTHO", width / scale, 3000
    cam.shift_x, cam.shift_y = (width / 2 - middle[0]) / width, (middle[1] - height / 2) / width
    ob = bpy.data.objects.new("cam", cam)
    ob.matrix_world = Matrix.Translation(back * 900) @ back.to_track_quat("Z", "Y").to_matrix().to_4x4()
    s.collection.objects.link(ob)
    s.camera = ob
    s.render.resolution_x, s.render.resolution_y = width, height
    s.render.engine = "CYCLES"
    p = bpy.context.preferences.addons["cycles"].preferences
    p.compute_device_type = "METAL"
    p.get_devices()
    for d in p.devices:
        d.use = d.type == "METAL"
    c = s.cycles
    c.device, c.samples, c.use_denoising, c.denoiser = "GPU", samples, True, "OPENIMAGEDENOISE"
    c.use_adaptive_sampling, c.adaptive_threshold = True, .01
    c.max_bounces, c.diffuse_bounces, c.glossy_bounces, c.sample_clamp_indirect = 6, 4, 3, 5
    c.filter_width = 1.3
    s.render.film_transparent = True
    s.render.image_settings.file_format, s.render.image_settings.color_mode = "OPEN_EXR", "RGBA"
    s.render.image_settings.color_depth = "32"
    if POSE == "map":
        return crowd.map_pass(f"{HERE}/work/{name}.webp", f"{HERE}/work/{name}.json")
    s.render.filepath = f"{HERE}/work/{name}.exr"
    t0 = time.time()
    bpy.ops.render.render(write_still=True)
    print(f"  {name} rendered in {time.time() - t0:.0f} s", flush=True)
    finish(name, shadow(feet, width, height, scale, middle), **BLOOM)


def shadow(feet, width, height, scale, middle):
    """Contact shadow: each flat shape (ring on the ground, blur in metres, strength) seen by the camera, blurred."""
    from PIL import ImageDraw
    t, e = math.radians(TURN), math.radians(TILT)
    out = np.ones((height, width))
    fy, fx = np.fft.fftfreq(height)[:, None], np.fft.rfftfreq(width)[None]
    for rings, blur, power in feet:
        im = Image.new("L", (width, height))
        for ring in rings:
            x, y = ring[:, 0], ring[:, 1]
            u = middle[0] + scale * (x * math.cos(t) - y * math.sin(t))
            v = middle[1] - scale * (x * math.sin(t) + y * math.cos(t)) * math.sin(e)
            ImageDraw.Draw(im).polygon(list(zip(u, v)), 255)
        a = np.fft.irfft2(np.fft.rfft2(np.asarray(im) / 255.) * np.exp(-2 * (np.pi * blur * scale) ** 2 * (fx ** 2 + fy ** 2)), s=(height, width))
        out *= 1 - power * np.clip(a, 0, 1)
    return 1 - out


BLOOM = dict(start=.85, tight=.16, wide=.06)


def finish(name, dark, start=.85, tight=.16, wide=.06):
    """Light values -> picture: a small glow round what is brighter than white, then the plain sRGB curve ("Standard")."""
    im = bpy.data.images.load(f"{HERE}/work/{name}.exr", check_existing=False)
    im.colorspace_settings.name = "Linear Rec.709"
    w, h = im.size
    px = np.empty(w * h * 4, "float32")
    im.pixels.foreach_get(px)
    px = px.reshape(h, w, 4)[::-1].astype(float)
    bpy.data.images.remove(im)
    c, a = np.maximum(px[..., :3], 0), np.clip(px[..., 3], 0, 1)
    top = c.max(2)
    hot = np.minimum(c, 4) * (np.clip(top - start, 0, 3) / np.maximum(top, 1e-6))[..., None]
    fy, fx = np.fft.fftfreq(h)[:, None], np.fft.rfftfreq(w)[None]
    glow = np.zeros_like(c)
    F = np.fft.rfft2(hot, axes=(0, 1))
    for power, r in ((tight, 3.2), (tight * .8, 9), (wide, 30)):
        r = r * w / 1500
        glow += power * np.fft.irfft2(F * np.exp(-2 * (np.pi * r) ** 2 * (fx ** 2 + fy ** 2))[..., None], s=(h, w), axes=(0, 1))
    glow = np.maximum(glow, 0)
    a2 = 1 - (1 - a) * (1 - np.clip(glow.max(2), 0, 1))
    under = (1 - a2) * dark  # the shadow, behind everything
    c = c + under[..., None] * lin("#0a0d14")
    a2 = a2 + under
    c = (c + glow) / np.maximum(a2, 1e-6)[..., None]
    c = np.clip(c, 0, 1)
    c = np.where(c <= .0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - .055)
    Image.fromarray((np.dstack([c, a2]) * 255 + .5).astype("uint8"), "RGBA").save(f"{HERE}/work/{name}.png")
