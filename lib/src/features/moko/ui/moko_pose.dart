import 'package:gerak/gerak.dart' show Pose;

import 'moko_art.dart';

/// How Moko's rig nodes pose each body, worked out in one place so the 2.5D and 3D bodies can't
/// drift apart. A node's `x` and `y` are where its part's pivot is, in px from the Moko box's middle
/// (y down), except the body's and the eyes', which are offsets from where they rest. `rotate` is a
/// bone's angle in degrees, clockwise on screen.

/// One 3D unit, in logical px.
const mokoUnitPx = 100.0;

double _get(Pose pose, String key, double fallback) {
  final v = pose[key];
  return v != null && v.isFinite ? v.toDouble() : fallback;
}

/// How far a part's picture is turned on screen, in degrees, for its node at [pose]: the node's
/// angle less the one the picture was rendered at.
double flatTurnOf(MokoPart part, Pose pose) =>
    _get(pose, 'rotate', part.restDeg) - part.restDeg;

/// The pose that puts part [name]'s 3D node where the rig has it, for gerak_scene's `SceneWriter`,
/// which adds it to the node's rest (the bottom of a rep, as the model was exported). glTF is y
/// up and one unit is [mokoUnitPx], and a clockwise turn on screen is a negative turn about z.
///
/// [body] is the body node's pose: the eyes ride on the body, as they sit inside it in 2.5D.
Map<String, double> scenePoseOf(
  String name,
  MokoPart part,
  Pose pose, {
  required MokoPart bodyPart,
  required Pose body,
}) {
  final bx = _get(body, 'x', 0);
  final by = _get(body, 'y', 0);
  final sx = _get(body, 'scaleX', 1);
  final sy = _get(body, 'scaleY', 1);
  switch (name) {
    case 'body':
      return {
        'x': bx / mokoUnitPx,
        'y': -by / mokoUnitPx,
        'scaleX': sx,
        'scaleY': sy,
      };
    case 'eyes':
      // Where the eyes' pivot lands once the body has moved and squashed about its own pivot.
      final wx =
          bodyPart.atX +
          bx +
          sx * (part.atX + _get(pose, 'x', 0) - bodyPart.atX);
      final wy =
          bodyPart.atY +
          by +
          sy * (part.atY + _get(pose, 'y', 0) - bodyPart.atY);
      return {
        'x': (wx - part.atX) / mokoUnitPx,
        'y': -(wy - part.atY) / mokoUnitPx,
        'scaleX': sx * _get(pose, 'scaleX', 1),
        'scaleY': sy * _get(pose, 'scaleY', 1),
      };
    default:
      return {
        'x': (_get(pose, 'x', part.atX) - part.atX) / mokoUnitPx,
        'y': -(_get(pose, 'y', part.atY) - part.atY) / mokoUnitPx,
        'rotate': -flatTurnOf(part, pose),
      };
  }
}
