"""The ember cub's four stages, built as one evolution line.

Every stage is the same body plan (torso, chest, hips, neck, head, muzzle, four legs, a tail) set
somewhere between the round cub and the grown beast, so the forms read as one creature growing up.
The extras change by stage: glossy eyes give way to burning ones, ears to horns, the tail ember to
crystal, and a crystal mane spreads down the neck and back.

Run: bpy-venv/bin/python tool/moko/model.py -- <out dir> [1 2 3 4] [--quick]
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from looks import (ORANGE, Vector, ball, bounds, bpy, give, material, meta, point, render,  # noqa: E402
                   reset, smooth, studio)

ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = ARGS[0] if ARGS else '/tmp/moko'
STAGES = [int(a) for a in ARGS[1:] if a.isdigit()] or [1, 2, 3, 4]

# How far along the line each stage sits: stage 2 is still mostly cub, stage 3 mostly beast.
GROWTH = {1: 0.0, 2: 0.3, 3: 0.66, 4: 1.0}
NAMES = {1: 'Hatchling', 2: 'Young', 3: 'Adult', 4: 'Ascended'}
BEAST = 1.25   # the beast's layout is drawn at this scale
TAIL = 24
SIDES = (-1, 1)
UP = math.pi / 2


def cub_plan():
    """The round cub: a ball of a body, a big head, stubby legs, a short curled tail."""
    plan = [('ell', (0, 0, 0.36), (0.38, 0.3, 0.3), (0, 0, 0)),
            ('ell', (0.1, 0, 0.38), (0.3, 0.28, 0.28), (0, 0, 0)),
            ('ell', (-0.1, 0, 0.36), (0.28, 0.27, 0.27), (0, 0, 0)),
            ('capsule', (0.2, 0, 0.55), (0.05, 0.15), (0, -0.9, 0)),
            ('ell', (0.36, 0, 0.72), (0.34, 0.33, 0.31), (0, 0.1, 0)),
            ('ell', (0.6, 0, 0.62), (0.13, 0.15, 0.1), (0, 0.3, 0))]
    for side in SIDES:
        y = side * 0.17
        plan += [('capsule', (0.2, y, 0.16), (0.04, 0.1), (0, UP, 0)),
                 ('capsule', (0.2, y, 0.1), (0.03, 0.09), (0, UP, 0)),
                 ('ell', (0.22, y, 0.05), (0.09, 0.08, 0.05), (0, 0, 0)),
                 ('capsule', (-0.2, y, 0.18), (0.04, 0.11), (0, UP, 0)),
                 ('capsule', (-0.2, y, 0.12), (0.03, 0.09), (0, UP, 0)),
                 ('capsule', (-0.2, y, 0.08), (0.03, 0.08), (0, UP, 0)),
                 ('ell', (-0.18, y, 0.05), (0.09, 0.08, 0.05), (0, 0, 0))]
    for i in range(TAIL):
        t = i / (TAIL - 1)
        plan.append(('ball', (-0.35 - 0.25 * math.sin(t * 2.2), 0, 0.42 + 0.42 * t),
                     0.085 - 0.02 * t, (0, 0, 0)))
    return plan


def beast_plan():
    """The grown beast: long and deep-chested, a raised neck, a long low tail."""
    plan = [('ell', (0, 0, 1.0), (0.75, 0.26, 0.3), (0, 0.05, 0)),
            ('ell', (0.5, 0, 1.08), (0.38, 0.3, 0.38), (0, -0.1, 0)),
            ('ell', (-0.5, 0, 1.02), (0.34, 0.26, 0.31), (0, 0.1, 0)),
            ('capsule', (0.82, 0, 1.3), (0.18, 0.15), (0, -0.9, 0)),
            ('ell', (1.0, 0, 1.55), (0.24, 0.15, 0.15), (0, 0.25, 0)),
            ('ell', (1.2, 0, 1.48), (0.17, 0.09, 0.09), (0, 0.35, 0))]
    for side in SIDES:
        y = side * 0.17
        plan += [('capsule', (0.58, y, 0.72), (0.26, 0.14), (0, UP + 0.1, 0)),
                 ('capsule', (0.55, y, 0.3), (0.22, 0.08), (0, UP - 0.05, 0)),
                 ('ell', (0.62, y, 0.05), (0.12, 0.075, 0.05), (0, 0, 0)),
                 ('capsule', (-0.5, y, 0.8), (0.24, 0.15), (0, UP - 0.45, 0)),
                 ('capsule', (-0.49, y, 0.42), (0.18, 0.085), (0, UP + 0.5, 0)),
                 ('capsule', (-0.55, y, 0.17), (0.12, 0.065), (0, UP - 0.2, 0)),
                 ('ell', (-0.53, y, 0.04), (0.11, 0.07, 0.045), (0, 0, 0))]
    for i in range(TAIL):
        t = i / (TAIL - 1)
        plan.append(('ball', (-0.8 - 1.2 * t, 0, 1.05 - 0.55 * math.sin(t * 2.6) + 0.35 * t),
                     0.09 - 0.05 * t, (0, 0, 0)))
    return [(k, tuple(c * BEAST for c in co), scale(size), rot) for k, co, size, rot in plan]


def scale(size):
    return size * BEAST if isinstance(size, float) else tuple(c * BEAST for c in size)


def mix(a, b, g):
    if isinstance(a, float) or isinstance(a, int):
        return a + (b - a) * g
    return tuple(x + (y - x) * g for x, y in zip(a, b))


def plan_at(g):
    return [(ka, mix(ca, cb, g), mix(sa, sb, g), mix(ra, rb, g))
            for (ka, ca, sa, ra), (_, cb, sb, rb) in zip(cub_plan(), beast_plan())]


def skin_at(g):
    m = material('skin', mix((0.07, 0.062, 0.06, 1), (0.02, 0.02, 0.022, 1), g),
                 rough=mix(0.6, 0.3, g), metal=mix(0.0, 0.2, g))
    p = m.node_tree.nodes['Principled BSDF']
    p.inputs['Sheen Weight'].default_value = mix(0.6, 0.0, g)
    p.inputs['Sheen Tint'].default_value = (1.0, 0.55, 0.3, 1)
    return m


def at(head, offset_cub, offset_beast, g):
    return Vector(head) + Vector(mix(offset_cub, tuple(c * BEAST for c in offset_beast), g))


def surface(body, x, y):
    """Where a ray dropped from above at (x, y) meets the body: its top there, and the normal."""
    bpy.context.view_layer.update()
    hit, loc, normal, _ = body.ray_cast(Vector((x, y, 20)), Vector((0, 0, -1)))
    return (loc, normal) if hit else (None, None)


def moko(stage):
    g = GROWTH[stage]
    plan = plan_at(g)
    body = meta(plan, 0.022, f'moko{stage}', threshold=mix(0.3, 0.42, g))
    smooth(body)
    skin = skin_at(g)
    give(body, skin)
    head = plan[4][1]
    tail = [co for kind, co, size, rot in plan[-TAIL:]]
    ember = material('ember', (0.06, 0.02, 0.0, 1), rough=0.2, emit=ORANGE, strength=14)
    crystal = material('crystal', (0.35, 0.08, 0.01, 1), rough=0.12, metal=0.2, emit=ORANGE,
                       strength=1.6)
    for side in SIDES:
        # Eyes: big and glossy while young, narrowing to embers.
        eye_at = at(head, (0.24, side * 0.15, 0.06), (0.12, side * 0.105, 0.05), g)
        if stage <= 2:
            eye = material('eye', (0.004, 0.004, 0.006, 1), rough=0.04)
            r = mix(0.085, 0.07, g / 0.3)
            ball(eye_at, r, eye, (0.55, 1, 1.15))
            ball(eye_at + Vector((0.045, -side * 0.015, 0.035)) * (r / 0.085), 0.02 * r / 0.085,
                 material('glint', (1, 1, 1, 1), emit=(1, 1, 1, 1), strength=6))
        else:
            ball(eye_at, 0.03, ember, (1.6, 0.6, mix(0.75, 0.5, (g - 0.66) / 0.34)))
        # Ears that become horns.
        base = at(head, (-0.06, side * 0.16, 0.16), (-0.06, side * 0.1, 0.11), g)
        if stage <= 2:
            e = point(base, (-0.2 - 0.3 * g, side * 0.45, 1), 0.09 + 0.02 * g, 0.24 + 0.12 * g, skin, 12)
            smooth(e)
            if stage == 2:   # horn buds pushing through
                top, _ = surface(body, head[0] + 0.02, side * 0.08)
                if top is not None:
                    point(top - Vector((0, 0, 0.02)), (-0.5, side * 0.2, 1), 0.04, 0.12, crystal, 6)
        else:
            length = 0.36 if stage == 3 else 0.62
            point(base, (-0.85, side * 0.35, 0.55 + 0.25 * (4 - stage)), 0.055, length, skin, 8)
    # A crystal mane that spreads from the shoulders down the neck and back.
    count = {1: 0, 2: 3, 3: 8, 4: 13}[stage]
    start = head[0] - 0.12 * mix(1, BEAST, g)
    end = plan[2][1][0]
    for i in range(count):
        t = i / 12
        x = start + (end - start) * min(t * 1.25, 1)
        length = (0.28 * (1 - abs(t - 0.3)) + 0.06) * BEAST * mix(0.5, 1.5, g)
        for side in ((-1, 1) if i % 2 else (0,)):
            top, normal = surface(body, x, side * 0.05)
            if top is None:
                continue
            # Rooted in the hide, leaning back along the line of the body.
            lean = (normal + Vector((-1.1, side * 0.35, 0.2))).normalized()
            point(top - lean * 0.04, lean, 0.05 * g + 0.012, length, crystal, 4)
    # The tail ember becomes crystal.
    tip = Vector(tail[-1])
    if stage <= 2:
        ball(tip + Vector((0.03, 0, 0.06)) * mix(1, 1.4, g), mix(0.075, 0.09, g), ember)
    else:
        for j, d in enumerate([(-0.6, 0, 0.8), (-0.8, 0.4, 0.3), (-0.8, -0.4, 0.3)][:1 if stage == 3 else 3]):
            point(tip, d, 0.04, (0.3 - 0.06 * j) * BEAST * mix(0.6, 1, g), crystal, 4)


if __name__ == '__main__':
    box = None
    for stage in sorted(STAGES, reverse=True):
        reset()
        moko(stage)
        box = box or bounds()
        studio(side=0.62, box=box)
        render(f'{OUT}/moko_stage{stage}.png')
        print('rendered', stage)
