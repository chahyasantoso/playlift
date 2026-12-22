import 'package:flutter/foundation.dart';
import 'package:gerak/tools.dart' show MotionInputs, motionScene;
import 'package:gerak_flutter/gerak_flutter.dart';

import '../features/moko/motion/moko_motion.dart';
import 'moves.dart';
import 'past_details.dart';
import 'recent_motion.dart';
import '../state/history_store.dart';
import 'motion_stage.dart';
import 'shelf_motion.dart';

/// The blank cover, which makes a new workout; the workouts' own covers count up from 0, and -1 is
/// a workout the library doesn't have.
const blankCover = -2;

/// How many places from the front a cover is kept ready: further than one shows ([drumReach]), so
/// it is there, and its picture taken, before a swipe brings it into sight.
const nearReach = 6.0;

/// The Library's motion: one engine for the cover flow, Moko on its stage and the split title. The
/// screen reads its nodes by name ([node]); the controller says where the shelf is turned, which
/// cover is lifted, how hard a swipe pulls and where Moko looks.
///
/// The Library holds any number of workouts, so only the covers near the front ([near]) have a
/// node, taken from a few that go round: a swipe costs the same however many there are.
final class LibraryStage with PastDetails implements MotionStage {
  final FrameClock clock;

  /// Whether this stage made [clock], and so stops it when it goes.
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
    _shelf = shelfWith(scene, covers: 0);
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

  /// Where each cover stands on the shelf, in places from its start, whether it is near or not.
  final Map<int, double> _spots = {};

  /// The covers that fell off the drum.
  final Set<int> _gone = {};

  /// The node each near cover has: `cover <slot>`.
  final Map<int, int> _slots = {};

  /// The nodes made so far that no cover has now, and how many were made.
  final List<int> _free = [];
  int _made = 0;

  /// The covers near the front, or passing it, nearest first: those that have a node.
  ValueListenable<List<int>> get near => _near;
  final ValueNotifier<List<int>> _near = ValueNotifier(const []);

  /// Cover [cover]'s node, or null while it is far from the front.
  GerakNode? cover(int cover) => switch (_slots[cover]) {
    final slot? => _slotNode(slot),
    null => null,
  };

  GerakNode _slotNode(int slot) => node('cover $slot');

  /// The slot [cover] takes, a free one or a new one.
  int _take(int cover) {
    final slot = _free.isEmpty ? _made++ : _free.removeLast();
    _shelf['gone now']!(slot.toDouble(), _gone.contains(cover) ? 1.0 : 0.0);
    return _slots[cover] = slot;
  }

  void _drop(int cover) {
    if (_slots.remove(cover) case final slot?) _free.add(slot);
  }

  /// Where the drum is turned, in places: the front's place, between places as it moves. The
  /// covers move with it, each on its own value, so a moved cover can glide past the others.
  late final _turn = engine.value(0);

  /// The place the drum is on its way to, or where it stands under the finger.
  double _front = 0;

  /// Where the drum is turned now, in places.
  double get turn => _turn.current;

  /// Calls [passed] each time the drum's nearest place changes as it turns.
  void Function() onPlace(void Function(int place) passed) {
    int? last;
    return engine.watch(_turn, (turn) {
      final place = turn.round();
      if (last != null && place != last) passed(place);
      last = place;
    });
  }

  /// The drum turns to [place]: with [speed], let go at that many places a second, else at the
  /// speed it has. With [now], at once. Its covers are then placed on their own ([place], [put]).
  void turnTo(double place, {double? speed, bool now = false}) {
    _front = place;
    if (now) return _turn.set(place, jump: true);
    _turn.flingTo(
      speed: speed,
      snap: (_) => place,
      spring: speed == null
          ? springs.spatial.slow
          : coastSpring(place - turn, speed),
    );
  }

  /// The drum and every cover on it turn by [places] at once, under the finger.
  void pull(double places) {
    _turn.set(turn + places);
    _front = turn;
    _shelf['pull']!(-places);
    for (final MapEntry(key: cover, value: spot) in _spots.entries) {
      if (_slots.containsKey(cover) || _gone.contains(cover)) continue;
      final s = spot - _front;
      if (!_far(s, s)) _shelf['put']!(_take(cover).toDouble(), s);
    }
    placed();
  }

  /// Cover [cover] stands at [spot] on the shelf now, and goes there with the drum on its way
  /// ([turnTo]): on a spring, or let go with it at [speed] places a second.
  void place(int cover, double spot, {double? speed}) {
    final from = (_spots[cover] ?? spot) - turn;
    final to = spot - _front;
    _spots[cover] = spot;
    var slot = _slots[cover];
    if (slot == null) {
      if (_far(from, to)) return;
      // It comes near, or passes the front: it sets off from where it was out of sight.
      slot = _take(cover);
      _shelf['put']!(slot.toDouble(), from);
    }
    speed == null
        ? _shelf['place']!(slot.toDouble(), to)
        : _shelf['fling']!(slot.toDouble(), to, -speed);
  }

  /// Puts cover [cover] at [spot] on the shelf at once, with no glide, or at the front whatever its
  /// spot if [front]: only where it is not seen.
  void put(int cover, double spot, {bool front = false}) {
    _spots[cover] = spot;
    final s = front ? 0.0 : spot - _front;
    if (_far(s, s)) {
      _drop(cover);
    } else {
      _shelf['put']!((_slots[cover] ?? _take(cover)).toDouble(), s);
    }
  }

  /// Whether a cover stays further than [reach] from the front all the way from [a] to [b].
  static bool _far(double a, double b, [double reach = nearReach]) =>
      a.abs() > reach && b.abs() > reach && a.sign == b.sign;

  /// Once every cover was sent to its place: those out of sight that stay far from the front, or
  /// fell and faded, give up their nodes, and [near] is up to date.
  void placed() {
    double aim(int cover) => (_spots[cover]! - _front).abs();
    for (final cover in [..._slots.keys]) {
      if (this.cover(cover)!.opacity > 0) continue;
      final spot = _spots[cover]!;
      // A place further than where it came near, so a finger that wavers there doesn't have its
      // picture taken again and again.
      if (_gone.contains(cover) ||
          _far(spot - turn, spot - _front, nearReach + 1)) {
        _drop(cover);
      }
    }
    final near = [..._slots.keys]..sort((a, b) => aim(a).compareTo(aim(b)));
    if (!listEquals(near, _near.value)) _near.value = near;
  }

  /// Lifts cover [cover] off the drum to be moved, or sets it back.
  void lift(int cover, bool up) {
    if (_slots[cover] case final slot?) {
      _shelf['lift']!(slot.toDouble(), up ? 1.0 : 0.0);
    }
  }

  /// Cover [cover] falls off the drum and fades ([out]), or rises back; with [now], at once.
  void gone(int cover, bool out, {bool now = false}) {
    out ? _gone.add(cover) : _gone.remove(cover);
    if (_slots[cover] case final slot?) {
      _shelf[now ? 'gone now' : 'gone']!(slot.toDouble(), out ? 1.0 : 0.0);
    }
  }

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
    _near.dispose();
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
