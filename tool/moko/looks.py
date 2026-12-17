"""Renders the three Moko directions as stills, the first and last stage each, for the pick.

Run: bpy-venv/bin/python tool/moko/looks.py -- <out dir> [golem|stag|panther ...] [--quick]
Everything is built from code: no hand modelling, no downloaded assets.
"""
import math
import random
import sys

import bpy
from mathutils import Euler, Vector

ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = ARGS[0] if ARGS else '/tmp/moko'
QUICK = '--quick' in ARGS
WHICH = [a for a in ARGS[1:] if not a.startswith('--')] or ['golem', 'stag', 'panther', 'cub']
ORANGE = (1.0, 0.33, 0.06, 1)


# ---------------------------------------------------------------- scene


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = 'CYCLES'
    s.cycles.device = 'CPU'
    s.cycles.samples = 16 if QUICK else 96
    s.cycles.use_denoising = True
    s.render.resolution_x = 600
    s.render.resolution_y = 720
    s.render.film_transparent = False
    s.view_settings.view_transform = 'AgX'
    s.view_settings.look = 'AgX - Punchy'
    world = bpy.data.worlds.new('w')
    world.use_nodes = True
    world.node_tree.nodes['Background'].inputs['Color'].default_value = (0.004, 0.004, 0.005, 1)
    s.world = world
    return s


def material(name, base, rough=0.5, metal=0.0, emit=None, strength=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes['Principled BSDF']
    p.inputs['Base Color'].default_value = base
    p.inputs['Roughness'].default_value = rough
    p.inputs['Metallic'].default_value = metal
    if emit:
        p.inputs['Emission Color'].default_value = emit
        p.inputs['Emission Strength'].default_value = strength
    return m


def bounds():
    lo = Vector((1e9, 1e9, 1e9))
    hi = -lo
    for o in bpy.context.scene.objects:
        if o.type != 'MESH':
            continue
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            lo = Vector(map(min, lo, w))
            hi = Vector(map(max, hi, w))
    return lo, hi


def studio(side=0.62, rim=ORANGE, fill_frame=0.78, box=None):
    """A black floor, a soft key, a cool fill and a coloured rim, and a camera framing the
    creature so each one fills the picture the same way."""
    lo, hi = box or bounds()
    centre = (lo + hi) / 2
    target = (centre.x, centre.y, centre.z * 0.95)
    size = max(hi.z, (hi.x - lo.x) * 0.72)
    distance = size / fill_frame * 1.75
    height = centre.z * 0.75 + size * 0.18
    bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, 0))
    floor = bpy.context.object
    floor.data.materials.append(material('floor', (0.006, 0.006, 0.007, 1), rough=0.55))

    def area(name, loc, energy, color, size):
        bpy.ops.object.light_add(type='AREA', location=loc)
        light = bpy.context.object
        light.data.energy = energy
        light.data.color = color[:3]
        light.data.size = size
        aim(light, target)
        return light

    t = Vector(target)
    area('key', t + Vector((-2.5, -3.5, 3.5)) * (size / 2), 260 * size, (1.0, 0.96, 0.92), size * 0.8)
    area('top', t + Vector((0.3, 0.0, 3.0)) * (size / 2), 120 * size, (0.9, 0.92, 1.0), size)
    area('fill', t + Vector((4.0, -2.0, 0.5)) * (size / 2), 50 * size, (0.7, 0.8, 1.0), size)
    area('rim', t + Vector((-1.2, 4.0, 3.2)) * (size / 2), 700 * size, rim, size * 0.5)
    area('rim2', t + Vector((2.5, 3.5, 1.2)) * (size / 2), 260 * size, (0.85, 0.9, 1.0), size * 0.5)
    a = math.radians(-90 + 90 * side)
    bpy.ops.object.camera_add(
        location=(target[0] + distance * math.cos(a), target[1] + distance * math.sin(a), height))
    cam = bpy.context.object
    cam.data.lens = 50
    aim(cam, target)
    bpy.context.scene.camera = cam


def aim(obj, target):
    d = Vector(target) - obj.location
    obj.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()


