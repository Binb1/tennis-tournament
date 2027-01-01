"""The stadiums in high quality. python hd.py folder script.py arguments...: runs the script of a stadium unchanged, with finer
courts (hdcourt.py), people (hdcrowd.py), materials, seams and picture put in the place of the old ones.
PART="x y w h" (numbers for a picture 1600 wide): only this piece, for tests."""
import inspect
import os
import runpy
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
FOLDER = os.path.join(HERE, sys.argv[1])
sys.path[:0] = [FOLDER, HERE]
import bpy
import numpy as np
from mathutils import Vector

import courts
import crowd
import hdcourt
import hdcrowd
import kit

NOISE = float(os.environ.get("NOISE", ".006"))
PART = [float(v) for v in os.environ.get("PART", "").split()]
SURFACE = []  # of the court


# ---------------------------------------------------------------- nodes
def add(t, kind, out=None, **values):
    n = t.nodes.new("ShaderNode" + kind)
    for k, v in values.items():
        if k.startswith("_"):
            setattr(n, k[1:], v)
        else:
            n.inputs[k].default_value = v
    return n


def place(t):
    return add(t, "NewGeometry").outputs["Position"]


def noise(t, scale, stretch=(1, 1, 1), detail=2., rough=.5):
    """Smooth noise in metres of the world: 0 to 1, `scale` bumps a metre."""
    v = add(t, "VectorMath", _operation="MULTIPLY")
    t.links.new(place(t), v.inputs[0])
    v.inputs[1].default_value = [scale * s for s in stretch]
    n = add(t, "TexNoise", Scale=1., Detail=detail, Roughness=rough)
    t.links.new(v.outputs[0], n.inputs["Vector"])
    return n.outputs["Fac"]


def span(t, value, a, b, c, d):
    m = add(t, "MapRange")
    t.links.new(value, m.inputs[0])
    for i, v in zip((1, 2, 3, 4), (a, b, c, d)):
        m.inputs[i].default_value = v
    return m.outputs[0]


def times(t, a, b):
    m = add(t, "Math", _operation="MULTIPLY")
    t.links.new(a, m.inputs[0]), t.links.new(b, m.inputs[1])
    return m.outputs[0]


def tint(t, socket, factor):
    """Multiplies the colour of a socket (a value or a link) by a number."""
    m = add(t, "VectorMath", _operation="SCALE")
    if socket.is_linked:
        t.links.new(socket.links[0].from_socket, m.inputs[0])
    else:
        m.inputs[0].default_value = list(socket.default_value)[:3]
    t.links.new(factor, m.inputs["Scale"])
    t.links.new(m.outputs[0], socket)


# ---------------------------------------------------------------- materials
SMOOTH = ("roof", "panel", "cloth", "ivy", "crowd", "steel", "mesh", "floor", "glowband", "window", "glass", "blue", "flood", "lamp", "seam", "rib", "fold")
WALLS = ("roof", "panel", "slate", "strip", "tech", "lip", "edge", "deck", "concrete", "plinth", "wall", "steelwall", "cloth", "floor2", "court wall", "band",
         "parapet", "louvre", "rim", "carriage", "awning", "slab", "under", "dark")


