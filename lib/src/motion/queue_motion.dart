import 'package:gerak/gerak.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

import 'moves.dart';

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
///   sheet as the finger pulls it down (see gerak's [SheetCascade]). Its `layout` lane is where
///   `relayout` glides it when the rows change places.
/// - `queue row i in` is the row's way in, inside it: once the sheet is nearly up, the rows
///   come in one after another (see [SheetCascade.arrive]).
/// - `queue row i swipe` is the row's face, which follows the finger sideways.
///
/// The inputs:
/// - `open(share)`: the sheet's way up, for the check (the app binds the sheet's own route to
///   [QueueMotion.share] instead).
/// - `drag(row, dx)`: row [row]'s face is dragged sideways by dx px; it follows, and springs
///   back at 0.
MotionInputs queueWith<N>(
  MotionScene<N> scene, {
  required int rows,
  bool calm = false,
}) {
  final motion = QueueMotion(scene, rows: rows, calm: calm);
  final order = [for (var i = 0; i < rows; i++) i];
  motion.arrive(now: 0, order: order);
  return {
    'open': (double t) => motion.share.set(t, jump: true),
    'drag': (double row, double dx) => motion.drag(row.round(), dx),
  };
}

/// The queue's elements, built once against [share], the sheet's way up, which the sheet binds
/// its route to each time it opens.
final class QueueMotion<N> {
  final bool calm;
  final Engine<N> _engine;

  /// The sheet's way up, 0 shut and 1 open, which everything here follows.
  final Value share;
  final GerakElement<N> behind;
  final SheetCascade<N> _rows;

  /// Each row's outer element, whose `layout` lane `relayout` glides.
  final List<GerakElement<N>> rows;
  final List<Value> _swipes;

  factory QueueMotion(
    MotionScene<N> scene, {
    required int rows,
    bool calm = false,
  }) => QueueMotion._(
    scene,
    SheetCascade(scene.engine, scene.node, 'queue row', calm: calm, layout: true),
    rows: rows,
    calm: calm,
  );

  QueueMotion._(
    MotionScene<N> scene,
    this._rows, {
    required int rows,
    required this.calm,
  }) : _engine = scene.engine,
       share = scene.engine.value(0),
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
    behind.run(
      onValue,
      (double t) => queueBehindPose(t, calm: calm),
      time: share,
    );
    follow(order: [for (var i = 0; i < rows; i++) i]);
  }

  /// The rows follow [share] in a new order, row `order[i]` the i-th row down the sheet. Not
  /// smoothed: the sheet's own animation, or the finger, leads.
  void follow({required List<int> order}) => _rows.follow(share, order);

  /// The sheet has just opened, [now] of the way up: its rows come in one after another once it
  /// is nearly up. Returns what stops the wait; see [SheetCascade.arrive].
  void Function() arrive({required double now, required List<int> order}) =>
      _rows.arrive(share, now: now, order: order);

  /// Row [row]'s face is dragged sideways by [dx] px; at 0 it springs back.
  void drag(int row, double dx) => _swipes[row].set(dx);
}
