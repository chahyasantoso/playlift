"""Puts the 2.5D parts together the way the app's flat Moko does, for a quick proof without the app:
the rig solved for the bar at a given height, each part turned about its pivot by the rig's angle
less the one it was rendered at.

Run: python3 tool/moko/compose.py <assets/moko dir> <out.png> [bar y in px, default 36] [stage...]
"""
import json
import math
import sys

from PIL import Image

SHOULDER = (46.0, -16.0)
BONE = 31.0
GRIP = 38.0
SCALE = 2.5   # the proof's px per logical px
ORDER = ['shadow', 'body', 'eyes', 'upper L', 'upper R', 'lower L', 'lower R', 'bar', 'hand L',
         'hand R']


def solve(sign, bar_y):
    sx, sy = sign * SHOULDER[0], SHOULDER[1]
    tx, ty = sign * GRIP, bar_y
    dx, dy = tx - sx, ty - sy
    d = math.hypot(dx, dy)
    a = math.acos(max(-1, min(1, d / (2 * BONE))))
    base = math.atan2(dy, dx)
    upper = base - a if sign > 0 else base + a
    ex, ey = sx + BONE * math.cos(upper), sy + BONE * math.sin(upper)
    lower = math.atan2(ty - ey, tx - ex)
    return {'upper': (ex, ey, math.degrees(upper)), 'lower': (tx, ty, math.degrees(lower)),
            'hand': (tx, ty, 0.0)}


def compose(folder, stage, bar_y):
    info = json.load(open(f'{folder}/parts.json'))[str(stage)]
    size = (int(260 * SCALE), int(240 * SCALE))
    canvas = Image.new('RGBA', size, (24, 24, 28, 255))
    mid = (size[0] / 2, size[1] * 0.56)
    poses = {'body': (0, 63, 0), 'shadow': (0, 63, 0), 'bar': (0, bar_y, 0)}
    eyes = info['eyes']
    poses['eyes'] = (eyes['atX'], eyes['atY'], 0)
    for sign, side in ((-1, 'L'), (1, 'R')):
        for bone, pose in solve(sign, bar_y).items():
            poses[f'{bone} {side}'] = pose
    for name in ORDER:
        if name not in info:
            continue
        p = info[name]
        im = Image.open(f"{folder}/stage{stage}/{p['file']}").convert('RGBA')
        im = im.resize((round(p['width'] * SCALE), round(p['height'] * SCALE)), Image.LANCZOS)
        x, y, deg = poses[name]
        turn = deg - p['restDeg']
        px, py = p['pivotX'] * SCALE, p['pivotY'] * SCALE
        # Turn about the pivot: pad so the pivot is the middle, then rotate (PIL turns
        # anticlockwise for a positive angle, the app clockwise).
        half = math.ceil(max(px, py, im.width - px, im.height - py)) + 2
        pad = Image.new('RGBA', (half * 2, half * 2), (0, 0, 0, 0))
        pad.alpha_composite(im, (round(half - px), round(half - py)))
        pad = pad.rotate(-turn, resample=Image.BICUBIC)
        at = (round(mid[0] + x * SCALE - half), round(mid[1] + y * SCALE - half))
        canvas.alpha_composite(pad, at)
    return canvas


if __name__ == '__main__':
    folder, out = sys.argv[1], sys.argv[2]
    bar_y = float(sys.argv[3]) if len(sys.argv) > 3 else 36.0
    stages = [int(a) for a in sys.argv[4:]] or [1, 2, 3, 4]
    ims = [compose(folder, s, bar_y) for s in stages]
    sheet = Image.new('RGBA', (sum(i.width for i in ims), ims[0].height))
    x = 0
    for im in ims:
        sheet.alpha_composite(im, (x, 0))
        x += im.width
    sheet.save(out)
