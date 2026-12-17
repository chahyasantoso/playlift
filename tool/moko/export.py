"""Exports Moko at each stage as a .glb for the real-time 3D body.

Each part is its own node under one root called 'moko', placed where it sits at the bottom of a rep,
so a model viewer shows the whole Moko. The app moves the nodes every frame from the same rig
nodes that move the 2.5D parts:

  - glTF is Y up, so the exporter maps Blender (x, y, z) to (x, z, -y). One unit is 100 logical px.
  - A rig node at (x, y) px (y down) puts its part at (x / 100, -y / 100, depth).
  - A rig angle of θ degrees (clockwise on screen) turns the part about Z by -θ, since each part's
    mesh lies along -X from its pivot before it is turned.

It also writes models.json with each part's depth, so the app needn't read it from the file.

Run: python tool/moko/export.py -- <out dir> [stage ...]
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from looks import bpy, reset  # noqa: E402
import seated  # noqa: E402

ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
OUT = ARGS[0] if ARGS else '/tmp/moko'
STAGES = [int(a) for a in ARGS[1:] if a.isdigit()] or [1, 2, 3, 4]

# The most faces each part keeps. A phone draws a few tens of thousands without trouble.
BUDGET = {'body': 14000, 'eyes': 1200, 'bar': 3000}
DEFAULT_BUDGET = 2400


def to_mesh(o):
    """Bakes [o]'s modifiers into a plain mesh."""
    bpy.ops.object.select_all(action='DESELECT')
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    if o.type != 'MESH':
        bpy.ops.object.convert(target='MESH')
    for m in list(o.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)
    return bpy.context.object


def thin(o, budget):
    faces = len(o.data.polygons)
    if faces > budget:
        m = o.modifiers.new('thin', 'DECIMATE')
        m.ratio = budget / faces
        bpy.ops.object.modifier_apply(modifier=m.name)
    return len(o.data.polygons)


def export(stage):
    reset()
    parts, rest = seated.build(stage)
    root = bpy.data.objects.new('moko', None)
    bpy.context.scene.collection.objects.link(root)
    info = {}
    total = 0
    for name in seated.PARTS:
        o = to_mesh(parts[name])
        o.name = name
        total += thin(o, BUDGET.get(name, DEFAULT_BUDGET))
        # Only a bone's turn may stay on its node, as the app overwrites it. Anything else, like the
        # bar being built along another axis, goes into the mesh.
        bpy.ops.object.transform_apply(location=False, rotation=rest[name] == 0, scale=True)
        # Parenting keeps the world transform, so each part stays put and its own transform is its
        # pose at the bottom of a rep.
        o.parent = root
        o.matrix_parent_inverse = root.matrix_world.inverted()
        x, depth, z = o.location
        info[name] = {'depth': round(-depth, 4), 'restDeg': round(rest[name], 3)}
    bpy.ops.object.select_all(action='DESELECT')
    root.select_set(True)
    for name in seated.PARTS:
        bpy.data.objects[name].select_set(True)
    path = f'{OUT}/stage{stage}.glb'
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True,
                              export_yup=True, export_apply=True, export_materials='EXPORT',
                              export_cameras=False, export_lights=False, export_animations=False)
    print(f'stage {stage}: {total} faces, {os.path.getsize(path) // 1024} KB')
    return info


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    path = f'{OUT}/models.json'
    models = json.load(open(path)) if os.path.exists(path) else {}
    for stage in STAGES:
        models[str(stage)] = export(stage)
    models['unitPx'] = 100
    json.dump(models, open(path, 'w'), indent=1, sort_keys=True)
