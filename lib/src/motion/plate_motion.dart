import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

import 'moves.dart';

/// How far the plate leans back, in degrees, so it reads as a disc in depth.
const plateTilt = 16.0;

/// How fast the plate turns while you work, in degrees a second.
const workRate = 54.0;

/// How long a flip to the next exercise takes, in ms.
const flipMs = 640.0;

/// The least time between two dips of the plate, in ms.
const _bumpGapMs = 180.0;

/// The plate, for `dart run gerak_flutter:check`: see [plateWith].
MotionInputs plate<N>(MotionScene<N> scene) => plateWith(scene);

/// The weight plate that stands for the playing exercise. `plate` is the plate itself, leaning
/// back under a perspective; `plate spin` is its face inside it, which turns.
///
/// The face stands still until a set plays, turns while it plays and slows to a stop through a
/// rest. The inputs:
/// - `work()`: a set plays: the face speeds up to its working turn.
/// - `rest()`: the face slows to a stop.
/// - `bump()`: a rep was counted: the plate dips and leans in, and springs back.
/// - `flip()`: the next exercise: the plate turns over through 180 degrees, its new face on the
///   back (the screen draws face `n` where `rotateY` is near `n * 180`).
///
/// With [calm] (reduced motion) the face stands still, a rep does not bump the plate, and a flip
/// shows the next face at once.
MotionInputs plateWith<N>(MotionScene<N> scene, {bool calm = false}) {
  final engine = scene.engine;
  final plate = engine.element(scene.node('plate'), const {
    'rotateX': plateTilt,
    'rotateY': 0,
    'scale': 1,
  })..lane('bump', mode: LaneMode.add, order: 1);
  final face = engine.element(scene.node('plate spin'), const {'rotate': 0});
  // The small plate beside the exercise playing in the queue: it spins as the big one does.
  final echo = engine.element(scene.node('queue plate'), const {'rotate': 0});
  var side = 0.0;
  // When the plate last dipped: taps closer than [_bumpGapMs] dip it once, so quick taps do not
  // pile their kicks into one big lurch.
  var bumped = double.negativeInfinity;

  return {
    'work': () {
      if (calm) return;
      for (final plate in [face, echo]) {
        plate.run(spin, (rate: workRate, rampMs: 700.0));
      }
    },
    'rest': () {
      if (calm) return;
      for (final plate in [face, echo]) {
        plate.run(spin, (rate: 0.0, rampMs: 1200.0));
      }
    },
    'bump': () {
      final now = engine.time().current;
      if (calm || now - bumped < _bumpGapMs) return;
      bumped = now;
      plate.run(
        kick,
        const KickParams(
          speed: {'rotateX': 140, 'scale': -0.9},
          stiffness: 520,
          damping: 17,
        ),
        lane: 'bump',
      );
    },
    'flip': () {
      side += 180;
      if (calm) {
        plate
          ..cut()
          ..run(jumpTo, {'rotateX': plateTilt, 'rotateY': side, 'scale': 1.0});
        return;
      }
      plate.run(
        keyframes,
        KeyframesParams(
          stops: [
            Keyframe(
              at: flipMs * 0.45,
              to: {'rotateY': side - 70, 'scale': 0.9, 'rotateX': 28},
              ease: Eases.cubicIn,
            ),
            Keyframe(
              at: flipMs,
              to: {'rotateY': side, 'scale': 1, 'rotateX': plateTilt},
              ease: backEase(amount: 1.4, direction: EaseDirection.outward),
            ),
          ],
        ),
      );
    },
  };
}
