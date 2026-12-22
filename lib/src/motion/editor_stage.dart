import 'package:gerak_flutter/gerak_flutter.dart';

import 'editor_motion.dart';
import 'motion_stage.dart';
import 'moves.dart';

/// The editor's motion: the cover turning over as its colour changes, each track row gliding to
/// its place, lifting to be moved, swiping out, or dropping in, and the rows of Add's sheet
/// following the sheet as the queue's do.
///
/// Rows come and go as the draft changes, so each row's motion is made when the row first shows
/// ([row]), under a name of its own that is never used again: a row swiped out keeps moving on
/// its own nodes while a new row for the same exercise drops in.
final class EditorStage implements MotionStage {
  final FrameClock clock;
  final bool _ownClock;

  /// The policy the engine starts with; the page keeps it in step with the phone's setting.
  final MotionPolicy _policy;

  /// Whether motion is reduced: the engine's policy, now.
  @override
  bool get reduced => engine.policy.isReduced;

  final WidgetWriter _widgets = WidgetWriter();
  @override
  late final Engine<GerakNode> engine = createEngine(
    clock: clock,
    writer: _widgets,
    policy: _policy,
  );
  final Map<String, GerakNode> _nodes = {};

  final Map<String, ({String name, RowValues values})> _rows = {};
  var _made = 0;

  late final _flips = engine.value(0);

  /// The rows of Add's sheet, each numbered by [addRow]. Every row's motion carries one label, so
  /// checks can speak of them as one.
  late final SheetCascade<GerakNode> addRows = SheetCascade(
    engine,
    (name) =>
        node(name, label: name.endsWith(' in') ? 'add row in' : 'add row'),
    'add row',
    calm: reduced,
    layout: true,
  );
  final Map<String, int> _addRows = {};

  /// The number of row [key] of Add's sheet among [addRows] (an exercise's id, or a name for the
  /// blank track and the headings): the same each time, and made the first time it is asked for.
  int addRow(String key) => _addRows.putIfAbsent(key, () => _addRows.length);

  late final _form = blankWith(engine, node, calm: reduced);
  late final _undo = engine.value(0);
  late final _ideas = engine.value(1);

  EditorStage({FrameClock? clock, this._policy = MotionPolicy.full})
    : _ownClock = clock == null,
      clock = clock ?? FrameClock() {
    engine
        .element(node('editor cover'), coverFlipped(0))
        .run(
          onValue,
          coverFlipped,
          time: engine.smooth(_flips, spring: springs.spatial.slow),
        );
    engine
        .element(node('name ideas'), ideasShown(1))
        .run(
          onValue,
          ideasShown,
          time: engine.smooth(_ideas, spring: springs.effects.slow),
        );
    engine
        .element(node('own undo bar'), undoBarShown(0))
        .run(
          onValue,
          (double t) => undoBarShown(t, calm: reduced),
          time: engine.smooth(_undo, stiffness: 260, damping: 24),
        );
    _form;
  }

  /// Add's blank track opens into the form of an exercise, or shuts again; [now] at once.
  void formOpen(bool open, {bool now = false}) =>
      _form.set(open ? 1 : 0, jump: now);

  /// The bar with Undo, after an exercise of the user's own is removed, rises or goes.
  void undoShown(bool shown) => _undo.set(shown ? 1 : 0);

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

  /// Add's sheet's way up, 0 shut and 1 open, which the sheet binds its route to.
  late final Value addShare = engine.value(0);

  /// Add's sheet has just opened, [now] of the way up, its route bound to [addShare]: its rows,
  /// `order[i]` the i-th down the sheet, follow it, and come in one after another once it is
  /// nearly up. Returns what stops the wait; see [SheetCascade.arrive].
  void Function() addOpened(double now, List<int> order) {
    addRows.follow(addShare, order);
    return addRows.arrive(addShare, now: now, order: order);
  }

  /// Rows [rows] have just come onto the open sheet's list: they come in as the sheet's rows do.
  void rowsIn(List<int> rows) {
    if (rows.isNotEmpty) addRows.arrive(addShare, now: 1, order: rows);
  }

  /// The engine stops for good and closes its writer; then the clock stops, if this stage made it.
  void dispose() {
    engine.dispose();
    if (_ownClock) clock.stop();
  }
}
