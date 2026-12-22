import 'package:gerak/tools.dart' show MotionInputs, motionScene;
import 'package:gerak_flutter/gerak_flutter.dart';

import '../features/moko/motion/moko_motion.dart';
import 'moves.dart';
import 'past_details.dart';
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
final class LibraryStage with PastDetails implements MotionStage {
  final FrameClock clock;

  /// Whether this stage made [clock], and so stops it when it goes.
  final bool _ownClock;

  /// The policy the engine starts with; the page keeps it in step with the phone's setting.
  final MotionPolicy _policy;

  /// Whether motion is reduced: the engine's policy, now.
  @override
  bool get reduced => engine.policy.isReduced;

  /// How many covers there are: one for every workout the library can hold (cover `i` is the
  /// workout made `i`th), then the blank cover ([blankCover]).
  final int covers = maxWorkouts + 1;

  final WidgetWriter _widgets = WidgetWriter();
  @override
  late final Engine<GerakNode> engine = createEngine(
    clock: clock,
    writer: _widgets,
    policy: _policy,
  );
  final Map<String, GerakNode> _nodes = {};

  late final MotionInputs _shelf;
  late final MokoInputs _moko;
  late final MotionInputs _recent;

  /// Whether Moko is on (see `features/moko`); while it is off, Moko's inputs do nothing.
  final bool moko;

  LibraryStage({
    FrameClock? clock,
    this._policy = MotionPolicy.full,
    this.moko = false,
  }) : _ownClock = clock == null,
       clock = clock ?? FrameClock() {
    final scene = motionScene<GerakNode>(engine, (name, _) => node(name));
    _shelf = shelfWith(scene, covers: covers);
    _moko = moko ? mokoWith(scene, calm: reduced) : MokoInputs.asleep();
    _recent = recentWith(scene, cards: shelfSessions);
    // The Library stands still under no sheet from the start.
    standStill();
    // The mini player's room rests at none from the start.
    _mini;
    // On the Library Moko stands breathing, bar down, watching the covers go by.
    _moko.rest();
    engine
        .element(node('edit button'), editShown(0))
        .run(
          onValue,
          editShown,
          time: engine.smooth(_edit, spring: springs.spatial.normal),
        );
    engine
        .element(node('undo bar'), undoBarShown(0))
        .run(
          posed,
          undoBarShown,
          time: engine.smooth(_undo, spring: springs.spatial.normal),
        );
  }

  late final _mini = _miniShift();

  /// How far the Library has made room for the mini player, 0 none and 1 all of it. The bar and
  /// what stands above it only shift: nothing is laid out again, so no cover's picture is taken
  /// again while a cover flies.
  Value _miniShift() {
    final shown = engine.value(0);
    final time = engine.smooth(shown, spring: springs.spatial.normal);
    for (final (name, pose) in [
      ('mini bar', miniBarShown),
      ('mini lift', (double t, {bool calm = false}) => {'y': -miniRoom * t}),
      (
        'mini lift covers',
        (double t, {bool calm = false}) => {'y': -miniRoom / 2 * t},
      ),
    ]) {
      engine.element(node(name), pose(0)).run(posed, pose, time: time);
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

/// The Edit button over a held cover, risen by [t] (0 sunk out of sight, 1 in place).
Pose editShown(double t) => {'y': 14 * (1 - t), 'opacity': t.clamp(0, 1)};
