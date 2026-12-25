import 'dart:math' as math;

import 'package:gerak/moves.dart';

import 'actor.dart';
import 'cast.dart';
import 'scene.dart';

const _ringRadius = 186.0;
const _ripples = [214.0, 262.0, 322.0, 400.0];

/// An exercise waiting on Play, or the finished workout: the plate stands large in the middle, as a
/// record does, with the line round it.
final class CoverScene<N> implements ArtScene {
  final SceneLayer<N> _layer;

  CoverScene(Cast<N> cast, {required Ground ground})
    : _layer = cast.open(ground) {
    final now = cast.now;
    for (final (i, radius) in _ripples.indexed) {
      _layer
          .make('ripple $i', RippleActor(i, ground), 9.0 - i, {
            'x': 0,
            'y': 0,
            'r': radius * .7,
          })
          .run(
            springTo,
            SpringToParams(to: {'r': radius}, stiffness: 60, damping: 11),
            at: now + 200 + i * 90,
          );
    }
    cast.plate
      ..turn(on: false)
      ..run(
        springTo,
        const SpringToParams(
          to: {...coverPlate, 'squash': 0, 'lean': 0},
          stiffness: 105,
          damping: 15,
        ),
      );
    cast.line.run(
      springTo,
      const SpringToParams(
        to: {
          'x': 0,
          'y': -_ringRadius,
          'rotate': 360,
          'length': 2 * math.pi * _ringRadius,
          'span': 2 * math.pi * _ringRadius,
          'width': 10,
          'curl': 1,
          'sag': 0,
          'wave': 0,
          'drain': 0,
        },
        wrap: {'rotate': 360},
        stiffness: 70,
        damping: 14,
      ),
    );
  }

  @override
  void leave() => _layer.close();
}
