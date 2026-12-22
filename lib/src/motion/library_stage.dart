import 'package:gerak/tools.dart' show MotionInputs, motionScene;
import 'package:gerak_flutter/gerak_flutter.dart';

import '../features/moko/motion/moko_motion.dart';
import 'moves.dart';
import 'queue_motion.dart';
import 'recent_motion.dart';
import '../state/history_store.dart';
import '../state/workout_store.dart';
import 'motion_stage.dart';
import 'shelf_motion.dart';

/// The blank cover's node: after every workout's cover the library can hold.
const blankCover = maxWorkouts;

/// The Library's motion: one engine for the cover flow, Moko on its stage and the split title. The
/// screen reads its nodes by name ([node]); the controller says where the shelf is turned, which
/// cover is lifted, how hard a swipe pulls and where Moko looks.
final class LibraryStage implements MotionStage {
  final FrameClock clock;

  /// Whether this stage made [clock], and so stops it when it goes.
  final bool _ownClock;

  @override
  final bool reduced;

  /// How many covers there are: one for every workout the library can hold (cover `i` is the
  /// workout made `i`th), then the blank cover ([blankCover]).
  final int covers = maxWorkouts + 1;

  final WidgetWriter _widgets = WidgetWriter();
  @override
  late final Engine<GerakNode> engine = createEngine(
    clock: clock,
    writer: _widgets,
  );
  final Map<String, GerakNode> _nodes = {};

  late final MotionInputs _shelf;
  late final MokoInputs _moko;
  late final MotionInputs _recent;

  /// Whether Moko is on (see `features/moko`); while it is off, Moko's inputs do nothing.
  final bool moko;

  LibraryStage({FrameClock? clock, required this.reduced, this.moko = false})
    : _ownClock = clock == null,
      clock = clock ?? FrameClock() {
    final scene = motionScene<GerakNode>(engine, (name, _) => node(name));
    _shelf = shelfWith(scene, covers: covers, calm: reduced);
    _moko = moko ? mokoWith(scene, calm: reduced) : MokoInputs.asleep();
    _recent = recentWith(scene, cards: shelfSessions, calm: reduced);
    // The Library stands still under no sheet from the start.
    _recentBehind;
    // The mini player's room rests at none from the start.
    _mini;
    // On the Library Moko stands breathing, bar down, watching the covers go by.
    _moko.rest();
    engine
        .element(node('edit button'), editShown(0))
        .run(
          onValue,
          editShown,
          time: engine.smooth(_edit, stiffness: 300, damping: 22),
        );
    engine
        .element(node('undo bar'), undoBarShown(0))
        .run(
          onValue,
          (double t) => undoBarShown(t, calm: reduced),
          time: engine.smooth(_undo, stiffness: 260, damping: 24),
        );
  }

  late final _mini = _miniShift();

  /// How far the Library has made room for the mini player, 0 none and 1 all of it. The bar and
  /// what stands above it only shift: nothing is laid out again, so no cover's picture is taken
  /// again while a cover flies.
  Value _miniShift() {
    final shown = engine.value(0);
    final time = engine.smooth(shown, stiffness: 260, damping: 28);
    for (final (name, pose) in [
      ('mini bar', (double t) => miniBarShown(t, calm: reduced)),
      ('mini lift', (double t) => {'y': -miniRoom * t}),
      ('mini lift covers', (double t) => {'y': -miniRoom / 2 * t}),
    ]) {
      engine.element(node(name), pose(0)).run(onValue, pose, time: time);
    }
    return shown;
  }

  /// The mini player comes up along the bottom, or goes, what stands above it making room; with
  /// [now], at once: only while the Library isn't seen. Reduced motion always cuts.
  void mini(bool shown, {bool now = false}) =>
      _mini.set(shown ? 1 : 0, jump: now || reduced);

  late final _edit = engine.value(0);
  late final _undo = engine.value(0);

  /// The held cover's Edit button rises into view, or sinks away.
  void edit(bool shown) => _edit.set(shown ? 1 : 0);

  @override
  GerakNode node(String name) =>
      _nodes.putIfAbsent(name, () => GerakNode(name: name));

  /// Cover [cover]'s node.
  GerakNode cover(int cover) => node('cover $cover');

