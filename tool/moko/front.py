"""Front-view lights and cameras for the seated Moko, shared by the proof stills and the parts.

Run: bpy-venv/bin/python tool/moko/front.py -- <out dir> [1 2 3 4] [--quick]
renders each stage put together, from the front, as a proof still.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from looks import ORANGE, Vector, aim, bpy, material, reset  # noqa: E402
import seated  # noqa: E402

ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = ARGS[0] if ARGS else '/tmp/moko'
STAGES = [int(a) for a in ARGS[1:] if a.isdigit()] or [1, 2, 3, 4]

# The middle of what the lights point at: Moko's chest.
TARGET = Vector((0, 0, 0.1))


def lights():
    # Punchy keeps the orange glow orange instead of washing it to peach.
    bpy.context.scene.view_settings.look = 'AgX - Punchy'
    """A soft key from the upper left in front, a cool top and fill, and two rims from behind,
    one orange, that edge Moko's outline. Fixed to Moko, so every part is lit the same way."""
    def area(loc, energy, color, size):
        bpy.ops.object.light_add(type='AREA', location=loc)
        light = bpy.context.object
        light.data.energy = energy
        light.data.color = color[:3]
        light.data.size = size
        aim(light, TARGET)
        return light

    area(TARGET + Vector((-2.0, -3.0, 2.4)), 420, (1.0, 0.96, 0.92), 1.6)
    area(TARGET + Vector((0.2, -0.4, 3.2)), 160, (0.9, 0.92, 1.0), 2.0)
    area(TARGET + Vector((3.0, -2.2, 0.4)), 80, (0.7, 0.8, 1.0), 2.0)
    area(TARGET + Vector((-1.6, 2.6, 1.8)), 900, ORANGE, 0.7)
    area(TARGET + Vector((1.9, 2.4, 1.0)), 380, (0.85, 0.9, 1.0), 0.7)


def ortho(lo, hi, px_per_unit, pad=0.05):
    """An orthographic camera looking along +Y that frames the box [lo]..[hi] in X and Z, at
    [px_per_unit]. Returns the camera and the box it frames (left, bottom, right, top)."""
    left, right = lo.x - pad, hi.x + pad
    bottom, top = lo.z - pad, hi.z + pad
    w, h = right - left, top - bottom
    s = bpy.context.scene
    s.render.resolution_x = max(2, round(w * px_per_unit))
    s.render.resolution_y = max(2, round(h * px_per_unit))
    # Round the box out to whole pixels so a pivot lands where it is.
    w = s.render.resolution_x / px_per_unit
    h = s.render.resolution_y / px_per_unit
    right, top = left + w, bottom + h
    cam = bpy.data.objects.get('front cam')
    if cam is None:
        data = bpy.data.cameras.new('front cam')
        cam = bpy.data.objects.new('front cam', data)
        bpy.context.collection.objects.link(cam)
    cam.data.type = 'ORTHO'
    cam.data.ortho_scale = max(w, h)
    cam.data.clip_start = 0.1
    cam.data.clip_end = 40
    cam.location = ((left + right) / 2, -12, (bottom + top) / 2)
    cam.rotation_euler = (math.radians(90), 0, 0)
    s.camera = cam
    return cam, (left, bottom, right, top)


def box_of(objs):
    lo = Vector((1e9, 1e9, 1e9))
    hi = -lo
    for o in objs:
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            lo = Vector(map(min, lo, w))
            hi = Vector(map(max, hi, w))
    return lo, hi


def floor(catcher=True):
    bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 0, seated.FLOOR))
    f = bpy.context.object
    f.name = 'floor'
    f.data.materials.append(material('floor', (0.006, 0.006, 0.007, 1), rough=0.55))
    f.is_shadow_catcher = catcher
    return f


if __name__ == '__main__':
    for stage in STAGES:
        reset()
        s = bpy.context.scene
        s.render.film_transparent = True
        parts, _ = seated.build(stage)
        lights()
        floor()
        lo, hi = box_of(parts.values())
        lo.z = min(lo.z, seated.FLOOR - 0.1)
        ortho(lo, hi, 300)
        s.render.filepath = f'{OUT}/front_stage{stage}.png'
        bpy.ops.render.render(write_still=True)
        print('rendered', stage)
