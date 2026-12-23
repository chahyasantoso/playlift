import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart' show GerakMotion;

// gerak's own onValue (a pose as a function of a value's number) and its sheet-row cascade, for
// the motion files that import this.
export 'package:gerak/moves.dart' show SheetCascade, onValue;

/// Playlift's springs, gerak's lively set: `springs.spatial` for what moves, turns or grows and
/// `springs.effects` for what only fades, each `fast`, `normal` or `slow`. A motion with a bounce of
/// its own (the plate's bump, the big button's press, Done's pop) writes it by feel instead.
const springs = GerakMotion.expressiveDefaults;

/// As [onValue], for a pose that is calmer with reduced motion: it is told so by the engine's
/// policy, so it follows the phone's setting even as it changes. The calm pose must set every key
/// the full one does: one it leaves out stays at the last number the full one gave it.
final posed = Move<Pose Function(double t, {bool calm})>(
  (t, start, pose, _) => pose(t, calm: start.calm),
  name: 'posed',
);

/// Parameters for [spin]: the turning speed to reach, in degrees a second, and how long it takes
/// to get there from the speed it had.
typedef SpinParams = ({double rate, double rampMs});

/// The angle kept within one turn, 0 up to 360.
double turned(double degrees) => ((degrees % 360) + 360) % 360;

/// Turns `rotate` at a speed that changes evenly from the one it had to `rate` over `rampMs`, then
/// keeps turning at `rate`. The angle is kept within one turn, so `rotate` steps from 360 back to
/// 0 on purpose (a check lists it as a stepping key). With reduced motion it stops where it is.
///
/// A `rate` of 0 stops the turn upright, at 0: it slows evenly to a stop on the next whole turn
/// at least `rampMs` away, so it always comes to rest the same way up.
final spin = Move<SpinParams>((t, start, params, _) {
  final from = turned(start.pose['rotate'] ?? 0);
  if (start.calm) return t >= 1 ? null : {'rotate': from};
  // A speed past two turns a second is the step from 360 to 0, not a real speed.
  final measured = start.speed['rotate'] ?? 0;
  final r0 = measured.abs() > 720 ? 0.0 : measured;
  final r1 = params.rate;
  final ramp = params.rampMs;
  if (r1 == 0) return _stop(t, from, r0, ramp);
  final ramped = t < ramp ? t : ramp;
  // The angle is the speed's integral: the ramp's part, then the steady part after it.
  final duringRamp =
      r0 * ramped / 1000 + (r1 - r0) * ramped * ramped / (2 * ramp * 1000);
  final after = t > ramp ? r1 * (t - ramp) / 1000 : 0.0;
  return {'rotate': turned(from + duringRamp + after)};
}, name: 'spin');

Pose? _stop(double t, double from, double r0, double ramp) {
  if (r0 < 20) {
    // Hardly turning: ease round to the top in [ramp].
    if (from == 0) return null;
    if (t >= ramp + 40) return null;
    if (t >= ramp) return const {'rotate': 0};
    final u = t / ramp;
    final e = u < 0.5 ? 4 * u * u * u : 1 - math.pow(-2 * u + 2, 3) / 2;
    return {'rotate': turned(from + (360 - from) * e)};
  }
  // Slowing evenly from r0 to 0 covers r0 * T / 2: pick the next whole turn that leaves T at
  // least [ramp].
  var distance = from == 0 ? 360.0 : 360 - from;
  while (2 * distance * 1000 / r0 < ramp) {
    distance += 360;
  }
  final total = 2 * distance * 1000 / r0;
  if (t >= total + 40) return null;
  if (t >= total) return const {'rotate': 0};
  final angle = from + r0 * t / 1000 - r0 * t * t / (2 * total * 1000);
  return {'rotate': turned(angle)};
}

/// Puts the pose at `to` at once and holds it: for a calm change, after a `cut`.
final jumpTo = Move<Pose>(
  (t, _, to, _) => t <= 40 ? to : null,
  name: 'jump to',
);

/// A bar along the bottom that says what was just done and offers Undo, risen by [t] (0 below, out
/// of sight; 1 in place).
Pose undoBarShown(double t, {bool calm = false}) => {
  'y': calm ? 0 : 30 * (1 - t),
  'opacity': t.clamp(0, 1),
};