def dress(m):
    """More in a flat colour when one looks close: soft clouds, fine grain, water marks, edges that catch the light."""
    t = m.node_tree
    b = t.nodes.get("Principled BSDF") if t else None
    if b is None:
        return
    name = m.name.split(".")[0]  # a colour that was painted twice is called window.001
    if name.startswith("floor-") or name == "floor":
        return floor(m, t, b)
    if name == "mesh":  # the net of the court: its threads
        q = add(t, "SeparateXYZ")
        t.links.new(place(t), q.inputs[0])
        part = []
        for out in (q.outputs[1], q.outputs[2]):
            f = add(t, "Math", _operation="PINGPONG")
            t.links.new(out, f.inputs[0])
            f.inputs[1].default_value = .10
            part.append(span(t, f.outputs[0], .022, .045, .88, .30))
        most = add(t, "Math", _operation="MAXIMUM")
        t.links.new(part[0], most.inputs[0]), t.links.new(part[1], most.inputs[1])
        t.links.new(most.outputs[0], b.inputs["Alpha"])
        return
    if name in ("bench", "tape", "chair") and kit.NIGHT and "floor" not in name:  # white things under the lamps keep their shape
        c = b.inputs["Base Color"]
        if name != "chair":
            c.default_value = [v * (.50 if name == "bench" else .62) for v in c.default_value[:3]] + [1]
            b.inputs["Emission Strength"].default_value *= .55
    if name in ("window", "glassy") and b.inputs["Emission Strength"].default_value:
        rooms(t, b)
        b.inputs["Specular IOR Level"].default_value, b.inputs["Roughness"].default_value = .5, .12
        return
    if any(name == w or name.startswith(w + " ") for w in WALLS) and not b.inputs["Base Color"].is_linked:
        k = .5 if name in ("dark", "under") else 1.
        cloud = span(t, noise(t, .09), .3, .7, 1 - .07 * k, 1 + .07 * k)
        fine = span(t, noise(t, 1.7, (1, 1, .25), 4., .6), .3, .7, 1 - .045 * k, 1 + .045 * k)
        tint(t, b.inputs["Base Color"], times(t, cloud, fine))
        r = b.inputs["Roughness"].default_value
        t.links.new(span(t, noise(t, .6, detail=4.), .3, .7, max(r - .14, .2), min(r + .1, 1)), b.inputs["Roughness"])
    if not name.startswith(SMOOTH) and not b.inputs["Normal"].is_linked:
        v = add(t, "Bevel", _samples=6, Radius=.055)
        t.links.new(v.outputs[0], b.inputs["Normal"])


def rooms(t, b):
    """Behind the glass: rooms 3 m wide and one floor high, one brighter than the next, a row of lamps under the ceiling,
    people and furniture as soft dark shapes at the foot. Places come from the attribute made in `facade`."""
    def maths(op, x, y=None, **more):
        n = add(t, "Math", _operation=op, **more)
        for i, v in enumerate((x, y)):
            if v is not None and not isinstance(v, (int, float)):
                t.links.new(v, n.inputs[i])
            elif v is not None:
                n.inputs[i].default_value = v
        return n.outputs[0]

    def lot(*parts):
        c = add(t, "CombineXYZ")
        for i, v in enumerate(parts):
            t.links.new(v, c.inputs[i])
        n = add(t, "TexWhiteNoise")
        t.links.new(c.outputs[0], n.inputs["Vector"])
        return n.outputs["Value"]

    a = add(t, "Attribute", _attribute_name="room")
    q = add(t, "SeparateXYZ")
    t.links.new(a.outputs["Vector"], q.inputs[0])
    u, v, level = q.outputs  # metres along the wall, height in floors, number of the lowest floor
    level = maths("ADD", level, maths("FLOOR", v))
    v = maths("FRACT", v)
    light = span(t, lot(maths("FLOOR", maths("DIVIDE", u, 3.1)), level), 0, 1, .74, 1.20)
    light = times(t, light, span(t, lot(maths("FLOOR", maths("DIVIDE", u, .78)), level), 0, 1, .93, 1.05))  # blinds, frames
    light = times(t, light, span(t, v, 0, 1, .84, 1.10))  # the ceiling is lit
    for wide, shift, dark, some in ((.74, 0., .74, .42), (.93, .37, .66, .62)):  # people: two rows, a body and a round head
        cell = maths("ADD", maths("DIVIDE", u, wide), shift)
        who = maths("FLOOR", cell)
        here, tall = lot(who, level, add(t, "Value").outputs[0]), lot(level, who, add(t, "Value").outputs[0])
        x = maths("MULTIPLY", maths("SUBTRACT", maths("FRACT", cell), .5), wide)
        h = span(t, tall, 0, 1, .46, .60)  # of the head, in floors of 2.6 m
        y = maths("MULTIPLY", maths("SUBTRACT", v, h), 2.6)
        head = maths("SUBTRACT", maths("SQRT", maths("ADD", maths("POWER", x, 2), maths("POWER", y, 2))), .13)
        body = maths("SUBTRACT", maths("SQRT", maths("ADD", maths("POWER", x, 2), maths("POWER", maths("MULTIPLY", maths("MAXIMUM", maths("ADD", y, .40), 0), .9), 2))), .245)
        near = maths("ADD", maths("MINIMUM", head, body), maths("MULTIPLY", maths("GREATER_THAN", here, some), 9))
        light = times(t, light, span(t, near, -.02, .04, dark, 1.))
    d = maths("SUBTRACT", maths("FRACT", maths("DIVIDE", u, 1.55)), .5)
    far = maths("ADD", maths("POWER", maths("MULTIPLY", d, 1.55), 2), maths("POWER", maths("MULTIPLY", maths("SUBTRACT", v, .84), 2.4), 2))
    light = maths("ADD", light, span(t, far, .004, .035, .42, 0))
    tint(t, b.inputs["Emission Color"], light)


