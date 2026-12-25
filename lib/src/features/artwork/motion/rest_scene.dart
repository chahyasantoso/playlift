import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';

import 'actor.dart';
import 'cast.dart';
import 'scene.dart';

const _plateRadius = 112.0;
const _ripples = [168.0, 236.0, 322.0, 430.0];
const _breath = 'breath';
const _breathMs = 4600.0;
const _settleMs = 760.0;

/// Where the rest ring goes round the big button, in the artwork's own px.
typedef RingPlace = ({double x, double y, double r, double width});

/// Rest: the plate stops turning and breathes, and the line flies down to the big button, curls up
/// round it and runs out with the time.
final class RestScene<N> implements ArtScene {
  final Cast<N> _cast;
  final SceneLayer<N> _layer;

  /// What runs on the plate and the line until the rest ends.
  late final List<Pending> _untilOver;

  /// [gone] is the share of the rest used up, 0 to 1.
  RestScene(this._cast, {required RingPlace ring, required Value gone})
    : _layer = _cast.open(Ground.night) {
    final now = _cast.now;
    for (final (i, radius) in _ripples.indexed) {
      _layer.make('ripple $i', RippleActor(i, Ground.night), 9.0 - i, const {
          'x': 0,
          'y': 0,
          'r': 0,
        })
        ..run(
          springTo,
          SpringToParams(to: {'r': radius}, stiffness: 46, damping: 11),
          at: now + 420 + i * 110,
        )
        ..run(
          oscillate,
          OscillateParams(
            by: {'r': 12.0 + 8 * i},
            ms: _breathMs,
            phase: -.07 * i,
          ),
          lane: _breath,
          at: now + _settleMs,
        );
    }
    _cast.plate
      ..turn(on: false)
      ..run(
        springTo,
        const SpringToParams(
          to: {'x': 0, 'y': 0, 'r': _plateRadius, 'squash': 0, 'lean': 0},
          stiffness: 90,
          damping: 13,
        ),
      );
    _cast.line.run(
      springTo,
      SpringToParams(
        to: {
          'x': ring.x,
          'y': ring.y - ring.r,
          'rotate': 360,
          'length': 2 * math.pi * ring.r,
          'span': 2 * math.pi * ring.r,
          'width': ring.width,
          'curl': 1,
          'sag': 0,
          'wave': 0,
        },
        wrap: const {'rotate': 360},
        stiffness: 74,
        damping: 15,
      ),
    );
    _untilOver = [
      _cast.plate.run(
        oscillate,
        const OscillateParams(by: {'r': 6}, ms: _breathMs),
        lane: _breath,
        at: now + _settleMs,
      ),
      Pending([
        _cast.line.run(onValue, (double t) => {'drain': t}, time: gone),
      ]),
    ];
  }

  @override
  void leave() {
    for (final pending in _untilOver) {
      pending.cancel();
    }
    _cast.plate.release(_breath, ms: 200);
    _layer.close();
  }
}
