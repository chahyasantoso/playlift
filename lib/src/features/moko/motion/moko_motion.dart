import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/rig.dart';
import 'package:gerak/tools.dart'
    show Input, Input0, MotionInputs, MotionScene, inputsOf;

/// Moko's size on screen, in px, with its origin in the middle of this box.
const mokoWidth = 210.0;
const mokoHeight = 176.0;

/// Where Moko's shoulders are, from the middle of its body, in px.
const shoulderX = 46.0;
const shoulderY = -16.0;

/// How long each bone of an arm is, in px.
const boneLength = 31.0;

/// How far each hand grips from the middle of the bar, in px.
const gripX = 38.0;

/// The bar's height at the bottom of a rep and at its top, in px from the middle of the body.
const barLow = 36.0;
const barHigh = 8.0;

/// How long a rep takes: the lift, then the lowering, in ms.
const liftMs = 260.0;
const lowerMs = 340.0;

/// The most reps Moko shows for one set: a longer set still logs every rep, but Moko does no
/// more than these, so the rest is never kept waiting.
const mokoSetMaxReps = 12;

/// How long Moko takes to do a set of [reps] logged at once, in ms: quick reps that fit in about
/// three and a half seconds, each between 300 and 600 ms. Calm, it is one slow rep.
double mokoSetMs(int reps, {bool calm = false}) {
  if (calm) return _calmSetMs;
  final shown = reps.clamp(1, mokoSetMaxReps);
  return shown * _setRepMs(shown);
}

double _setRepMs(int shown) => (3600 / shown).clamp(300.0, 600.0);
const _calmSetMs = 700.0;

/// How long one rep takes while Moko lifts along with you through a set, in ms.
const liftRepMs = 1500.0;

/// How long Moko takes to put the bar down when a set ends, in ms.
const downMs = 420.0;

/// Moko's inputs, as [mokoWith] gives them: see there for what each does. [MokoInputs.asleep]
/// takes the same calls and does nothing, for while Moko is off.
final class MokoInputs {
  /// One rep.
  final Input0 rep;

  /// A set of that many reps, logged at once.
  final Input<int> set;

  /// A set starts: Moko lifts with you.
  final Input0 lift;

  /// The set is done: the bar comes down.
  final Input0 down;

  /// The bar settles and Moko breathes.
  final Input0 rest;

  /// Moko stops breathing deep.
  final Input0 work;

  /// Moko looks to the side, -1 left to 1 right.
  final Input<double> look;

  /// A hop with the bar, that many ms from now.
  final Input<double> cheer;

  const MokoInputs({
    required this.rep,
    required this.set,
    required this.lift,
    required this.down,
    required this.rest,
    required this.work,
    required this.look,
    required this.cheer,
  });

  /// The same inputs, each doing nothing, so a stage calls them the same way while Moko is off.
  MokoInputs.asleep()
    : rep = const Input0.idle('rep'),
      set = Input.idle('set'),
      lift = const Input0.idle('lift'),
      down = const Input0.idle('down'),
      rest = const Input0.idle('rest'),
      work = const Input0.idle('work'),
      look = Input.idle('look'),
      cheer = Input.idle('cheer');

  /// The inputs by name, for the check tool.
  MotionInputs get inputs =>
      inputsOf([rep, set, lift, down, rest, work, look, cheer]);
}

/// Moko, for `dart run gerak_flutter:check`: see [mokoWith].
MotionInputs moko<N>(MotionScene<N> scene) => mokoWith(scene).inputs;

