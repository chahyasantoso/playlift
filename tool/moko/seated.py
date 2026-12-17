"""The ember cub as the app draws it: sitting up, facing you, curling a bar with its front paws.

The app moves Moko with gerak's flat rig (see lib/src/motion/moko_motion.dart): a body, two arms
of two bones each, solved by two-bone IK to the paws on the bar, a bar and the eyes. So Moko is
built here as the same parts, each a rigid piece with its own pivot:

    body       everything that doesn't move on its own: haunches, chest, head, ears or horns,
               mane, tail. Its pivot is on the floor under it, where it squashes from.
    eyes       both eyes, which blink and look; their pivot is between them.
    upper L/R  shoulder to elbow; the pivot is the elbow (the bone's end, as the rig has it).
    lower L/R  elbow to wrist; the pivot is the wrist.
    hand L/R   the paw that grips the bar; its pivot is on the bar.
    bar        the barbell; its pivot is its middle.

A bone's piece lies along -X from its pivot, so turning it by the rig's angle about the view axis
lines it up with the bone. Round caps at the shoulder and elbow hide the joins as a limb bends.

Units: 1 Blender unit is 100 px of the app's Moko box, whose middle is the world origin. Screen
right is +X, up is +Z, and Moko faces -Y, toward the camera.

Everything else (renders, the 3D export) builds on `build(stage)`.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from looks import ORANGE, Vector, ball, bpy, give, material, meta, point, smooth  # noqa: E402
from model import GROWTH, NAMES, mix, skin_at  # noqa: E402,F401

UP = math.pi / 2
SIDES = (-1, 1)
TAIL = 30

# The rig, as moko_motion.dart has it, in units (px / 100), with y up.
SHOULDER = (0.46, 0.16)   # x is mirrored for the left arm
BONE = 0.31
GRIP = 0.38
BAR_LOW = -0.36           # the bar's height at the bottom of a rep
FLOOR = -0.63             # the body's foot line, where it squashes from
ARM_DEPTH = -0.24         # the arms hang in front of the chest
BAR_DEPTH = -0.36
PARTS = ['body', 'eyes', 'upper L', 'upper R', 'lower L', 'lower R', 'hand L', 'hand R', 'bar']


def rest_arm(sign):
    """The arm at the bottom of a rep, solved as the app's two-bone IK does: the shoulder, the
    elbow (bent outward) and the wrist on the bar, and each bone's angle in degrees as the app's
    rig has it (screen y down, so clockwise is positive)."""
    sx, sy = sign * SHOULDER[0] * 100, -SHOULDER[1] * 100   # screen px, y down
    tx, ty = sign * GRIP * 100, -BAR_LOW * 100
    dx, dy = tx - sx, ty - sy
    d = math.hypot(dx, dy)
    l = BONE * 100
    a = math.acos(max(-1, min(1, d / (2 * l))))
    base = math.atan2(dy, dx)
    upper = base - a if sign > 0 else base + a     # cw on the right, ccw on the left
    ex, ey = sx + l * math.cos(upper), sy + l * math.sin(upper)
    lower = math.atan2(ty - ey, tx - ex)
    to_units = lambda x, y: (x / 100, -y / 100)  # noqa: E731
    return {'shoulder': to_units(sx, sy), 'elbow': to_units(ex, ey), 'wrist': to_units(tx, ty),
            'upper': math.degrees(upper), 'lower': math.degrees(lower)}


# ---------------------------------------------------------------- the body plan


def cub_plan():
    """The hatchling sitting up: a round belly, a big head on a short neck, haunches and stubby
    feet in front, a tail curling up at its side."""
    plan = [('ell', (0, 0.02, -0.22), (0.47, 0.37, 0.42), (0, 0, 0)),     # belly
            ('ell', (0, -0.02, 0.06), (0.52, 0.33, 0.3), (0, 0, 0)),       # chest
            ('ell', (0, 0.1, -0.44), (0.48, 0.38, 0.22), (0, 0, 0)),     # hips
            ('ell', (0, 0.0, 0.27), (0.3, 0.26, 0.2), (0, 0, 0)),         # neck
            ('ell', (0, -0.04, 0.53), (0.41, 0.36, 0.35), (0, 0, 0)),    # head
            ('ell', (0, -0.33, 0.44), (0.15, 0.12, 0.1), (0, 0, 0))]     # muzzle
    for s in SIDES:
        plan += [('ell', (s * 0.3, -0.1, -0.46), (0.17, 0.24, 0.16), (0, 0, 0)),     # thigh
                 ('capsule', (s * 0.3, -0.3, -0.54), (0.06, 0.08), (0, 0, UP)),     # shank
                 ('ell', (s * 0.28, -0.42, -0.58), (0.12, 0.13, 0.06), (0, 0, 0)),  # foot
                 ('ell', (s * 0.28, -0.5, -0.59), (0.1, 0.07, 0.045), (0, 0, 0)),   # toes
                 ('ell', (s * 0.36, -0.12, 0.12), (0.17, 0.16, 0.17), (0, 0, 0))]   # shoulder
    for i in range(TAIL):
        t = i / (TAIL - 1)
        a = t * 2.4
        plan.append(('ball', (0.3 + 0.62 * math.sin(a * 0.75), 0.32 - 0.3 * t,
                              -0.5 + 0.62 * (1 - math.cos(a * 0.62))), 0.09 - 0.025 * t, (0, 0, 0)))
    return plan


def beast_plan():
    """The ascended beast sitting up: a lean waist under a deep chest, a raised neck, a small long
    head, big haunches, and a long tail sweeping up behind its shoulder."""
    plan = [('ell', (0, 0.04, -0.16), (0.38, 0.3, 0.48), (0, 0, 0)),
            ('ell', (0, -0.06, 0.15), (0.57, 0.36, 0.38), (0, 0, 0)),
            ('ell', (0, 0.12, -0.44), (0.46, 0.38, 0.22), (0, 0, 0)),
            ('ell', (0, 0.02, 0.5), (0.27, 0.24, 0.3), (-0.15, 0, 0)),
            ('ell', (0, -0.08, 0.79), (0.3, 0.31, 0.21), (-0.15, 0, 0)),
            ('ell', (0, -0.38, 0.73), (0.14, 0.17, 0.095), (-0.2, 0, 0))]
    for s in SIDES:
        plan += [('ell', (s * 0.33, -0.1, -0.42), (0.16, 0.3, 0.2), (0, 0, 0)),
                 ('capsule', (s * 0.34, -0.38, -0.55), (0.12, 0.07), (0, 0, UP)),
                 ('ell', (s * 0.32, -0.54, -0.6), (0.1, 0.15, 0.04), (0, 0, 0)),
                 ('ell', (s * 0.32, -0.64, -0.61), (0.08, 0.06, 0.03), (0, 0, 0)),
                 ('ell', (s * 0.4, -0.14, 0.17), (0.2, 0.18, 0.2), (0, 0, 0))]
    for i in range(TAIL):
        t = i / (TAIL - 1)
        a = t * 2.4
        plan.append(('ball', (0.34 + 0.72 * math.sin(a * 0.75), 0.36 - 0.34 * t,
                              -0.5 + 1.0 * (1 - math.cos(a * 0.62))), 0.095 - 0.045 * t, (0, 0, 0)))
    return plan


def plan_at(g):
    return [(ka, mix(ca, cb, g), mix(sa, sb, g), mix(ra, rb, g))
            for (ka, ca, sa, ra), (_, cb, sb, rb) in zip(cub_plan(), beast_plan())]


def cast(obj, origin, direction):
    """Where a ray from [origin] along [direction] meets [obj]: the point and its normal."""
    bpy.context.view_layer.update()
    inv = obj.matrix_world.inverted()
    o = inv @ Vector(origin)
    d = (inv.to_3x3() @ Vector(direction)).normalized()
    hit, loc, normal, _ = obj.ray_cast(o, d)
    if not hit:
        return None, None
    return obj.matrix_world @ loc, (obj.matrix_world.to_3x3() @ normal).normalized()


def materials(g):
    return {
        'skin': skin_at(g),
        'ember': material('ember', (0.06, 0.02, 0.0, 1), rough=0.2, emit=(1.0, 0.2, 0.0, 1), strength=2.2),
        'glow': material('glow', (1.0, 0.25, 0.02, 1), rough=0.2, emit=(1.0, 0.16, 0.0, 1),
                         strength=1.3),
        'crystal': material('crystal', (0.35, 0.08, 0.01, 1), rough=0.12, metal=0.2, emit=(1.0, 0.22, 0.0, 1),
                            strength=0.7),
        'eye': material('eye', (0.004, 0.004, 0.006, 1), rough=0.04),
        'glint': material('glint', (1, 1, 1, 1), emit=(1, 1, 1, 1), strength=6),
        'claw': material('claw', (0.12, 0.1, 0.09, 1), rough=0.3),
        'iron': material('iron', (0.03, 0.03, 0.035, 1), rough=0.32, metal=0.9),
        'steel': material('steel', (0.5, 0.5, 0.52, 1), rough=0.22, metal=1.0),
        'rim': material('rim', (0.2, 0.05, 0.0, 1), rough=0.3, emit=(1.0, 0.2, 0.0, 1), strength=1.6),
    }


def merge(objs, name, origin):
    """Joins [objs] into one object named [name] whose origin is [origin]."""
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    o = bpy.context.object
    o.name = name
    bpy.context.scene.cursor.location = origin
    bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
    bpy.context.scene.cursor.location = (0, 0, 0)
    return o


# ---------------------------------------------------------------- the parts


def body_part(stage, mats):
    g = GROWTH[stage]
    plan = plan_at(g)
    body = meta(plan, 0.02, 'body meta', threshold=mix(0.3, 0.42, g))
    smooth(body)
    give(body, mats['skin'])
    pieces = [body]
    head = Vector(plan[4][1])
    head_size = Vector(plan[4][2])
    crystal, ember, skin = mats['crystal'], mats['ember'], mats['skin']
    # A nose on the muzzle.
    muzzle = Vector(plan[5][1])
    nose = ball(muzzle + Vector((0, -plan[5][2][1] * 0.72, plan[5][2][2] * 0.35)),
                mix(0.035, 0.026, g), mats['eye'], (1.4, 0.8, 0.8))
    pieces.append(nose)
    for s in SIDES:
        top = head + Vector((s * head_size.x * 0.55, 0.02, head_size.z * 0.62))
        if stage <= 2:
            # Soft ears, and at stage 2 the horn buds pushing through in front of them.
            ear = point(top - Vector((0, 0, 0.06)), (s * 0.55, 0.15, 1), mix(0.1, 0.085, g / 0.3),
                        mix(0.28, 0.3, g / 0.3), skin, 12)
            smooth(ear)
            pieces.append(ear)
            if stage == 2:
                at, _ = cast(body, head + Vector((s * 0.12, -0.05, 1)), (0, 0, -1))
                if at is not None:
                    pieces.append(point(at - Vector((0, 0, 0.02)), (s * 0.25, 0.3, 1), 0.045, 0.13,
                                        crystal, 6))
        else:
            length = 0.36 if stage == 3 else 0.56
            horn = point(top - Vector((s * 0.04, 0, 0.05)), (s * 0.62, 0.5, 0.72), 0.06, length,
                         skin, 10)
            pieces.append(horn)
    # Crystals: first at the shoulders, then a mane up the neck and down the back, flaring out
    # either side so they show round the head from the front.
    spikes = {1: [], 2: [(0.3, 0.12)], 3: [], 4: []}[stage]
    if stage >= 3:
        rows = 3 if stage == 3 else 5
        for i in range(rows):
            t = i / max(rows - 1, 1)
            z = mix(head.z - 0.12, 0.05, t) if stage == 3 else mix(head.z - 0.05, -0.15, t)
            for x in ((0.0,) if i % 2 == 0 else ()) + (0.14, 0.27):
                spikes.append((x, z))
    for x, z in spikes:
        for s in (SIDES if x > 0 else (1,)):
            at, normal = cast(body, (s * x, 3, z), (0, -1, 0))   # from behind
            if at is None:
                continue
            lean = (normal + Vector((s * (0.9 if x > 0 else 0), 0.8, 1.0))).normalized()
            length = mix(0.16, 0.42, g) * (1.15 - 0.5 * abs(z - head.z + 0.3))
            pieces.append(point(at - lean * 0.03, lean, mix(0.035, 0.06, g), max(length, 0.12),
                                crystal, 4))
    # The tail's tip: an ember while young, crystal once grown.
    tail = [Vector(co) for kind, co, size, rot in plan[-TAIL:]]
    tip = tail[-1]
    out = (tail[-1] - tail[-3]).normalized()
    if stage <= 2:
        pieces.append(ball(tip + out * 0.05, mix(0.075, 0.09, g / 0.3), ember))
    else:
        dirs = [out, out + Vector((0.4, 0, -0.3)), out + Vector((-0.45, 0, 0.1))]
        for j, d in enumerate(dirs[:1 if stage == 3 else 3]):
            pieces.append(point(tip, d, 0.045, (0.34 - 0.07 * j) * mix(0.8, 1.2, g), crystal, 4))
    return merge(pieces, 'body', (0, 0, FLOOR)), head, head_size


def eyes_part(stage, mats, head, head_size):
    g = GROWTH[stage]
    pieces = []
    centre = head + Vector((0, -head_size.y * 0.86, head_size.z * 0.12))
    for s in SIDES:
        at = centre + Vector((s * head_size.x * 0.42, 0, 0))
        if stage <= 2:
            r = mix(0.085, 0.068, g / 0.3)
            pieces.append(ball(at, r, mats['eye'], (1, 0.6, 1.15)))
            pieces.append(ball(at + Vector((s * 0.02 + 0.02, -r * 0.5, r * 0.45)), r * 0.24,
                               mats['glint']))
        else:
            narrow = mix(0.42, 0.3, (g - 0.66) / 0.34)
            e = ball(at + Vector((0, -0.012, 0)), 0.042, mats['glow'], (1.5, 0.5, narrow))
            e.rotation_euler = (0, s * 0.42, 0)
            pieces.append(e)
    return merge(pieces, 'eyes', centre)


def upper_part(stage, mats, sign):
    """Shoulder to elbow, laid along -X from the elbow: a shoulder cap, a strong upper arm."""
    g = GROWTH[stage]
    r = mix(0.11, 0.12, g)
    plan = [('ball', (-BONE, 0, 0), mix(0.15, 0.17, g), (0, 0, 0)),
            ('capsule', (-BONE / 2, 0, 0), (BONE / 2, r), (0, 0, 0)),
            ('ell', (-BONE * 0.45, 0, mix(0.0, 0.02, g)), (mix(0.12, 0.17, g), r * 1.05, r * 1.15),
             (0, 0, 0)),
            ('ball', (0, 0, 0), r * 0.95, (0, 0, 0))]
    o = meta(plan, 0.016, f'upper {sign}', threshold=0.4)
    smooth(o)
    give(o, mats['skin'])
    pieces = [o]
    if stage >= 2:
        n = {2: 1, 3: 2, 4: 3}[stage]
        for i in range(n):
            pieces.append(point((-BONE * (0.85 - 0.22 * i), 0, r * 0.8), (0.4, 0, 1),
                                0.03 + 0.008 * g, mix(0.08, 0.2, g) * (1 - 0.2 * i), mats['crystal'],
                                4))
    return merge(pieces, f'upper {"L" if sign < 0 else "R"}', (0, 0, 0))


def lower_part(stage, mats, sign):
    """Elbow to wrist, laid along -X from the wrist: an elbow cap and a forearm that tapers."""
    g = GROWTH[stage]
    plan = [('ball', (-BONE, 0, 0), mix(0.1, 0.095, g), (0, 0, 0)),
            ('capsule', (-BONE / 2, 0, 0), (BONE / 2, mix(0.085, 0.085, g)), (0, 0, 0)),
            ('ell', (-BONE * 0.62, 0, 0), (0.13, 0.09, mix(0.09, 0.115, g)), (0, 0, 0)),
            ('ball', (0, 0, 0), mix(0.075, 0.06, g), (0, 0, 0))]
    o = meta(plan, 0.016, f'lower {sign}', threshold=0.4)
    smooth(o)
    give(o, mats['skin'])
    pieces = [o]
    if stage >= 3:   # a crystal spur at the elbow
        pieces.append(point((-BONE * 1.02, 0, 0), (-1, 0, 0.25), 0.035, mix(0.1, 0.22, g),
                            mats['crystal'], 4))
    return merge(pieces, f'lower {"L" if sign < 0 else "R"}', (0, 0, 0))


def hand_part(stage, mats, sign):
    """The paw round the bar: a pad over the bar and toes wrapping its front, claws once grown."""
    g = GROWTH[stage]
    r = mix(0.085, 0.07, g)
    plan = [('ell', (0, 0.03, 0.02), (r, r * 0.9, r * 0.95), (0, 0, 0))]
    for i in range(4):
        x = (i - 1.5) * r * 0.48
        plan.append(('ell', (x, -r * 0.62, -0.005), (r * 0.27, r * 0.34, r * 0.4), (0, 0, 0)))
    o = meta(plan, 0.01, f'hand {sign}', threshold=0.45)
    smooth(o)
    give(o, mats['skin'])
    pieces = [o]
    if stage >= 3:
        for i in range(4):
            x = (i - 1.5) * r * 0.48
            pieces.append(point((x, -r * 0.88, -r * 0.2), (0, -0.4, -1), 0.012, mix(0.04, 0.07, g),
                                mats['claw'], 6))
    return merge(pieces, f'hand {"L" if sign < 0 else "R"}', (0, 0, 0))


def bar_part(stage, mats):
    """A barbell whose plates grow with Moko."""
    g = GROWTH[stage]
    pieces = []
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.024, depth=1.46, rotation=(0, UP, 0))
    rod = bpy.context.object
    smooth(rod)
    give(rod, mats['steel'])
    pieces.append(rod)
    radius = mix(0.13, 0.21, g)
    count = 1 if stage <= 2 else 2
    for s in SIDES:
        for k in range(count):
            x = s * (0.62 + 0.055 * k)
            bpy.ops.mesh.primitive_cylinder_add(vertices=40, radius=radius * (1 - 0.12 * k),
                                                depth=0.05, location=(x, 0, 0), rotation=(0, UP, 0))
            plate = bpy.context.object
            give(plate, mats['iron'])
            pieces.append(plate)
            bpy.ops.mesh.primitive_torus_add(major_radius=radius * (1 - 0.12 * k) - 0.012,
                                             minor_radius=0.007, location=(x - s * 0.026, 0, 0),
                                             rotation=(0, UP, 0), major_segments=48)
            ring = bpy.context.object
            give(ring, mats['rim'])
            pieces.append(ring)
        bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.04, depth=0.03,
                                            location=(s * 0.57, 0, 0), rotation=(0, UP, 0))
        collar = bpy.context.object
        give(collar, mats['steel'])
        pieces.append(collar)
    return merge(pieces, 'bar', (0, 0, 0))


def build(stage):
    """Moko at [stage], every part in place at the bottom of a rep. Returns the parts by name and
    each one's rest angle in degrees as the app's rig has it (0 for parts that don't turn)."""
    mats = materials(GROWTH[stage])
    parts, rest = {}, {}
    body, head, head_size = body_part(stage, mats)
    parts['body'] = body
    parts['eyes'] = eyes_part(stage, mats, head, head_size)
    for sign in SIDES:
        side = 'L' if sign < 0 else 'R'
        arm = rest_arm(sign)
        upper = upper_part(stage, mats, sign)
        lower = lower_part(stage, mats, sign)
        hand = hand_part(stage, mats, sign)
        for part, at, deg in ((upper, arm['elbow'], arm['upper']), (lower, arm['wrist'], arm['lower'])):
            part.location = (at[0], ARM_DEPTH, at[1])
            # The app turns clockwise on screen for a positive angle; about +Y that's positive too.
            part.rotation_euler = (0, math.radians(deg), 0)
            rest[part.name] = deg
        hand.location = (arm['wrist'][0], BAR_DEPTH - 0.02, arm['wrist'][1])
        parts[f'upper {side}'], parts[f'lower {side}'], parts[f'hand {side}'] = upper, lower, hand
    bar = bar_part(stage, mats)
    bar.location = (0, BAR_DEPTH, BAR_LOW)
    parts['bar'] = bar
    for name in PARTS:
        rest.setdefault(name, 0.0)
    return parts, rest
