import 'package:gerak/gerak.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

import 'moves.dart';

/// How far a row rises as it comes in, and sinks as the sheet is pulled down, in px.
const rowRise = 40.0;

/// How long one row takes to come in, and how long each next row waits behind the one above it,
/// in ms.
const rowInMs = 380.0;
const rowGapMs = 65.0;

/// How far up the sheet is when its rows start coming in: near the top, so they come in where
/// they can be seen, after the sheet's own slide rather than inside it.
const rowsArriveAt = 0.8;

/// How much of the sheet's way down the rows take to gather away as the finger pulls it: the
/// first stretch of a drag, so a short pull shows them going.
const rowsHoldSpan = 0.35;

/// A row before it comes in: unseen, a little low.
const rowOut = <String, double>{'opacity': 0, 'y': rowRise};

/// Row [place] of [count] (its place down the sheet, from 0) when the sheet is [t] of the way up,
/// as the finger pulls it: all in at the top; over the first [rowsHoldSpan] of the way down the
/// rows fade and sink, the bottom one first, and they come back the same way if the sheet springs
/// back up. With [calm] they only fade, all together.
Pose rowHoldPose(double t, int place, int count, {bool calm = false}) {
  final g = ((1 - t) / rowsHoldSpan).clamp(0.0, 1.0);
  if (calm) return {'opacity': 1 - g, 'y': 0};
  // Each row gathers over half the stretch; the bottom row starts at once, the top one last.
  final from = count <= 1 ? 0.0 : (count - 1 - place) / (count - 1) * 0.5;
  final k = ((g - from) / 0.5).clamp(0.0, 1.0);
  final e = 1 - (1 - k) * (1 - k);
  return {'opacity': 1 - e, 'y': rowRise * e};
}

/// Row [place]'s way in, once the sheet is nearly up: it waits its turn, then fades in and rises
/// into place over [rowInMs].
final _rowIn = Move<int>((t, _, place, _) {
  final at = place * rowGapMs;
  if (t > at + rowInMs + 40) return null;
  final u = ((t - at) / rowInMs).clamp(0.0, 1.0);
  final e = 1 - (1 - u) * (1 - u) * (1 - u);
  return {'opacity': e, 'y': rowRise * (1 - e)};
}, name: 'row in');

/// A sheet's rows: each has two nodes, one inside the other. `<name> i` follows the sheet's way up
/// as the finger drags it (see [rowHoldPose]); `<name> i in` is the row's own way in, a cascade
/// that plays once each time the sheet opens (see [arrive]). Their opacities multiply, so
/// neither fights the other.
final class SheetRows<N> {
  final bool calm;
  final Engine<N> _engine;
  final N Function(String name) _node;
  final String _name;
  final bool layout;
  final Map<int, GerakElement<N>> _holds = {};
  final Map<int, GerakElement<N>> _ins = {};

  SheetRows(
    this._engine,
    this._node,
    this._name, {
    this.calm = false,
    this.layout = false,
  });

  /// Row [i]'s outer element, which follows the sheet.
  GerakElement<N> hold(int i) => _holds.putIfAbsent(i, () {
    final element = _engine.element(_node('$_name $i'), rowHoldPose(0, 0, 1));
    if (layout) element.lane('layout', mode: LaneMode.add, order: 1);
    return element;
  });

  GerakElement<N> _in(int i) =>
      _ins.putIfAbsent(i, () => _engine.element(_node('$_name $i in'), rowOut));

  /// Ties the rows to [share], the sheet's way up, with row `order[i]` the i-th row down the
  /// sheet. Not smoothed: the sheet's own animation, or the finger, leads.
  void follow(Value share, List<int> order) {
    for (final (place, row) in order.indexed) {
      hold(row).run(
        onValue,
        (double t) => rowHoldPose(t, place, order.length, calm: calm),
        time: share,
      );
    }
  }

  /// The sheet has just opened, [now] of the way up: the rows wait unseen, and come in one after
  /// another, top first, once [share] reaches [rowsArriveAt]; only once, so a sheet that springs
  /// back up after a drag doesn't play it again. Returns what stops the wait.
  void Function() arrive(Value share, double now, List<int> order) {
    if (calm) {
      for (final row in order) {
        _in(row)
          ..cut()
          ..run(jumpTo, const {'opacity': 1.0, 'y': 0.0});
      }
      return () {};
    }
    for (final row in order) {
      _in(row)
        ..cut()
        ..run(jumpTo, rowOut);
    }
    void play() {
      for (final (place, row) in order.indexed) {
        _in(row).run(_rowIn, place);
      }
    }

    if (now >= rowsArriveAt) {
      play();
      return () {};
    }
    late final void Function() off;
    var done = false;
    off = _engine.cross(share, rowsArriveAt, (direction) {
      if (done || direction != Direction.forward) return;
      done = true;
      play();
      off();
    });
    return () {
      if (!done) off();
    };
  }
}

