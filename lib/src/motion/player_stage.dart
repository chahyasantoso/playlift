import 'dart:async';

import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart' show MotionInputs, motionScene;
import 'package:flutter/widgets.dart' show GlobalKey;
import 'package:gerak_flutter/gerak_flutter.dart';

import '../domain/session.dart';
import 'done_motion.dart';
import 'guide_motion.dart';
import '../features/moko/motion/moko_motion.dart';
import 'motion_stage.dart';
import 'plate_motion.dart';
import 'queue_motion.dart';

/// Now playing's motion: one engine for the plate, Moko, the Rep button, the queue and the title,
/// and the rest ring on a timeline of its own. The screen reads its nodes by name ([node]); the
/// controller hands it what each tap changed ([apply]).
final class PlayerStage implements MotionStage {
  final FrameClock clock;

  /// Whether this stage made [clock], and so stops it when it goes.
  final bool _ownClock;

  /// Whether the phone asks for reduced motion.
  @override
  final bool reduced;

  final WidgetWriter _widgets = WidgetWriter();
  @override
  late final Engine<GerakNode> engine = createEngine(
    clock: clock,
    writer: _widgets,
  );
  final Map<String, GerakNode> _nodes = {};

  late final MotionInputs _plate;
  late final MotionInputs _moko;
  late final MotionInputs _queue;
  late final MotionInputs _done;
  late final GerakElement<GerakNode> _button;

  /// The rest ring's node: its pose's `left` is the share of the rest still to go, 1 to 0.
  final GerakNode ring = GerakNode(name: 'rest ring');
  Timeline? _rest;
  bool _restOver = false;

  /// Called once when a rest has run out (or been dragged to its end).
  void Function()? onRestOver;

  /// While Moko does a logged set: a clock that runs as long as the set, and what waits for the
  /// set to end (Moko's rest and cheer), so neither cuts the set short.
  final GerakNode _setNode = GerakNode(name: 'set clock');
  Timeline? _set;
  final List<void Function()> _afterSet = [];

  /// How far the queue is scrolled from the playing exercise, in cards.
  double _browse = 0;

  /// Whether Moko is on (see `features/moko`); while it is off, Moko's inputs do nothing.
  final bool moko;

  PlayerStage({
    FrameClock? clock,
    required this.reduced,
    required int cards,
    this.moko = false,
  }) : _ownClock = clock == null,
       clock = clock ?? FrameClock() {
    final scene = motionScene<GerakNode>(engine, (name, _) => node(name));
    _plate = plateWith(scene, calm: reduced);
    _moko = moko ? mokoWith(scene, calm: reduced) : mokoAsleep;
    _queue = queueWith(scene, cards: cards, calm: reduced);
    _done = doneWith(scene, calm: reduced);
    _button = engine.element(node('done button'), const {'scale': 1})
      ..lane('press', mode: LaneMode.add, order: 1);
    _clock = engine.element(node('set time'), const {'ms': 0, 'opacity': 0});
    // A new exercise waits on Play: Moko stands breathing with the bar down.
    _moko['rest']!();
    // The guide's layer rests hidden from the start, so it never shows before a guide plays.
    _guideLayer;
  }

  late final GerakElement<GerakNode> _clock;

  /// The app's clock now, in ms: when Play, Done and the end of a rest happen.
  int get now => engine.time().current.round();

  /// The node named [name], made the first time it is asked for.
  @override
  GerakNode node(String name) =>
      _nodes.putIfAbsent(name, () => GerakNode(name: name));

  /// The big button (Play or Done) was pressed: it squashes and springs back.
  void press() {
    if (reduced) return;
    _button.run(
      kick,
      const KickParams(speed: {'scale': -4.2}, stiffness: 600, damping: 18),
      lane: 'press',
    );
  }

  /// Plays what a tap changed in [session].
  void apply(Session session, List<SessionEffect> effects) {
    for (final effect in effects) {
      switch (effect) {
        case Started(:final ms):
          _endSet();
          _plate['work']!();
          _moko['work']!();
          _moko['lift']!();
          // The clock starts afresh (or where a set taken back had got to): a jump on purpose.
          _clock
            ..cut()
            ..run(_tick, ms.toDouble());
        case Stopped():
          _clock.stop();
          _plate['rest']!();
          _moko['rest']!();
        case Logged(:final reps, :final quick):
          _clock.stop();
          _plate['bump']!();
          if (quick) {
            _moko['set']!(reps);
            _startSet(mokoSetMs(reps, calm: reduced));
          } else {
            _moko['down']!();
            _startSet(reduced ? 200 : downMs);
          }
        case Unlogged():
          _endSet();
          _endRest();
        case Planned():
          break;
        case Rested(:final ms):
          _plate['rest']!();
          _whenSetDone(() => _moko['rest']!());
          _startRest(ms.toDouble());
        case RestChanged(:final ms):
          _changeRest(ms.toDouble());
        case Resumed():
          _endRest();
        case Ticked():
          _whenSetDone(() => _moko['cheer']!());
        case Switched():
          _endSet();
          _endRest();
          _clock.stop();
          _plate['flip']!();
          _plate['rest']!();
          _moko['rest']!();
        case Reordered():
          break;
        case Finished():
          _endRest();
          _clock.stop();
          _plate['rest']!();
          _whenSetDone(() => _moko['rest']!());
      }
    }
    placeQueue(session);
  }