def facade(me):
    """For each corner of each window: metres along the wall, height in its floor, number of the floor."""
    n = len(me.loops)
    v, p, start = np.empty(n, "int32"), np.empty(len(me.vertices) * 3, "float32"), np.empty(len(me.polygons), "int32")
    me.loops.foreach_get("vertex_index", v), me.vertices.foreach_get("co", p), me.polygons.foreach_get("loop_start", start)
    p = p.reshape(-1, 3)[v]
    low, high = (np.repeat(f.reduceat(p[:, 2], start), np.diff(np.append(start, n))) for f in (np.minimum, np.maximum))
    floors = np.maximum(np.round((high - low) / 2.7), 1)
    a = np.arctan2(p[:, 1], p[:, 0])
    a = np.where(a < -2.6, a + 2 * np.pi, a)
    a0 = np.repeat(a[start], np.diff(np.append(start, n)))  # one window never jumps from one end of the circle to the other
    a = (a0 + (a - a0 + np.pi) % (2 * np.pi) - np.pi) * 55
    k = (p[:, 2] - low) / np.maximum(high - low, .01) * floors
    me.attributes.new("room", "FLOAT_VECTOR", "CORNER").data.foreach_set("vector", np.column_stack([a, k, np.round(low)]).astype("float32").ravel())


GLOSS = {"hard": (.24, .34), "grass": (.10, .55), "clay": (.0, .9)}  # of the floor: how much it shines, how rough


def floor(m, t, b):
    """The court shines by itself at night (its picture). On top of it: the shade of what stands on it, and the satin reflection of the lamps."""
    shine, rough = GLOSS[SURFACE[-1]]
    b.inputs["Specular IOR Level"].default_value = shine
    if b.inputs["Emission Color"].is_linked:  # the shine keeps the colour of the paint
        pale = add(t, "Mix", _data_type="RGBA", _blend_type="MIX")
        pale.inputs[0].default_value = .10
        v = add(t, "VectorMath", _operation="SCALE")
        t.links.new(b.inputs["Emission Color"].links[0].from_socket, v.inputs[0])
        v.inputs["Scale"].default_value = 1.5
        t.links.new(v.outputs[0], pale.inputs[6])
        pale.inputs[7].default_value = (1, 1, 1, 1)
        t.links.new(pale.outputs[2], b.inputs["Specular Tint"])
    t.links.new(span(t, noise(t, 9., detail=4., rough=.7), .3, .7, rough - .05, rough + .09), b.inputs["Roughness"])
    if b.inputs["Emission Strength"].default_value and b.inputs["Emission Color"].is_linked:
        near = add(t, "AmbientOcclusion", _samples=12, Distance=2.6)
        tint(t, b.inputs["Emission Color"], span(t, near.outputs["AO"], .30, .92, .42, 1.))
    m["floor"] = True