/// Moko, the creature, lifting a bar. `moko body` is its body (with its legs, belly and face),
/// `moko eyes` its eyes, `moko bar` the bar, and `moko hand L` and `R` its hands on the bar. Each
/// arm is a rig on the body: `moko shoulder`, `moko upper` and `moko lower` with ` L` or ` R`, the
/// two bones solved by two-bone IK to reach the hand, so the arms bend as the bar moves.
///
/// Moko blinks now and then. The inputs:
/// - `rep()`: one rep: the bar curls up and back down, and the body squashes as it lands.
/// - `set(reps)`: a set logged at once: Moko does its reps quickly, one after another, landing
///   each with a squash ([mokoSetMs] says how long that takes).
/// - `lift()`: a set starts: Moko lifts with you, a rep every [liftRepMs], landing each with a
///   soft squash, until `down` or `rest`.
/// - `down()`: the set is done: the bar comes down and the squashing stops ([downMs]).
/// - `rest()`: the bar settles at the bottom and Moko breathes. After a set, call it once the set
///   is done.
/// - `work()`: Moko stops breathing deep, ready for the next set.
/// - `cheer()`: an exercise is done: Moko hops with the bar.
/// - `look(dir)`: Moko looks to the side, -1 left to 1 right, its eyes and body turning that way;
///   0 looks ahead again. It springs there.
///
/// With [calm] (reduced motion) Moko does not blink or breathe, a rep, a rest and a cheer move
/// the bar and body without bounce, and while lifting Moko holds the bar up rather than pumping.
MokoInputs mokoWith<N>(MotionScene<N> scene, {bool calm = false}) {
  final engine = scene.engine;
  final body =
      engine.element(scene.node('moko body'), const {
          'x': 0,
          'y': 0,
          'scaleX': 1,
          'scaleY': 1,
        })
        ..lane('squash', mode: LaneMode.add, order: 1)
        ..lane('breathe', mode: LaneMode.add, order: 2)
        ..lane('hop', mode: LaneMode.add, order: 3)
        ..lane('turn', mode: LaneMode.add, order: 4);
  final eyes = engine.element(scene.node('moko eyes'), const {
    'x': 0,
    'scaleY': 1,
  })..lane('gaze', mode: LaneMode.add, order: 1);
  final gaze = engine.value(0);
  final gazed = engine.smooth(
    gaze,
    stiffness: calm ? 420 : 160,
    damping: calm ? 42 : 18,
  );
  eyes.run(onValue, (double t) => {'x': t * 9}, lane: 'gaze', time: gazed);
  body.run(onValue, (double t) => {'x': t * 4}, lane: 'turn', time: gazed);
  final bar = engine.element(scene.node('moko bar'), const {
    'x': 0,
    'y': barLow,
    'rotate': 0,
  })..lane('hop', mode: LaneMode.add, order: 1);

  Element<N> hand(String side, double dx) => engine.derive(
    scene.node('moko hand $side'),
    [bar],
    (poses) => {'x': (poses[0]['x'] ?? 0) + dx, 'y': poses[0]['y'] ?? barLow},
  );

  void arm(String side, double sign, Element<N> target) {
    final reach = math.sqrt(shoulderX * shoulderX + shoulderY * shoulderY);
    final angle = math.atan2(shoulderY, sign * shoulderX) * 180 / math.pi;
    rig<N>(
      engine,
      body,
      RigSpec<N>(
        joints: [
          Joint(name: 'shoulder', length: reach, rest: angle),
          Joint(name: 'upper', parent: 'shoulder', length: boneLength, rest: 0),
          Joint(name: 'lower', parent: 'upper', length: boneLength, rest: 0),
        ],
        // The elbows bend outward: clockwise on the right, the other way on the left.
        ik: TwoBoneIk<N>(
          upper: 'upper',
          lower: 'lower',
          target: IkFollow<N>(target),
          bend: sign > 0 ? Bend.cw : Bend.ccw,
        ),
      ),
      (joint) => scene.node('moko $joint $side'),
    );
  }

  arm('L', -1, hand('L', -gripX));
  arm('R', 1, hand('R', gripX));

  if (!calm) {
    eyes.run(
      loop(keyframes, ms: 3400),
      const KeyframesParams(
        stops: [
          Keyframe(at: 2900, to: {'scaleY': 1}),
          Keyframe(at: 2960, to: {'scaleY': 0.12}),
          Keyframe(at: 3060, to: {'scaleY': 1}),
        ],
      ),
    );
  }

  return MokoInputs(
    rep: Input0('rep', () {
      bar.run(_rep, calm);
      if (calm) return;
      body.run(
        kick,
        _landing,
        lane: 'squash',
        at: engine.time().current + liftMs + lowerMs * 0.75,
      );
    }),
    set: Input('set', (int reps) {
      final n = reps.clamp(1, mokoSetMaxReps);
      if (calm) {
        bar.run(_set, (reps: 1, ms: _calmSetMs, calm: true));
        return;
      }
      final ms = _setRepMs(n);
      bar.run(_set, (reps: n, ms: ms, calm: false));
      body.run(_landings, (reps: n, ms: ms, calm: false), lane: 'squash');
    }),
    lift: Input0('lift', () {
      if (calm) {
        bar.run(
          easeTo,
          const EaseToParams(to: {'y': barHigh, 'rotate': 0}, ms: 300),
        );
        return;
      }
      bar.run(_lift, liftRepMs);
      body.run(_liftLandings, liftRepMs, lane: 'squash');
    }),
    down: Input0('down', () {
      bar.run(
        easeTo,
        EaseToParams(
          to: const {'y': barLow, 'rotate': 0},
          ms: calm ? 200 : downMs,
        ),
      );
      if (!calm) body.release('squash', ms: 200);
    }),
    rest: Input0('rest', () {
      bar.run(
        easeTo,
        EaseToParams(
          to: const {'y': barLow, 'rotate': 0},
          ms: calm ? 200 : downMs,
        ),
      );
      if (calm) return;
      body.release('squash', ms: 200);
      body.run(
        oscillate,
        const OscillateParams(
          by: {'scaleY': 0.03, 'scaleX': -0.015, 'y': -1.6},
          ms: 2600,
        ),
        lane: 'breathe',
      );
    }),
    work: Input0('work', () {
      if (!calm) body.release('breathe', ms: 400);
    }),
    look: Input('look', (double dir) => gaze.set(dir.clamp(-1, 1))),
    // A hop with the bar wobbling overhead, now or [after] ms from now.
    cheer: Input('cheer', (double after) {
      if (calm) return;
      final at = engine.time().current + after;
      const hop = KickParams(speed: {'y': -620}, stiffness: 260, damping: 13);
      body.run(kick, hop, lane: 'hop', at: at);
      bar.run(kick, hop, lane: 'hop', at: at);
      bar.run(
        keyframes,
        KeyframesParams(
          stops: [
            const Keyframe(at: 0, to: {'rotate': 0}),
            Keyframe(at: 180, to: {'rotate': -9}, ease: Eases.cubicOut),
            Keyframe(at: 420, to: {'rotate': 6}, ease: Eases.cubicInOut),
            Keyframe(at: 640, to: {'rotate': 0}, ease: Eases.cubicOut),
          ],
        ),
        lane: 'hop',
        at: at,
      );
    }),
  );
}

