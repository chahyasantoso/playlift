"""Renders the 2.5D Moko: every part of every stage on its own, its floor shadow, and a turn of the
whole creature, for the app's flat body (lib/src/ui/parts/moko_flat.dart).

Each part is rendered where it sits at the bottom of a rep, from the front, with the same lights,
and cropped to itself. assets/moko/parts.json says, for each stage and part, the image's size and
where its pivot is in it (both in the app's logical px), and the angle the part was rendered at,
so the app turns it by the rig's angle less that one: at the bottom of a rep the light is exactly
as rendered.

Run: bpy-venv/bin/python tool/moko/parts.py -- <assets/moko dir> [1 2 3 4] [--quick] [--no-turn]
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from looks import QUICK, Vector, bpy, reset  # noqa: E402
import front  # noqa: E402
import seated  # noqa: E402

ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = ARGS[0] if ARGS else '/tmp/moko/assets'
STAGES = [int(a) for a in ARGS[1:] if a.isdigit()] or [1, 2, 3, 4]
TURN = '--no-turn' not in ARGS

DENSITY = 2.5             # image px per logical px
PX = 100 * DENSITY        # image px per Blender unit
TURN_FRAMES = 12


def file_name(part):
    return part.replace(' ', '_') + '.png'


def show_only(parts, keep):
    for name, o in parts.items():
        o.hide_render = name not in keep


def render(path, samples):
    s = bpy.context.scene
    s.cycles.samples = 16 if QUICK else samples
    s.render.filepath = path
    bpy.ops.render.render(write_still=True)


def shrink(path):
    """Cuts a turn frame to 256 colours: about a ninth of the size, and the turn moves too fast for
    the banding to show. The parts keep every colour, as they sit still."""
    from PIL import Image
    Image.open(path).convert('RGBA').quantize(256, method=Image.Quantize.FASTOCTREE).save(
        path, optimize=True)


def logical(v):
    return round(v / DENSITY, 2)


def stage_parts(stage, out):
    reset()
    s = bpy.context.scene
    s.render.film_transparent = True
    parts, rest = seated.build(stage)
    front.lights()
    floor = front.floor()
    floor.hide_render = True
    info = {}
    for name, o in parts.items():
        show_only(parts, {name})
        lo, hi = front.box_of([o])
        _, (left, bottom, right, top) = front.ortho(lo, hi, PX, pad=0.04)
        render(f'{out}/{file_name(name)}', 64)
        pivot = o.matrix_world.translation
        info[name] = {
            'file': file_name(name),
            'width': logical(s.render.resolution_x),
            'height': logical(s.render.resolution_y),
            'pivotX': logical((pivot.x - left) * PX),
            'pivotY': logical((top - pivot.z) * PX),
            # Where the pivot sits in Moko's box at rest, in logical px from its middle, y down.
            'atX': round(pivot.x * 100, 2),
            'atY': round(-pivot.z * 100, 2),
            'restDeg': round(rest[name], 3),
        }
        print('part', stage, name)
    # The floor shadow: everything casts it, nothing else shows.
    show_only(parts, set(parts))
    for o in parts.values():
        o.visible_camera = False
    floor.hide_render = False
    left, right = -1.2, 1.2
    lo, hi = Vector((left, 0, seated.FLOOR - 0.12)), Vector((right, 0, seated.FLOOR + 0.12))
    _, (left, bottom, right, top) = front.ortho(lo, hi, PX, pad=0)
    render(f'{out}/shadow.png', 64)
    info['shadow'] = {'file': 'shadow.png', 'width': logical(s.render.resolution_x),
                      'height': logical(s.render.resolution_y),
                      'pivotX': logical((0 - left) * PX), 'pivotY': logical((top - seated.FLOOR) * PX),
                      'atX': 0.0, 'atY': round(-seated.FLOOR * 100, 2), 'restDeg': 0.0}
    for o in parts.values():
        o.visible_camera = True
    # A turn of the whole of Moko at rest, about the floor under its middle, for the turntable.
    if TURN:
        top_z = front.box_of(parts.values())[1].z
        pivot = bpy.data.objects.new('turn', None)
        bpy.context.collection.objects.link(pivot)
        for o in parts.values():
            o.parent = pivot
        lo, hi = Vector((-1.2, 0, seated.FLOOR - 0.06)), Vector((1.2, 0, top_z + 0.04))
        _, (left, bottom, right, top) = front.ortho(lo, hi, 100 * 2.0, pad=0)
        for k in range(TURN_FRAMES):
            pivot.rotation_euler = (0, 0, math.radians(360 * k / TURN_FRAMES))
            render(f'{out}/turn_{k:02d}.png', 40)
            shrink(f'{out}/turn_{k:02d}.png')
            print('turn', stage, k)
        info['turn'] = {'frames': TURN_FRAMES, 'width': round(s.render.resolution_x / 2.0, 2),
                        'height': round(s.render.resolution_y / 2.0, 2),
                        'pivotX': round((0 - left) * 100, 2),
                        'pivotY': round((top - seated.FLOOR) * 100, 2)}
    return info


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    path = f'{OUT}/parts.json'
    all_info = json.load(open(path)) if os.path.exists(path) else {}
    for stage in STAGES:
        out = f'{OUT}/stage{stage}'
        os.makedirs(out, exist_ok=True)
        old = all_info.get(str(stage), {})
        all_info[str(stage)] = stage_parts(stage, out)
        if not TURN and 'turn' in old:
            all_info[str(stage)]['turn'] = old['turn']
        with open(path, 'w') as f:
            json.dump(all_info, f, indent=1, sort_keys=True)
        print('stage done', stage)