def flat(obj):
    for p in obj.data.polygons:
        p.use_smooth = False


def smooth(obj):
    for p in obj.data.polygons:
        p.use_smooth = True


def rock(loc, size, rot=(0, 0, 0), subdiv=1, jitter=0.12, seed=0):
    """A faceted chunk: a jittered icosphere."""
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdiv, radius=1, location=loc)
    o = bpy.context.object
    rnd = random.Random(seed)
    for v in o.data.vertices:
        v.co *= 1 + rnd.uniform(-jitter, jitter)
    o.scale = size
    o.rotation_euler = Euler(rot)
    flat(o)
    return o


def cone(loc, r, depth, rot, verts=5):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=0, depth=depth,
                                    location=loc, rotation=rot)
    o = bpy.context.object
    flat(o)
    return o


def limb(a, b, r, verts=8):
    """A tapered cylinder from point a to point b."""
    a, b = Vector(a), Vector(b)
    d = b - a
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r * 0.72, depth=d.length,
                                    location=(a + b) / 2)
    o = bpy.context.object
    o.rotation_euler = d.to_track_quat('Z', 'Y').to_euler()
    return o


def meta(elements, resolution=0.03, name='meta', threshold=0.6):
    """Blended organic shapes, turned into a mesh. Each element is (kind, co, size, rot)."""
    mb = bpy.data.metaballs.new(name)
    mb.resolution = resolution
    mb.render_resolution = resolution
    mb.threshold = threshold
    obj = bpy.data.objects.new(name, mb)
    bpy.context.collection.objects.link(obj)
    for kind, co, size, rot in elements:
        e = mb.elements.new()
        e.co = co
        e.rotation = Euler(rot).to_quaternion()
        if kind == 'ball':
            e.type = 'BALL'
            e.radius = size
        elif kind == 'capsule':
            e.type = 'CAPSULE'
            e.radius = size[1]
            e.size_x = size[0]
        else:
            e.type = 'ELLIPSOID'
            e.radius = 1
            e.size_x, e.size_y, e.size_z = size
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.convert(target='MESH')
    return bpy.context.object


def join(objs, name):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.object
    o.name = name
    return o


def give(obj, mat):
    obj.data.materials.clear()
    obj.data.materials.append(mat)