/// The page behind the sheet when it is [t] of the way up: it gives way, rising a little as the
/// sheet comes up under it. Not smaller: a scale would close the gaps between its parts. With
/// [calm] it stays where it is.
Pose queueBehindPose(double t, {bool calm = false}) {
  final k = calm ? 0.0 : t.clamp(0.0, 1.0);
  return {'y': -18 * k};
}

/// The queue, for `dart run gerak_flutter:check`: four rows; see [queueWith].
MotionInputs queue<N>(MotionScene<N> scene) => queueWith(scene, rows: 4);

/// The queue's motion. The sheet itself is Flutter's own bottom sheet; this moves what is in it
/// and behind it, following the sheet's way up (`share`, 0 shut to 1 open) as it opens, closes
/// or is dragged by the finger.
///
/// - `queue behind` is Now playing under the sheet (see [queueBehindPose]).
/// - `queue row i` is exercise i (in the workout's order) as a row of the sheet: it follows the
///   sheet as the finger pulls it down (see [rowHoldPose]). Its `layout` lane is where
///   `relayout` glides it when the rows change places.
/// - `queue row i in` is the row's way in, inside it: once the sheet is nearly up, the rows
///   come in one after another (see [SheetRows.arrive]).
/// - `queue row i swipe` is the row's face, which follows the finger sideways.
///
/// The inputs:
/// - `open(share)`: the sheet's way up, for the check (the app follows the sheet's own route
///   instead, see [QueueMotion.follow]).
/// - `drag(row, dx)`: row [row]'s face is dragged sideways by dx px; it follows, and springs
///   back at 0.
MotionInputs queueWith<N>(
  MotionScene<N> scene, {
  required int rows,
  bool calm = false,
}) {
  final motion = QueueMotion(scene, rows: rows, calm: calm);
  final share = scene.engine.value(0);
  final order = [for (var i = 0; i < rows; i++) i];
  motion.follow(share, order: order);
  motion.arrive(share, now: 0, order: order);
  return {
    'open': (double t) => share.set(t, jump: true),
    'drag': (double row, double dx) => motion.drag(row.round(), dx),
  };
}

/// The queue's elements, kept so the sheet can tie them to its own route each time it opens.
final class QueueMotion<N> {
  final bool calm;
  final Engine<N> _engine;
  final GerakElement<N> behind;
  final SheetRows<N> _rows;

  /// Each row's outer element, whose `layout` lane `relayout` glides.
  final List<GerakElement<N>> rows;
  final List<Value> _swipes;

  factory QueueMotion(
    MotionScene<N> scene, {
    required int rows,
    bool calm = false,
  }) => QueueMotion._(
    scene,
    SheetRows(scene.engine, scene.node, 'queue row', calm: calm, layout: true),
    rows: rows,
    calm: calm,
  );

  QueueMotion._(
    MotionScene<N> scene,
    this._rows, {
    required int rows,
    required this.calm,
  }) : _engine = scene.engine,
       behind = scene.engine.element(
         scene.node('queue behind'),
         queueBehindPose(0),
       ),
       rows = [for (var i = 0; i < rows; i++) _rows.hold(i)],
       _swipes = [for (var i = 0; i < rows; i++) scene.engine.value(0)] {
    for (var i = 0; i < rows; i++) {
      _engine
          .element(scene.node('queue row $i swipe'), const {'x': 0})
          .run(
            onValue,
            (double dx) => {'x': dx},
            time: _engine.smooth(
              _swipes[i],
              stiffness: calm ? 420 : 520,
              damping: calm ? 42 : 30,
            ),
          );
    }
  }

  /// Ties Now playing and the rows to [share], the sheet's way up, with row `order[i]` the
  /// i-th row down the sheet. Not smoothed: the sheet's own animation, or the finger, leads.
  void follow(Value share, {required List<int> order}) {
    behind.run(
      onValue,
      (double t) => queueBehindPose(t, calm: calm),
      time: share,
    );
    _rows.follow(share, order);
  }

  /// The sheet has just opened, [now] of the way up: its rows come in one after another once it
  /// is nearly up. Returns what stops the wait; see [SheetRows.arrive].
  void Function() arrive(
    Value share, {
    required double now,
    required List<int> order,
  }) => _rows.arrive(share, now, order);

  /// Row [row]'s face is dragged sideways by [dx] px; at 0 it springs back.
  void drag(int row, double dx) => _swipes[row].set(dx);
}