def satin(night):
    """Six lamps that only the floor sees, and only as a reflection: each one makes a soft pool of light on the court."""
    shine = GLOSS[SURFACE[-1]][0]
    floors = [o for o in bpy.data.objects if o.type == "MESH" and o.data.materials and o.data.materials[0].get("floor")]
    if not shine or not floors or not night:
        return
    only = bpy.data.collections.new("only the floor")
    for o in floors:
        only.objects.link(o)
    hx, hy = (max(abs(v.co[i]) for v in floors[0].data.vertices) for i in (0, 1))
    t, e, high = np.radians(kit.TURN), np.radians(kit.TILT), 15.
    go = np.array([np.sin(t), np.cos(t)]) * high / np.tan(e)  # from a point of the floor to the lamp that it mirrors to the camera
    for fx in (-.58, 0, .58):
        for fy in (-.45, .5):
            d = bpy.data.lights.new("satin", "AREA")
            d.shape, d.size, d.size_y, d.energy = "ELLIPSE", 5.5, 2.6, SATIN
            d.color = (.86, .94, 1)
            o = bpy.data.objects.new("satin", d)
            o.location = (fx * hx + go[0], fy * hy + go[1], high)
            o.visible_camera = o.visible_diffuse = o.visible_transmission = o.visible_shadow = False
            o.light_linking.receiver_collection = only
            bpy.context.scene.collection.objects.link(o)


SATIN = float(os.environ.get("SATIN", "900"))


# ---------------------------------------------------------------- shapes
old_strip, old_flush, old_words, old_paint = kit.strip, kit.flush, kit.words, kit.paint


def strip(mat, a, b, width, lift=.06):
    """A seam of a roof: the dark line gets a bright edge on the side of the light, and between two seams run hairlines."""
    old_strip(mat, a, b, width, lift)
    a, b = np.asarray(a, float), np.asarray(b, float)
    if mat not in ("seam", "lipseam", "ridge") or len(a) < 2:
        return
    d = (b - a)[:, :2]
    n = np.linalg.norm(d, axis=1)
    s = np.column_stack([-d[:, 1], d[:, 0]]) / np.maximum(n, 1e-9)[:, None]
    s *= np.sign(s @ [-.62, -.78] + 1e-9)[:, None]  # towards the light
    s = np.column_stack([s, 0 * n]) * (width * .5 + .035)
    old_strip("seamlight", a - s, b - s, .07, lift * .9)
    if mat != "seam":
        return
    A, B = [], []
    for k in range(len(a) - 1):  # neighbours: about parallel, one beside the other, not one behind the other
        if n[k] < 1 or n[k + 1] < 1 or d[k] @ d[k + 1] < .96 * n[k] * n[k + 1]:
            continue
        gap = a[k + 1] - a[k]
        across, along = abs(gap[:2] @ [-d[k, 1], d[k, 0]]) / n[k], abs(gap[:2] @ d[k]) / n[k]
        if not .9 < across < 12 or along > 4 * across or n[k] < 1.2 * across:
            continue
        m = max(2, round(across / 1.15))
        for f in np.arange(1, m) / m:
            A.append(a[k] + gap * f), B.append(b[k] + (b[k + 1] - b[k]) * f)
    if A:
        old_strip("hairline", A, B, .05, max(lift * .6, .16))


def paint(name, *args, **more):
    return old_paint(name, *args, **more)