  /// Puts cover [cover] at place [s] on the drum, 0 at the front.
  void place(int cover, double s) => _shelf['place']!(cover.toDouble(), s);

  /// Puts cover [cover] at place [s] at once, with no glide: only where it is not seen.
  void put(int cover, double s) => _shelf['put']!(cover.toDouble(), s);

  /// Lifts cover [cover] off the drum to be moved, or sets it back.
  void lift(int cover, bool up) =>
      _shelf['lift']!(cover.toDouble(), up ? 1.0 : 0.0);

  /// Cover [cover] falls off the drum and fades ([out]), or rises back; with [now], at once.
  void gone(int cover, bool out, {bool now = false}) =>
      _shelf[now ? 'gone now' : 'gone']!(cover.toDouble(), out ? 1.0 : 0.0);

  /// The bar that offers to bring a deleted workout back rises into view, or sinks away.
  void undoShown(bool shown) => _undo.set(shown ? 1 : 0);

  /// The covers lean round by [degrees] as a swipe pulls them; 0 lets them stand again.
  void lean(double degrees) => _shelf['lean']!(degrees);

  /// Moko looks to the side, -1 left to 1 right, or ahead at 0.
  void look(double dir) => _moko.look(dir);

  /// Moko cheers: a cover was put down in its new place.
  void cheer([double after = 0]) => _moko.cheer(after);

  /// Recently played card [card] stands at [place] at once: only where it isn't seen yet.
  void recentPut(int card, int place) =>
      _recent['put']!(card.toDouble(), place.toDouble());

  /// Recently played card [card] glides to [place], [after] ms from now.
  void recentMove(int card, int place, double after) =>
      _recent['move']!(card.toDouble(), place.toDouble(), after);

  /// Recently played card [card] slides on at [place], [after] ms from now.
  void recentEnter(int card, int place, double after) =>
      _recent['enter']!(card.toDouble(), place.toDouble(), after);

  /// A past session's sheet's way up, 0 shut and 1 open, which the sheet binds its route to.
  late final Value recentShare = engine.value(0);

  // Built once: the Library steps back as the sheet comes up, finger included.
  late final GerakElement<GerakNode> _recentBehind =
      engine.element(node('recent behind'), queueBehindPose(0))..run(
        onValue,
        (double t) => queueBehindPose(t, calm: reduced),
        time: recentShare,
      );
  late final SheetCascade<GerakNode> _recentRows = SheetCascade(
    engine,
    node,
    'recent row',
    calm: reduced,
  );

  /// A past session's details have just opened in their sheet, [now] of the way up, its route
  /// bound to [recentShare]: the Library steps back as it comes up, and the details' first [rows]
  /// rows come in one after another once it is nearly up, and gather away as the finger pulls it
  /// down. Returns what stops the wait for the sheet to be nearly up.
  void Function() recentOpened(double now, int rows) {
    _recentBehind;
    final order = [for (var i = 0; i < rows; i++) i];
    _recentRows.follow(recentShare, order);
    return _recentRows.arrive(recentShare, now: now, order: order);
  }

  /// The engine stops for good and closes its writer; then the clock stops, if this stage made it.
  void dispose() {
    engine.dispose();
    if (_ownClock) clock.stop();
  }
}

/// The mini player's height, and the room it takes at the Library's bottom with the gap under it,
/// in px.
const miniBarHeight = 64.0;
const miniBarGap = 12.0;
const miniRoom = miniBarHeight + miniBarGap;

/// The mini player, risen by [t] (0 below, out of sight; 1 in place).
Pose miniBarShown(double t, {bool calm = false}) => {
  'y': calm ? 0 : miniRoom * (1 - t),
  'opacity': t.clamp(0, 1),
};

/// The bar that brings a deleted workout back, risen by [t] (0 below, out of sight; 1 in place).
Pose undoBarShown(double t, {bool calm = false}) => {
  'y': calm ? 0 : 30 * (1 - t),
  'opacity': t.clamp(0, 1),
};

/// The Edit button over a held cover, risen by [t] (0 sunk out of sight, 1 in place).
Pose editShown(double t) => {'y': 14 * (1 - t), 'opacity': t.clamp(0, 1)};