/// One rep of the bar: up from wherever it is to the top, then down to the bottom. Calm, it goes
/// up and down without the snap.
final _rep = Move<bool>((t, start, calm, _) {
  final from = start.pose['y'] ?? barLow;
  if (t >= liftMs + lowerMs) return null;
  if (t < liftMs) {
    final u = t / liftMs;
    final e = calm ? Eases.sineInOut(u) : Eases.cubicOut(u);
    return {'y': from + (barHigh - from) * e};
  }
  final u = (t - liftMs) / lowerMs;
  final e = calm ? Eases.sineInOut(u) : Eases.cubicIn(u);
  return {'y': barHigh + (barLow - barHigh) * e};
}, name: 'rep');

typedef _SetParams = ({int reps, double ms, bool calm});

/// A set done quickly: [_SetParams.reps] reps of the bar, each [_SetParams.ms] long, the first
/// from wherever the bar is. Each lifts in the first 43% of its time and lowers in the rest.
final _set = Move<_SetParams>((t, start, p, _) {
  if (t >= p.reps * p.ms) return null;
  final k = (t / p.ms).floor();
  final u = t / p.ms - k;
  final from = k == 0 ? (start.pose['y'] ?? barLow) : barLow;
  const lift = 0.43;
  if (u < lift) {
    final v = u / lift;
    final e = p.calm ? Eases.sineInOut(v) : Eases.quadInOut(v);
    return {'y': from + (barHigh - from) * e};
  }
  final v = (u - lift) / (1 - lift);
  final e = Eases.sineInOut(v);
  return {'y': barHigh + (barLow - barHigh) * e};
}, name: 'set');

/// The body's squash as a rep lands: a kick down that springs back.
const _landing = KickParams(
  speed: {'scaleY': -2.2, 'scaleX': 1.6, 'y': 120},
  stiffness: 420,
  damping: 14,
);

/// The body's squash as each rep of a set lands: a soft dip, added on top, that eases in and out
/// over 240 ms, so it starts and ends without a step.
final _landings = Move<_SetParams>((t, start, p, _) {
  const dip = 240.0;
  if (t > p.reps * p.ms + dip) return null;
  var s = 0.0;
  for (var i = 1; i <= p.reps; i++) {
    final d = t - i * p.ms + 40;
    if (d < 0 || d > dip) continue;
    final w = math.sin(math.pi * d / dip);
    s += w * w;
  }
  // On an added lane a scale multiplies, so 1 is no change.
  return _fromStart(t, start, s);
}, name: 'landings');

/// Lifting along through a set: a rep every [ms], on and on, the first from wherever the bar is.
/// Each lifts in the first 43% of its time and lowers in the rest, like a set's reps.
final _lift = Move<double>((t, start, ms, _) {
  final k = (t / ms).floor();
  final u = t / ms - k;
  final from = k == 0 ? (start.pose['y'] ?? barLow) : barLow;
  const lift = 0.43;
  if (u < lift) {
    final e = Eases.quadInOut(u / lift);
    return {'y': from + (barHigh - from) * e};
  }
  final e = Eases.sineInOut((u - lift) / (1 - lift));
  return {'y': barHigh + (barLow - barHigh) * e};
}, name: 'lift');

/// The body's soft squash as each rep lands while lifting along, every [ms], on and on.
final _liftLandings = Move<double>((t, start, ms, _) {
  const dip = 240.0;
  // Each rep lands at the end of its time; the dip starts just before.
  final d = (t + 40) % ms;
  var s = 0.0;
  if (t + 40 >= ms && d <= dip) {
    final w = math.sin(math.pi * d / dip);
    s = w * w;
  }
  return _fromStart(t, start, s);
}, name: 'lift landings');

/// A landing's squash of depth [s], eased over its first 160 ms from where the lane was when the
/// run started: a set that cuts in on another set's dip (the next set playing straight after a
/// Log) picks up from it rather than snapping.
Pose _fromStart(double t, Start start, double s) {
  final to = {'scaleY': 1 - 0.06 * s, 'scaleX': 1 + 0.04 * s, 'y': 2.6 * s};
  const blend = 160.0;
  if (t >= blend) return to;
  final e = Eases.cubicOut(t / blend);
  return {
    for (final MapEntry(:key, :value) in to.entries)
      key:
          (start.pose[key] ?? value) + (value - (start.pose[key] ?? value)) * e,
  };
}