  /// The workout is over: the Done screen plays, Moko's bar filling from [from] to [to] (in
  /// levels), and Moko cheers once its last set is down, and again on a new level.
  /// Plays Done: Moko's bar fills from [from] to [to] in levels, and with [evolves] Moko turns
  /// into its next form; it cheers once the new level, or the new form, is in place.
  void showDone(
    double from,
    double to, {
    bool evolves = false,
    bool best = false,
  }) {
    _done['show']!(from, to, evolves ? 1 : 0, best ? 1 : 0);
    _whenSetDone(() => _moko['cheer']!());
    if (evolves) {
      _moko['cheer']!(swapAt + evolveTurnMs);
    } else if (to.floor() > from.floor()) {
      _moko['cheer']!(levelAt);
    }
  }

  /// Puts each queue card at its place round the playing exercise, less [browse] cards.
  void placeQueue(Session session, {double? browse}) {
    _browse = browse ?? _browse;
    final ids = [for (final e in session.workout.exercises) e.id];
    final front = session.playing == null
        ? session.queue.length.toDouble()
        : session.queue.indexOf(session.playing!).toDouble();
    for (final (card, id) in ids.indexed) {
      final q = session.queue.indexOf(id) - front - _browse;
      _queue['place']!(card.toDouble(), q);
    }
  }

  /// The queue's sheet: its share of the way up.
  void openQueue(double share) => _queue['open']!(share);

  /// Card [card] (in the workout's order) is dragged sideways by [dx].
  void dragCard(int card, double dx) => _queue['drag']!(card.toDouble(), dx);

  void _startSet(double ms) {
    _endSet();
    final set = createTimeline<GerakNode>(
      clock: clock,
      writer: _widgets,
      ms: ms,
      label: (node) => node.name,
      build: (engine) =>
          engine.element(_setNode, const {'done': 0}).run(_fill, ms),
    );
    _set = set;
    set
      ..onTime((time) {
        if (time < ms || _set != set) return;
        final waiting = [..._afterSet];
        _afterSet.clear();
        scheduleMicrotask(() {
          if (_set != set) return;
          _set = null;
          set.dispose();
          for (final run in waiting) {
            run();
          }
        });
      })
      ..play();
  }

  /// Runs [run] once Moko's set is done, or now when no set is playing.
  void _whenSetDone(void Function() run) {
    if (_set == null) {
      run();
    } else {
      _afterSet.add(run);
    }
  }

  /// Stops waiting for the set: what waited for it is dropped (the set was taken back, or another
  /// exercise plays).
  void _endSet() {
    _afterSet.clear();
    _set?.dispose();
    _set = null;
  }

  /// The rest's length changed to [ms]: it keeps the time already rested, and ends now if that
  /// is already as long as the new rest.
  void _changeRest(double ms) {
    final rest = _rest;
    if (rest == null) return;
    final gone = rest.time;
    if (gone >= ms) {
      rest.seek(_restMs);
      return;
    }
    _startRest(ms, from: gone);
  }

  void _startRest(double ms, {double from = 0}) {
    _rest?.dispose();
    _restOver = false;
    _restMs = ms;
    final rest = createTimeline<GerakNode>(
      clock: clock,
      writer: _widgets,
      ms: ms,
      label: (node) => node.name,
      build: (engine) =>
          engine.element(ring, const {'left': 1, 'opacity': 0}).run(_drain, ms),
    );
    _rest = rest;
    rest
      ..onTime((time) {
        if (time >= ms && !_restOver) {
          _restOver = true;
          scheduleMicrotask(() => onRestOver?.call());
        }
      })
      ..seek(from)
      ..play();
  }

  double _restMs = 0;

  /// The share of the rest still to go, from 1 to 0, or null when no rest is running.
  double? get restLeft {
    final rest = _rest;
    if (rest == null) return null;
    return 1 - rest.time / _restMs;
  }

  /// Skips the rest forward to [left] still to go; never back.
  void skipRest(double left) {
    final rest = _rest;
    if (rest == null) return;
    final time = (1 - left.clamp(0.0, 1.0)) * _restMs;
    if (time <= rest.time) return;
    rest.seek(time);
    if (time < _restMs) rest.play();
  }

