import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

import 'moves.dart';

/// A track row's height in the editor, in px: each row's place is its number times this.
const rowHeight = 104.0;

/// How far a row is swiped before it goes, in px; and how far it slides out when it does.
const swipeAway = 120.0;
const swipeOutPx = 440.0;

/// How long a removed row takes to slide out, in ms.
const rowOutMs = 280.0;

/// How long a new row takes to drop in, in ms.
const rowInMs = 560.0;

/// A new row drops into the list from just above its place and settles; calm, it only fades in.
final rowIn = Move<double>((t, start, full, _) {
  final calm = start.calm;
  final ms = calm ? 200.0 : full;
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

/// The blank track's height at the top of Add's list, and once it is open to make an exercise or to
/// change one (which can't pick reps or time any more), in px.
const blankHeight = 64.0;
const formHeight = 182.0;
const changeHeight = 140.0;

/// How far [t] is from [from] to [to], easing off at both ends: 0 before, 1 after.
double _over(double t, double from, double to) {
  final u = ((t - from) / (to - from)).clamp(0.0, 1.0);
  return u * u * (3 - 2 * u);
}

/// The blank track opened by [t] (0 a row on the list, 1 the form), in place: how far it is on its way
/// from [blankHeight] to the form's, how much of the row's words are left, and how much of the form's parts show.
Pose blankOpened(double t) => {
  'open': t,
  'row': 1 - _over(t, 0, 0.5),
  'form': _over(t, 0.3, 1),
};

/// The list under the blank track as it opens by [t]: it fades back and sinks out of the way.
Pose listBehind(double t) => {'opacity': 1 - _over(t, 0, 0.6), 'y': 24 * t};

/// What shows under the open form (names to pick, Remove), once the list has gone.
Pose underForm(double t) => {'opacity': _over(t, 0.3, 1), 'y': 16 * (1 - t)};

/// Ties the blank track, the list and what is under the form to one number, 0 the list and 1 the
/// form; calm, they change over at once.
Value blankWith<N>(
  Engine<N> engine,
  N Function(String name) node, {
  bool calm = false,
}) {
  final open = engine.value(0);
  final Signal time = calm
      ? open
      : engine.smooth(open, stiffness: 260, damping: 30);
  for (final (name, pose) in [
    ('blank track', blankOpened),
    ('add list', listBehind),
    ('under form', underForm),
  ]) {
    engine.element(node(name), pose(0)).run(onValue, pose, time: time);
  }
  return open;
}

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
      time: engine.smooth(at, spring: springs.spatial.normal),
    )
    ..run(
      posed,
      rowLifted,
      lane: 'lift',
      time: engine.smooth(lift, spring: springs.spatial.normal),
    );
  final swiped = engine.element(slide, rowSwiped(0))
    ..lane('in', mode: LaneMode.add, order: 1)
    ..run(
      onValue,
      rowSwiped,
      time: engine.smooth(x, spring: springs.spatial.fast),
    );
  if (dropping) swiped.run(rowIn, rowInMs, lane: 'in');
  return RowValues(at, lift, x);
}

/// The editor's rows, for `dart run gerak_flutter:check`: four rows, `at(row, place)` gliding a
/// row to a place, `lift(row, up)` lifting it, `swipe(row, px)` sliding it, and `add()` dropping
/// in a fifth. `sheet(t)` puts Add's sheet [t] of the way up, with five rows in it, as its route
/// would (the finger included); `picked()` takes its third row out, and the rows follow in their
/// new order; `form(1)` opens the blank track into its form, and `form(0)` shuts it.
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
        time: engine.smooth(flips, spring: springs.spatial.slow),
      );
  final share = engine.value(0);
  final sheet = SheetCascade(engine, scene.node, 'add row', layout: true);
  final blank = blankWith(engine, scene.node);
  final order = [for (var i = 0; i < 5; i++) i];
  sheet
    ..follow(share, order)
    ..arrive(share, now: 0, order: order);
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
    'form': (double open) => blank.set(open),
  };
}
