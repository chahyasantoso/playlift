import 'package:gerak_flutter/gerak_flutter.dart';

import 'editor_motion.dart';
import 'motion_stage.dart';
import 'moves.dart';

/// The editor's motion: the cover turning over as its colour changes, the add panel sliding up,
/// and each track row gliding to its place, lifting to be moved, swiping out, or dropping in.
///
/// Rows come and go as the draft changes, so each row's motion is made when the row first shows
/// ([row]), under a name of its own that is never used again: a row swiped out keeps moving on
/// its own nodes while a new row for the same exercise drops in.
final class EditorStage implements MotionStage {
  final FrameClock clock;
  final bool _ownClock;

  @override
  final bool reduced;

  final WidgetWriter _widgets = WidgetWriter();
  @override
  late final Engine<GerakNode> engine = createEngine(
    clock: clock,
    writer: _widgets,
  );
  final Map<String, GerakNode> _nodes = {};

  final Map<String, ({String name, RowValues values})> _rows = {};
  var _made = 0;

  late final _flips = engine.value(0);
  late final _panel = engine.value(0);
  late final _ideas = engine.value(1);

  EditorStage({FrameClock? clock, required this.reduced})
    : _ownClock = clock == null,
      clock = clock ?? FrameClock() {
    engine
        .element(node('editor cover'), coverFlipped(0))
        .run(
          onValue,
          coverFlipped,
          time: engine.smooth(_flips, stiffness: 120, damping: 14),
        );
    engine
        .element(node('add panel'), panelAt(0, calm: reduced))
        .run(
          onValue,
          (double t) => panelAt(t, calm: reduced),
          time: engine.smooth(_panel, stiffness: 260, damping: 26),
        );
    engine
        .element(node('name ideas'), ideasShown(1))
        .run(
          onValue,
          ideasShown,
          time: engine.smooth(_ideas, stiffness: 260, damping: 26),
        );
  }

  /// The name ideas fade in while the name is empty, and out once it has letters; [now] for
  /// how it opens, with no fade.
  void ideas(bool shown, {bool now = false}) =>
      _ideas.set(shown ? 1 : 0, jump: now);

  @override
  GerakNode node(String name, {String? label}) =>
      _nodes.putIfAbsent(name, () => GerakNode(name: label ?? name));

  /// The name of row [id]'s motion, made at place [place] the first time it is asked for;
  /// [dropping] for a row just added, which drops in.
  String row(String id, {required int place, bool dropping = false}) {
    final made = _rows[id];
    if (made != null) return made.name;
    final name = 'row ${_made++}';
    final values = rowWith(
      engine,
      // Every row's motion carries the same label, so checks can speak of rows as one.
      node(name, label: 'row'),
      node('$name slide', label: 'row slide'),
      y: place * rowHeight,
      calm: reduced,
      dropping: dropping,
    );
    _rows[id] = (name: name, values: values);
    return name;
  }

  /// Row [id] glides to its place [place].
  void place(String id, int place) =>
      _rows[id]?.values.y.set(place * rowHeight);

  /// Row [id] follows a finger to [y] px down the list.
  void follow(String id, double y) => _rows[id]?.values.y.set(y);

  /// Row [id] lifts to be moved, or sets down.
  void lift(String id, bool up) => _rows[id]?.values.lift.set(up ? 1 : 0);

  /// Row [id] is swiped [x] px sideways.
  void swipe(String id, double x) => _rows[id]?.values.x.set(x);

  /// Row [id] is swiped out to the left and goes; [gone] is called once it is out of sight.
  void swipeOut(String id, void Function() gone) {
    final made = _rows.remove(id);
    if (made == null) return gone();
    made.values.x.set(-swipeOutPx);
    // A stand-in holds until the slide is out, then lets the row go.
    final stand = GerakNode(
      name: '${made.name} out',
      onRemoved: (node) {
        node.dispose();
        gone();
      },
    );
    engine.element(stand, const {'opacity': 1}).removeWith(rowGone, rowOutMs);
  }

  /// The cover has turned [flips] times, once for each colour change.
  void flip(int flips) => _flips.set(flips.toDouble());

  /// The add panel slides up, or back down.
  void panel(bool open) => _panel.set(open ? 1 : 0);

  /// The engine stops for good and closes its writer; then the clock stops, if this stage made it.
  void dispose() {
    engine.dispose();
    if (_ownClock) clock.stop();
  }
}