  void _endRest() {
    _rest?.dispose();
    _rest = null;
  }

  /// The big button's place on screen, for the first-run guide's ghost button over it.
  final GlobalKey buttonKey = GlobalKey(debugLabel: 'big button');

  Timeline? _guide;
  Timeline? _guideTimeline;
  late final _guideShown = engine.value(0);
  late final GerakElement<GerakNode> _guideLayer =
      engine.element(node('guide layer'), const {'opacity': 0})..run(
        onValue,
        (double t) => {'opacity': t.clamp(0.0, 1.0)},
        time: engine.smooth(
          _guideShown,
          stiffness: reduced ? 420 : 200,
          damping: reduced ? 42 : 26,
        ),
      );
  bool _guideLifted = false;

  /// Whether the first-run guide is up.
  bool get guiding => _guide != null;

  /// The first-run guide plays over Now playing, starting [after] ms from now: a ghost finger
  /// taps a ghost Play and Done over the real button while Moko lifts and puts the bar down, the
  /// ghost rest ring fills, and the next set autoplays (see `guide_motion.dart`). It then waits
  /// on its last caption until [closeGuide]. Nothing in the workout changes.
  void startGuide({double after = 0}) {
    _guideTimeline?.dispose();
    _guideLayer; // made the first time it is needed
    final calm = reduced;
    double local(double t) => t - after;
    final guide = createTimeline<GerakNode>(
      clock: clock,
      writer: _widgets,
      ms: after + guideMs,
      label: (node) => node.name,
      build: (engine) {
        engine
            .element(node('guide caption'), captionPose(0, calm: calm))
            .run(onValue, (double t) => captionPose(local(t), calm: calm));
        engine
            .element(node('guide ghost'), ghostPose(0, calm: calm))
            .run(onValue, (double t) => ghostPose(local(t), calm: calm));
        engine
            .element(node('guide finger'), fingerPose(0, calm: calm))
            .run(onValue, (double t) => fingerPose(local(t), calm: calm));
      },
    );
    _guide = guide;
    _guideTimeline = guide;
    var last = -1.0;
    guide
      ..onTime((time) {
        if (_guide != guide) return;
        bool crossed(double at) => last < at && time >= at;
        if (crossed(after)) _guideShown.set(1);
        if (crossed(after + guideLiftAt)) _guideLift(true);
        if (crossed(after + guideDownAt)) _guideLift(false);
        if (crossed(after + guideAutoplayAt)) _guideLift(true);
        if (crossed(after + guideRestAt)) _guideLift(false);
        last = time;
      })
      ..play();
  }

  /// The guide goes: it fades out, and Moko puts the bar down if it was lifting.
  void closeGuide() {
    if (_guide == null) return;
    _guideShown.set(0);
    if (_guideLifted) _guideLift(false);
    // The timeline stops where it is and stays (until the next guide or the stage goes), so its
    // nodes hold still under the fade.
    _guide!.pause();
    _guide = null;
  }

  void _guideLift(bool up) {
    _guideLifted = up;
    if (up) {
      _plate['work']!();
      _moko['work']!();
      _moko['lift']!();
    } else {
      _moko['down']!();
      _plate['rest']!();
      _whenSetDone(() => _moko['rest']!());
      _startSet(reduced ? 200 : downMs);
    }
  }

  /// The engine stops for good and closes its writer, so nothing still moving writes after the
  /// screen goes; then the clock stops, if this stage made it.
  void dispose() {
    _guideTimeline?.dispose();
    _endSet();
    _endRest();
    engine.dispose();
    if (_ownClock) clock.stop();
  }
}

/// The rest ring draining over [ms]: `left` falls evenly from 1 to 0 as it fades in.
final _drain = Move<double>((t, _, ms, _) {
  if (t > ms + 40) return null;
  return {
    'left': (1 - t / ms).clamp(0.0, 1.0),
    'opacity': (t / 220).clamp(0.0, 1.0),
  };
}, name: 'drain');

/// The time a set has run, from [from] ms on: `ms` rises with the clock, for as long as the set
/// plays, and the clock fades in over its first 160 ms (it may come up under a different
/// exercise, a little higher or lower than it last was).
final _tick = Move<double>(
  (t, _, from, _) => {'ms': from + t, 'opacity': (t / 160).clamp(0.0, 1.0)},
  name: 'tick',
);

/// The set clock: `done` rises from 0 to 1 over [ms]; nothing is drawn from it.
final _fill = Move<double>((t, _, ms, _) {
  if (t > ms) return null;
  return {'done': (t / ms).clamp(0.0, 1.0)};
}, name: 'fill');