def words(text, bottom, height, near, wide, *args, **more):
    cover = old_words(text, bottom, height, near, wide, *args, **more)

    v = dict(zip(cover.__code__.co_freevars, (q.cell_contents for q in cover.__closure__)))
    high = (v["foot"] - v["top"]) / height  # points of the picture in a metre
    image = np.diff(np.diff(v["area"], axis=0, prepend=0), axis=1, prepend=0)
    t, e = np.radians(kit.TURN), np.radians(kit.TILT)
    hdcrowd.WORD.append(dict(image=image, ax=v["seat"] / wide, bx=v["pad"] - v["first"] * v["seat"], ay=-high, by=v["pad"] + (bottom + height) * high,
                             eye=np.array([-np.sin(t) * np.cos(e), -np.cos(t) * np.cos(e), np.sin(e)])))

    def seen(p, w, d):
        """Every seat that a letter touches: the letter itself is drawn finer than the seats, on the crowd."""
        return (cover(p, w, d) > .01) * 1.
    seen.__dict__.update(cover.__dict__)
    return seen


def flush():
    night = kit.NIGHT
    for name, color, see in (("seamlight", "#ffffff", .34 if night else .5), ("hairline", "#26304a" if night else "#55606e", .30)):
        if name in kit.PILES:
            old_paint(name, color, .7, spec=0)
            kit.MATS[name].node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = see
    if hdcrowd.WORD:
        kit.PILES.pop("letters", None)  # the crowd itself carries the word
    old_flush()
    if getattr(kit, "POSE", "") == "map" or "map" in sys.argv:
        return
    for o in bpy.data.objects:
        if o.type == "MESH" and o.data.materials and o.data.materials[0].name.split(".")[0] in ("window", "glassy"):
            facade(o.data)
    for m in list(bpy.data.materials):
        dress(m)
    satin(night)


def settings(s):
    c = s.cycles
    c.use_denoising = False
    c.adaptive_threshold, c.adaptive_min_samples = NOISE, 48
    c.filter_width = 1.25
    c.sample_clamp_indirect = 3
    c.transparent_max_bounces = 12
    if PART:
        k = s.render.resolution_x / 1600
        x, y, w, h = [v * k for v in PART]
        W, H = s.render.resolution_x, s.render.resolution_y
        s.render.use_border, s.render.use_crop_to_border = True, False
        s.render.border_min_x, s.render.border_max_x, s.render.border_min_y, s.render.border_max_y = x / W, (x + w) / W, 1 - (y + h) / H, 1 - y / H


def shadow(feet, width, height, scale, middle):
    """The shadow under the building with room round the picture (it came back at the other side), and nothing left of it at the edge."""
    p = round(width * .15)
    dark = old_shadow(feet, width + 2 * p, height + 2 * p, scale, (middle[0] + p, middle[1] + p))[p:-p, p:-p]
    y, x = np.mgrid[:height, :width]
    near = np.clip(np.minimum(np.minimum(x, width - 1 - x), np.minimum(y, height - 1 - y)) / (width * .035), 0, 1)
    return dark * near * near * (3 - 2 * near)


kit.strip, kit.flush, kit.words, kit.paint = strip, flush, words, paint
old_shadow, kit.shadow = kit.shadow, shadow
hdcrowd.FAMILIES = crowd.FAMILIES


def people(*args, **more):
    hdcrowd.SKIN = crowd.SKIN
    hdcrowd.GLOW = .64 if "day" in sys.argv else .40  # by day the letters need more of it to be white
    return hdcrowd.crowd(*args, **more)


crowd.crowd = people
old_map = crowd.map_pass
hdcrowd.HEADS = crowd.HEADS


def court(surface, a, b, small=False):
    SURFACE.append(surface)
    return hdcourt.paint(courts, surface, a, b, small)


courts.paint = court
kit.hd_settings = settings
exec(inspect.getsource(kit.shoot).replace("    bpy.ops.render.render(", "    hd_settings(s)\n    bpy.ops.render.render("), kit.__dict__)
os.makedirs(f"{FOLDER}/work", exist_ok=True)
if __name__ == "__main__":
    sys.argv = sys.argv[2:]
    runpy.run_path(f"{FOLDER}/{sys.argv[0]}", run_name="__main__")
