import 'dart:math' as math;

import 'package:gerak/gerak.dart';

/// How long a typed letter takes to drop in, and a deleted one to fall away, in ms.
const typedMs = 520.0;
const typedOutMs = 300.0;

/// A typed letter drops into the text from above, swinging a little, and lands with a bounce;
/// calm, it only fades in.
final typedIn = Move<bool>((t, _, calm, _) {
  final ms = calm ? 180.0 : typedMs;
  if (t >= ms + 1) return null;
  final u = (t / ms).clamp(0.0, 1.0);
  if (calm) return {'opacity': u};
  // A damped bounce: down past its place, back up, and still.
  final fall = 1 - math.exp(-6 * u) * math.cos(9 * u);
  return {
    'y': -46 * (1 - fall),
    'rotate': -14 * math.exp(-5 * u) * math.cos(7 * u),
    'opacity': (u * 4).clamp(0.0, 1.0),
  };
}, name: 'typed in');

/// A deleted letter falls away, tipping over and fading; calm, it only fades.
final typedOut = Move<bool>((t, start, calm, _) {
  final ms = calm ? 140.0 : typedOutMs;
  if (t >= ms + 1) return null;
  final u = (t / ms).clamp(0.0, 1.0);
  if (calm) return {'opacity': 1 - u};
  final from = start.pose['y'] ?? 0;
  return {'y': from + 40 * u * u, 'rotate': 35 * u, 'opacity': 1 - u};
}, name: 'typed out');

/// A typed letter before it drops in: above its place and unseen; calm, only unseen.
Pose typedFrom({bool calm = false}) =>
    calm ? const {'opacity': 0} : const {'y': -46, 'opacity': 0};

/// How a typed text's letters come and go: [from] is a new letter's pose before [letterIn] runs,
/// and [letterOut] takes a deleted one away. Each gets whether motion is reduced. [letterOut]
/// should start from the letter's pose as it is, since a letter can go while still coming in.
typedef TypedMoves = ({
  Pose Function({bool calm}) from,
  Move<bool> letterIn,
  Move<bool> letterOut,
});

/// The letters drop in on a bounce and tip over as they fall away.
final TypedMoves typedMoves = (
  from: typedFrom,
  letterIn: typedIn,
  letterOut: typedOut,
);
