import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

import 'moves.dart';
import 'queue_motion.dart';

/// A track row's height in the editor, in px: each row's place is its number times this.
const rowHeight = 104.0;

/// How far a row is swiped before it goes, in px; and how far it slides out when it does.
const swipeAway = 120.0;
const swipeOutPx = 440.0;

/// How long a removed row takes to slide out, in ms.
const rowOutMs = 280.0;

/// How long a typed letter takes to drop in, and a deleted one to fall away, in ms.
const typedMs = 520.0;
const typedOutMs = 300.0;

/// A typed letter drops into the name from above, swinging a little, and lands with a bounce;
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

/// A new row drops into the list from just above its place and settles; calm, it only fades in.
final rowIn = Move<bool>((t, _, calm, _) {
  final ms = calm ? 200.0 : 560.0;
  if (t >= ms + 1) return null;
  final u = (t / ms).clamp(0.0, 1.0);
  if (calm) return {'opacity': u};
  final fall = 1 - math.exp(-5.5 * u) * math.cos(8 * u);
  return {
    'y': -36 * (1 - fall),
    'scale': 0.92 + 0.08 * fall,
    'opacity': (u * 3).clamp(0.0, 1.0),
  };
}, name: 'row in');

/// A removed row holds as it is while its swipe carries it out, then goes.
final rowGone = Move<double>(
  (t, start, ms, _) => t >= ms ? null : start.pose,
  name: 'row gone',
);

/// A row's place in the list as it goes: `y` its top, in px.
Pose rowAt(double y) => {'y': y};

/// A row lifted to be moved: it grows a little and stands out over the others.
Pose rowLifted(double t, {bool calm = false}) => {
  'scale': 1 + (calm ? 0.02 : 0.04) * t,
  'depth': t,
};

/// A row swiped sideways by [x] px: it fades as it goes out.
Pose rowSwiped(double x) => {
  'x': x,
  'opacity': 1 - (x.abs() / swipeOutPx).clamp(0.0, 1.0),
};

/// The editor's cover turned by [flips] half turns' worth of colour changes: each colour change
/// turns it over once on its upright axis.
Pose coverFlipped(double flips) => {'rotateY': 180 * flips};

/// The name ideas under an empty name, faded in by [t] (0 gone, 1 shown).
Pose ideasShown(double t) => {'opacity': t};

/// The values that move one track row: where it is ([y], px), how lifted ([lift], 0 or 1) and
/// how far it is swiped ([x], px).
final class RowValues {
  final Value y;
  final Value lift;
  final Value x;

  const RowValues(this.y, this.lift, this.x);
}

/// One track row's motion on [engine]: [row] glides to its place on a spring, lifts when held,
/// and [slide] (inside it) follows a swipe; a new row drops in ([dropping]).
RowValues rowWith<N>(
  Engine<N> engine,
  N row,
  N slide, {
  required double y,
  bool calm = false,
  bool dropping = false,
}) {
  final at = engine.value(y);
  final lift = engine.value(0);
  final x = engine.value(0);
  engine.element(row, rowAt(y))
    ..lane('lift', mode: LaneMode.add, order: 1)
    ..run(
      onValue,
      rowAt,
      time: engine.smooth(
        at,
        stiffness: calm ? 520 : 320,
        damping: calm ? 46 : 30,
      ),
    )
    ..run(
      onValue,
      (double t) => rowLifted(t, calm: calm),
      lane: 'lift',
      time: engine.smooth(lift, stiffness: 300, damping: 22),
    );
  final swiped = engine.element(slide, rowSwiped(0))
    ..lane('in', mode: LaneMode.add, order: 1)
    ..run(
      onValue,
      rowSwiped,
      time: engine.smooth(x, stiffness: 700, damping: 48),
    );
  if (dropping) swiped.run(rowIn, calm, lane: 'in');
  return RowValues(at, lift, x);
}

/// The editor's rows, for `dart run gerak_flutter:check`: four rows, `at(row, place)` gliding a
/// row to a place, `lift(row, up)` lifting it, `swipe(row, px)` sliding it, and `add()` dropping
/// in a fifth. `sheet(t)` puts Add's sheet [t] of the way up, with five rows in it, as its route
/// would (the finger included); `picked()` takes its third row out, and the rows follow in their
/// new order.
MotionInputs rows<N>(MotionScene<N> scene) {
  final engine = scene.engine;
  final rows = [
    for (var i = 0; i < 4; i++)
      rowWith(
        engine,
        scene.node('row $i'),
        scene.node('row $i slide'),
        y: i * rowHeight,
      ),
  ];
  final flips = engine.value(0);
  engine
      .element(scene.node('editor cover'), coverFlipped(0))
      .run(
        onValue,
        coverFlipped,
        time: engine.smooth(flips, stiffness: 120, damping: 14),
      );
  final share = engine.value(0);
  final sheet = SheetRows(engine, scene.node, 'add row', layout: true);
  final order = [for (var i = 0; i < 5; i++) i];
  sheet
    ..follow(share, order)
    ..arrive(share, 0, order);
  return {
    'at': (double row, double place) =>
        rows[row.round()].y.set(place * rowHeight),
    'lift': (double row, double up) => rows[row.round()].lift.set(up),
    'swipe': (double row, double px) => rows[row.round()].x.set(px),
    'add': () => rowWith(
      engine,
      scene.node('row 4'),
      scene.node('row 4 slide'),
      y: 4 * rowHeight,
      dropping: true,
    ),
    'flip': (double n) => flips.set(n),
    'sheet': (double t) => share.set(t, jump: true),
    'picked': () => sheet.follow(share, [0, 1, 3, 4]),
  };
}