def render(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------- materials


def ember_stone(glow):
    """Dark basalt whose cracks burn: a Voronoi edge mask drives the emission."""
    m = material('ember', (0.035, 0.03, 0.028, 1), rough=0.72)
    n = m.node_tree.nodes
    l = m.node_tree.links
    p = n['Principled BSDF']
    coord = n.new('ShaderNodeTexCoord')
    vor = n.new('ShaderNodeTexVoronoi')
    vor.feature = 'DISTANCE_TO_EDGE'
    vor.inputs['Scale'].default_value = 1.7
    noise = n.new('ShaderNodeTexNoise')
    noise.inputs['Scale'].default_value = 2.5
    mix = n.new('ShaderNodeVectorMath')
    mix.operation = 'MULTIPLY_ADD'
    mix.inputs[1].default_value = (0.35, 0.35, 0.35)
    l.new(noise.outputs['Color'], mix.inputs[0])
    l.new(coord.outputs['Object'], mix.inputs[2])
    l.new(mix.outputs[0], vor.inputs['Vector'])
    ramp = n.new('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = (1, 1, 1, 1)
    ramp.color_ramp.elements[1].position = 0.006 + 0.016 * glow
    ramp.color_ramp.elements[1].color = (0, 0, 0, 1)
    l.new(vor.outputs['Distance'], ramp.inputs['Fac'])
    strength = n.new('ShaderNodeMath')
    strength.operation = 'MULTIPLY'
    strength.inputs[1].default_value = 1.2 + 22 * glow
    l.new(ramp.outputs['Color'], strength.inputs[0])
    p.inputs['Emission Color'].default_value = ORANGE
    l.new(strength.outputs[0], p.inputs['Emission Strength'])
    return m


def banded(base, bands, rough=0.38, metal=0.35, width=0.018, strength=9.0, axis='Z', below=None):
    """A sleek surface with thin glowing lines at the given heights (object space)."""
    m = material('banded', base, rough=rough, metal=metal)
    n = m.node_tree.nodes
    l = m.node_tree.links
    p = n['Principled BSDF']
    coord = n.new('ShaderNodeTexCoord')
    sep = n.new('ShaderNodeSeparateXYZ')
    l.new(coord.outputs['Object'], sep.inputs[0])
    total = None
    for h in bands:
        sub = n.new('ShaderNodeMath')
        sub.operation = 'SUBTRACT'
        sub.inputs[1].default_value = h
        l.new(sep.outputs[axis], sub.inputs[0])
        ab = n.new('ShaderNodeMath')
        ab.operation = 'ABSOLUTE'
        l.new(sub.outputs[0], ab.inputs[0])
        lt = n.new('ShaderNodeMath')
        lt.operation = 'LESS_THAN'
        lt.inputs[1].default_value = width
        l.new(ab.outputs[0], lt.inputs[0])
        if below is not None and h != 0:
            low = n.new('ShaderNodeMath')
            low.operation = 'LESS_THAN'
            low.inputs[1].default_value = below
            l.new(sep.outputs['Z'], low.inputs[0])
            both = n.new('ShaderNodeMath')
            both.operation = 'MULTIPLY'
            l.new(lt.outputs[0], both.inputs[0])
            l.new(low.outputs[0], both.inputs[1])
            lt = both
        if total is None:
            total = lt
        else:
            mx = n.new('ShaderNodeMath')
            mx.operation = 'MAXIMUM'
            l.new(total.outputs[0], mx.inputs[0])
            l.new(lt.outputs[0], mx.inputs[1])
            total = mx
    mul = n.new('ShaderNodeMath')
    mul.operation = 'MULTIPLY'
    mul.inputs[1].default_value = strength
    l.new(total.outputs[0], mul.inputs[0])
    p.inputs['Emission Color'].default_value = ORANGE
    l.new(mul.outputs[0], p.inputs['Emission Strength'])
    return m


# ---------------------------------------------------------------- 1. ember golem


def golem(stage):
    """Upright and heavy. Stage 1 is a hunched, half-formed boulder; stage 4 a towering, plated
    titan with a crown of shards and burning seams."""
    big = stage == 4
    k = 1.55 if big else 1.0
    rnd = random.Random(stage)
    parts = []

    def r(loc, size, rot=(0, 0, 0), sub=1, j=0.14):
        parts.append(rock(tuple(c * k for c in loc), tuple(c * k for c in size), rot, sub, j,
                          rnd.randint(0, 999)))

    hunch = 0.0 if big else 0.35
    r((0, 0, 0.95), (0.42, 0.32, 0.3))                     # pelvis
    r((0.05 + hunch * 0.3, 0, 1.45 - hunch * 0.15), (0.62 if big else 0.5, 0.45, 0.48),
      (0, hunch * 0.5, 0), 2)                              # chest
    r((0.12 + hunch * 0.55, 0, 1.98 - hunch * 0.45), (0.2, 0.18, 0.19), (0, 0.2, 0), 1, 0.08)  # head
    for side in (-1, 1):
        sh = (0.05 + hunch * 0.3, side * (0.62 if big else 0.5), 1.72 - hunch * 0.3)
        r(sh, (0.34 if big else 0.24, 0.3 if big else 0.22, 0.28 if big else 0.2))   # shoulder
        r((sh[0] + 0.05, sh[1] * 1.12, sh[2] - 0.45), (0.17, 0.16, 0.3), (0, 0.15, 0))  # upper arm
        r((sh[0] + 0.15, sh[1] * 1.15, sh[2] - 0.98), (0.16, 0.15, 0.3), (0, -0.1, 0))  # forearm
        r((sh[0] + 0.2, sh[1] * 1.15, sh[2] - 1.28), (0.2, 0.18, 0.18), (0, 0, 0), 1)  # fist
        r((0.02, side * 0.24, 0.62), (0.18, 0.17, 0.3))     # thigh
        r((0.06, side * 0.26, 0.22), (0.17, 0.16, 0.24))    # shin
    body = join(parts, 'golem')
    give(body, ember_stone(1.0 if big else 0.15))
    extra = []
    if big:
        glow = material('shard', (0.05, 0.03, 0.02, 1), rough=0.25, metal=0.5, emit=ORANGE, strength=9)
        for i, (x, y, z, rx, ry) in enumerate([
                (0.2, 0.0, 2.32, 0.0, 0.25), (0.12, -0.13, 2.28, -0.45, 0.2),
                (0.12, 0.13, 2.28, 0.45, 0.2), (0.0, -0.95, 2.18, -0.6, -0.1),
                (0.0, 0.95, 2.18, 0.6, -0.1), (-0.12, -1.05, 2.0, -0.9, -0.2),
                (-0.12, 1.05, 2.0, 0.9, -0.2), (-0.35, 0.0, 2.0, 0.0, -0.6)]):
            c = cone((x * k, y * k, z * k), 0.07 * k, 0.5 * k if i > 2 else 0.38 * k, (rx, ry, 0), 4)
            give(c, glow)
            extra.append(c)
    return 0.55 * k * 1.0


# ---------------------------------------------------------------- 2. obsidian stag


def antler(base, direction, length, depth, radius, out, tips):
    end = base + direction * length
    out.append(limb(base, end, radius, 6))
    if depth == 0:
        tips.append((end, direction))
        return
    for turn, scale in ((0.42, 0.72), (-0.5, 0.6)):
        d = direction.copy()
        d.rotate(Euler((turn * 0.6, -turn, turn * 0.5)))
        antler(end, d.normalized(), length * scale, depth - 1, radius * 0.7, out, tips)


def stag(stage):
    """A lean, faceted beast. Stage 1: a slight yearling with bare stubs. Stage 4: a tall, broad
    stag whose antlers branch four times, the tips burning."""
    big = stage == 4
    k = 1.35 if big else 1.0
    leg = 1.0 if big else 0.85
    els = [
        ('ell', (0, 0, 1.25 * leg), (0.85, 0.34 if big else 0.3, 0.4 if big else 0.34), (0, 0.05, 0)),
        ('ell', (0.55, 0, 1.38 * leg), (0.38, 0.3 if big else 0.25, 0.38), (0, -0.2, 0)),  # chest
        ('capsule', (0.8, 0, 1.58 * leg), (0.22, 0.17 if big else 0.14), (0, -0.8, 0)),   # neck
        ('ell', (1.0, 0, 1.84 * leg), (0.25, 0.15, 0.16), (0, 0.35, 0)),                 # head
        ('ell', (1.2, 0, 1.73 * leg), (0.2, 0.1, 0.1), (0, 0.55, 0)),                  # muzzle
    ]
    for x in (0.55, -0.55):
        for side in (-1, 1):
            y = side * (0.17 if big else 0.14)
            top = 1.15 * leg
            els.append(('capsule', (x, y, top - 0.32 * leg), (0.3 * leg, 0.12 if big else 0.105), (0, math.pi / 2 + (0.08 if x > 0 else -0.12), 0)))
            els.append(('capsule', (x + (0.05 if x > 0 else -0.08), y, top - 0.8 * leg),
                        (0.3 * leg, 0.07 if big else 0.062), (0, math.pi / 2 + (-0.06 if x > 0 else 0.12), 0)))
    body = meta(els, 0.05, 'stag')
    dec = body.modifiers.new('low', 'DECIMATE')
    dec.ratio = 0.22
    bpy.ops.object.modifier_apply(modifier='low')
    flat(body)
    body.scale = (k, k, k)
    obsidian = material('obsidian', (0.03, 0.03, 0.036, 1), rough=0.16)
    bronze = material('bronze', (0.09, 0.07, 0.055, 1), rough=0.3, metal=0.8)
    give(body, obsidian)
    # antlers
    parts, tips = [], []
    head = Vector((0.95, 0, 1.96 * leg))
    for side in (-1, 1):
        base = head + Vector((0, side * 0.07, 0.02))
        d = Vector((-0.25, side * 0.55, 1)).normalized()
        antler(base, d, 0.36 if big else 0.14, 3 if big else 0, 0.05, parts, tips)
    horns = join(parts, 'antlers')
    bpy.context.scene.cursor.location = (0, 0, 0)
    bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
    flat(horns)
    give(horns, bronze)
    horns.scale = (k, k, k)
    if big:
        glow = material('tip', (0.03, 0.02, 0.02, 1), rough=0.3, emit=ORANGE, strength=8)
        for end, d in tips:
            c = cone(end * k + d * 0.03 * k, 0.022 * k, 0.07 * k, d.to_track_quat('Z', 'Y').to_euler(), 4)
            give(c, glow)
        # ember eyes
        for side in (-1, 1):
            bpy.ops.mesh.primitive_uv_sphere_add(radius=0.018 * k, location=(1.1 * k, side * 0.12 * k, 1.88 * leg * k))
            give(bpy.context.object, glow)
    return 0.9 * k


# ---------------------------------------------------------------- 3. carbon panther


def panther(stage):
    """A smooth, low-slung hunter. Stage 1: a rangy juvenile with one glowing line. Stage 4: long
    and powerful, armoured along the spine, lines running its flanks and legs."""
    big = stage == 4
    k = 1.4 if big else 1.0
    lg = 1.0 if big else 0.92
    els = [
        ('ell', (0, 0, 0.95 * lg), (0.95, 0.3 if big else 0.24, 0.29 if big else 0.24), (0, 0.04, 0)),
        ('ell', (0.6, 0, 1.0 * lg), (0.45, 0.31 if big else 0.24, 0.36 if big else 0.28), (0, -0.1, 0)),
        ('ell', (-0.62, 0, 0.98 * lg), (0.36, 0.25 if big else 0.2, 0.28 if big else 0.22), (0, 0.15, 0)),
        ('capsule', (1.0, 0, 1.12 * lg), (0.18, 0.13), (0, -0.55, 0)),   # neck
        ('ell', (1.24, 0, 1.2 * lg), (0.27, 0.18, 0.16), (0, 0.1, 0)),   # head
        ('ell', (1.46, 0, 1.13 * lg), (0.16, 0.12, 0.1), (0, 0.2, 0)),   # muzzle
    ]
    for x, front in ((0.62, True), (-0.62, False)):
        for side in (-1, 1):
            y = side * (0.16 if big else 0.13)
            els.append(('capsule', (x + (0.05 if front else -0.08), y, 0.66 * lg), (0.24 * lg, 0.13 if big else 0.1),
                        (0, math.pi / 2 + (0.15 if front else -0.35), 0)))
            els.append(('capsule', (x + (0.0 if front else -0.02), y, 0.24 * lg), (0.2 * lg, 0.075 if big else 0.062),
                        (0, math.pi / 2 + (-0.1 if front else 0.3), 0)))
            els.append(('ell', (x + (0.08 if front else 0.02), y, 0.05), (0.1, 0.06, 0.04), (0, 0, 0)))
    # tail: a long falling then rising curve
    for i in range(30):
        t = i / 29
        els.append(('ball', (-0.95 - t * 1.1, 0, 0.95 * lg - 0.45 * math.sin(t * 2.4) + 0.15 * t), 0.075 - 0.03 * t, (0, 0, 0)))
    body = meta(els, 0.035, 'panther')
    smooth(body)
    bands = [0.0] if not big else [0.0, 0.16, -0.16]
    give(body, banded((0.014, 0.014, 0.016, 1), bands, rough=0.3, metal=0.3,
                      width=0.007, strength=10, axis='Y', below=0.62 * lg))
    body.scale = (k, k, k)
    for side in (-1, 1):  # ears
        c = cone((1.18 * k, side * 0.1 * k, 1.36 * lg * k), 0.045 * k, 0.16 * k, (side * -0.25, -0.3, 0), 4)
        give(c, body.data.materials[0])
    if big:
        plate = material('plate', (0.02, 0.02, 0.024, 1), rough=0.22, metal=0.85)
        for i in range(7):
            x = 0.75 - i * 0.26
            z = (1.24 - 0.05 * abs(i - 2)) * lg
            bpy.ops.mesh.primitive_cube_add(size=1, location=(x * k, 0, z * k))
            p = bpy.context.object
            p.scale = (0.12 * k, 0.2 * k, 0.04 * k)
            p.rotation_euler = (0, -0.1 + 0.04 * i, 0)
            bev = p.modifiers.new('b', 'BEVEL')
            bev.width = 0.02
            bev.segments = 2
            give(p, plate)
        glow = material('eye', (0.03, 0.02, 0.02, 1), emit=ORANGE, strength=16)
        for side in (-1, 1):
            bpy.ops.mesh.primitive_uv_sphere_add(radius=0.02 * k, location=(1.36 * k, side * 0.09 * k, 1.25 * lg * k))
            give(bpy.context.object, glow)
    return 0.6 * k


# ---------------------------------------------------------------- 4. ember cub


def point(obj_loc, direction, r, depth, mat, verts=6):
    """A cone standing at [obj_loc] and pointing along [direction]."""
    d = Vector(direction).normalized()
    c = cone(Vector(obj_loc) + d * depth / 2, r, depth, d.to_track_quat('Z', 'Y').to_euler(), verts)
    give(c, mat)
    return c


def ball(loc, r, mat, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=loc, segments=32, ring_count=16)
    o = bpy.context.object
    o.scale = scale
    smooth(o)
    give(o, mat)
    return o


def cub(stage):
    """Starts cute and grows cool. Stage 1: a round cub, big glossy eyes, stubby legs and an ember
    on its tail. Stage 4: a tall, lean beast with swept-back horns, a mane of orange crystal and
    narrow burning eyes. An original design, after the general cute-to-fierce idea only."""
    ember = material('ember', (0.06, 0.02, 0.0, 1), rough=0.2, emit=ORANGE, strength=14)
    crystal = material('crystal', (0.35, 0.08, 0.01, 1), rough=0.12, metal=0.2, emit=ORANGE,
                       strength=1.6)
    if stage == 1:
        skin = material('fur', (0.07, 0.062, 0.06, 1), rough=0.6)
        p = skin.node_tree.nodes['Principled BSDF']
        p.inputs['Sheen Weight'].default_value = 0.6
        p.inputs['Sheen Tint'].default_value = (1.0, 0.55, 0.3, 1)
        els = [('ell', (0, 0, 0.36), (0.38, 0.3, 0.3), (0, 0, 0)),
               ('ell', (0.36, 0, 0.72), (0.34, 0.33, 0.31), (0, 0.1, 0)),
               ('ell', (0.6, 0, 0.62), (0.13, 0.15, 0.1), (0, 0.3, 0))]  # snout
        for x in (0.2, -0.2):
            for side in (-1, 1):
                els.append(('capsule', (x, side * 0.17, 0.12), (0.05, 0.1), (0, math.pi / 2, 0)))
        tail = []
        for i in range(16):
            t = i / 15
            loc = (-0.35 - 0.25 * math.sin(t * 2.2), 0, 0.42 + 0.42 * t)
            tail.append(loc)
            els.append(('ball', loc, 0.085 - 0.02 * t, (0, 0, 0)))
        body = meta(els, 0.02, 'cub', threshold=0.3)
        smooth(body)
        give(body, skin)
        for side in (-1, 1):  # soft ears
            e = point((0.3, side * 0.16, 0.88), (-0.2, side * 0.45, 1), 0.09, 0.24, skin, 12)
            smooth(e)
            eye = material('eye', (0.004, 0.004, 0.006, 1), rough=0.04)
            ball((0.6, side * 0.15, 0.78), 0.085, eye, (0.55, 1, 1.15))
            ball((0.645, side * 0.135, 0.815), 0.02,
                 material('glint', (1, 1, 1, 1), emit=(1, 1, 1, 1), strength=6))
            point((0.4, side * 0.08, 1.0), (-0.3, side * 0.1, 1), 0.03, 0.07, crystal)  # nubs
        ball(Vector(tail[-1]) + Vector((0.03, 0, 0.06)), 0.075, ember)
        return
    k = 1.25
    skin = material('hide', (0.02, 0.02, 0.022, 1), rough=0.3, metal=0.2)
    els = [('ell', (0, 0, 1.0), (0.75, 0.26, 0.3), (0, 0.05, 0)),
           ('ell', (0.5, 0, 1.08), (0.36, 0.28, 0.36), (0, -0.1, 0)),
           ('ell', (-0.5, 0, 1.02), (0.32, 0.25, 0.3), (0, 0.1, 0)),
           ('capsule', (0.82, 0, 1.3), (0.18, 0.15), (0, -0.9, 0)),      # neck
           ('ell', (1.0, 0, 1.55), (0.24, 0.15, 0.15), (0, 0.25, 0)),      # head
           ('ell', (1.2, 0, 1.48), (0.17, 0.09, 0.09), (0, 0.35, 0))]      # muzzle
    for side in (-1, 1):
        y = side * 0.17
        els += [('capsule', (0.58, y, 0.72), (0.26, 0.13), (0, math.pi / 2 + 0.1, 0)),
                ('capsule', (0.55, y, 0.3), (0.22, 0.07), (0, math.pi / 2 - 0.05, 0)),
                ('ell', (0.62, y, 0.05), (0.11, 0.07, 0.05), (0, 0, 0)),
                ('capsule', (-0.5, y, 0.8), (0.24, 0.14), (0, math.pi / 2 - 0.45, 0)),
                ('capsule', (-0.49, y, 0.42), (0.18, 0.08), (0, math.pi / 2 + 0.5, 0)),
                ('capsule', (-0.55, y, 0.17), (0.12, 0.06), (0, math.pi / 2 - 0.2, 0)),
                ('ell', (-0.53, y, 0.04), (0.1, 0.065, 0.045), (0, 0, 0))]
    tail = []
    for i in range(30):
        t = i / 29
        loc = (-0.8 - 1.2 * t, 0, 1.05 - 0.55 * math.sin(t * 2.6) + 0.35 * t)
        tail.append(loc)
        els.append(('ball', loc, 0.09 - 0.05 * t, (0, 0, 0)))
    body = meta(els, 0.03, 'beast', threshold=0.42)
    smooth(body)
    give(body, skin)
    parts = [body]
    for side in (-1, 1):
        parts.append(point((0.94, side * 0.1, 1.66), (-0.85, side * 0.35, 0.55), 0.05, 0.5, skin, 8))
        parts.append(ball((1.12, side * 0.105, 1.6), 0.024, ember, (1.6, 0.6, 0.5)))
    # a mane of crystal down the neck and spine, longest at the shoulders
    for i in range(13):
        t = i / 12
        x = 0.86 - 1.65 * t
        z = 1.5 - 0.38 * min(t * 2.2, 1) + 0.04 * max(0, t - 0.45)
        length = 0.28 * (1 - abs(t - 0.3)) + 0.06
        for side in ((-1, 1) if i % 2 else (0,)):
            parts.append(point((x, side * 0.05, z), (-0.8, side * 0.35, 0.6), 0.045, length, crystal, 4))
    for j, d in enumerate([(-0.6, 0, 0.8), (-0.8, 0.4, 0.3), (-0.8, -0.4, 0.3)]):
        parts.append(point(tail[-1], d, 0.035, 0.3 - 0.06 * j, crystal, 4))
    for o in bpy.context.scene.objects:
        if o.type == 'MESH':
            o.location *= k
            o.scale = tuple(c * k for c in o.scale)


# ---------------------------------------------------------------- run

BUILD = {'golem': (golem, 0.3), 'stag': (stag, 0.62), 'panther': (panther, 0.62),
         'cub': (cub, 0.62)}

if __name__ == '__main__':
    for name in WHICH:
        build, side = BUILD[name]
        box = None
        # The last stage first, so the first stage is framed by the same camera and looks as small
        # as it is next to its grown form.
        for stage in (4, 1):
            reset()
            build(stage)
            box = box or bounds()
            studio(side=side, box=box)
            render(f'{OUT}/{name}_{stage}.png')
            print('rendered', name, stage)
