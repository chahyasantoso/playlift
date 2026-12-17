/// The first-run guide on Now playing, as poses over its own time in ms: a ghost finger taps a
/// ghost Play over the real one (Moko lifts), then Done (the set logs, Moko puts the bar down),
/// the rest ring fills, and the next set plays by itself. A last caption says to tap anywhere.
///
/// Its nodes, which `guide layer` (the scrim and all, faded in and out apart from this) holds:
/// - `guide caption`: `opacity` and `y`, and `step`, which caption shows (0 to 3);
/// - `guide ghost`: the ghost button, `face` (0 Play, 1 Done, 2 the rest ring), `fill` (how much
///   of the rest has gone, 0 to 1) and `scale`;
/// - `guide finger`: `x` and `y` from the button's centre, `scale` and `opacity`.
///
/// With [calm] (reduced motion) the finger doesn't travel or press, it only shows and goes, and
/// the ghost changes face without a pop.
library;

import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';

/// How long the guide runs before it waits on the last caption, in ms.
const guideMs = 6200.0;

/// When Moko lifts, puts the bar down, lifts again for the autoplayed set, and puts it down at
/// the end, in the guide's ms.
const guideLiftAt = 1100.0;
const guideDownAt = 3300.0;
const guideAutoplayAt = 5100.0;
const guideRestAt = 6000.0;

/// When each caption takes over.
const _captionAt = [0.0, 2400.0, 3300.0, 5900.0];

/// The finger's taps: on Play, then on Done.
const _tapAt = [1000.0, 3200.0];

double _ease(double t) => Eases.cubicOut(t.clamp(0.0, 1.0));

double _between(double ms, double from, double to) =>
    ((ms - from) / (to - from)).clamp(0.0, 1.0);

/// The caption at [ms]: each swaps in by dipping out and back, rising a little as it comes.
Pose captionPose(double ms, {bool calm = false}) {
  var step = 0;
  for (var i = 0; i < _captionAt.length; i++) {
    if (ms >= _captionAt[i]) step = i;
  }
  final since = ms - _captionAt[step];
  // The new caption comes in over 260 ms; the old one went in the 140 ms before it.
  final next = step + 1 < _captionAt.length
      ? _captionAt[step + 1]
      : double.infinity;
  final leaving = next.isFinite ? _between(ms, next - 140, next) : 0.0;
  final coming = _ease(since / 260);
  final shown = (coming * (1 - leaving)).clamp(0.0, 1.0);
  return {
    'step': step.toDouble(),
    'opacity': shown,
    'y': calm ? 0 : 10 * (1 - coming) - 4 * leaving,
  };
}

/// The ghost button at [ms]: Play, then Done after the first tap, the rest ring after the second,
/// and Done again when the next set autoplays. Each change pops a little.
Pose ghostPose(double ms, {bool calm = false}) {
  final face = ms < _tapAt[0] + 100
      ? 0.0
      : ms < guideDownAt
      ? 1.0
      : ms < guideAutoplayAt
      ? 2.0
      : 1.0;
  final fill = _between(ms, guideDownAt, guideAutoplayAt);
  var scale = 1.0;
  if (!calm) {
    for (final at in [_tapAt[0] + 100, guideDownAt, guideAutoplayAt]) {
      final u = _between(ms, at, at + 320);
      if (u > 0 && u < 1) scale = 1 + 0.08 * math.sin(u * math.pi);
    }
    for (final at in _tapAt) {
      final u = _between(ms, at, at + 150);
      if (u > 0 && u < 1) scale *= 1 - 0.1 * math.sin(u * math.pi);
    }
  }
  return {'face': face, 'fill': fill, 'scale': scale};
}

/// The finger at [ms]: it comes in from low right, taps Play, taps Done, and goes once the rest
/// starts. Offsets are from the button's centre, in px.
Pose fingerPose(double ms, {bool calm = false}) {
  final inShare = _between(ms, 300, 500);
  final outShare = _between(ms, guideDownAt + 300, guideDownAt + 600);
  final opacity = (inShare * (1 - outShare)).clamp(0.0, 1.0);
  if (calm) return {'x': 14, 'y': 22, 'scale': 1, 'opacity': opacity};
  final travel = _ease(_between(ms, 400, 950));
  var scale = 1.0;
  for (final at in _tapAt) {
    final u = _between(ms, at - 80, at + 170);
    if (u > 0 && u < 1) scale = 1 - 0.16 * math.sin(u * math.pi);
  }
  // A small lift and settle between the taps, so it reads as a hand moving.
  final hover = math.sin(_between(ms, 1300, 3000) * math.pi) * 8;
  return {
    'x': 70 + (14 - 70) * travel,
    'y': 110 + (22 - 110) * travel - hover,
    'scale': scale,
    'opacity': opacity,
  };
}
