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
import 'moves.dart';
import 'past_details.dart';
import 'plate_motion.dart';
import 'queue_motion.dart';

/// The big button's spring as it is pressed: quick, with plenty of ring.
final _pressSpring = SpringOptions.feel(ms: 255, bounce: 0.63);

/// Now playing's motion: one engine for the plate, Moko, the Rep button, the queue and the title,
/// and the rest ring on a timeline of its own. The screen reads its nodes by name ([node]); the
/// controller hands it what each tap changed ([apply]).
final class PlayerStage with PastDetails implements MotionStage {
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

  late final MotionInputs _plate;
  late final MokoInputs _moko;

  /// The queue sheet's rows and what is behind it.
  late final QueueMotion<GerakNode> queue;
  late final MotionInputs _done;
  late final GerakElement<GerakNode> _button;

  /// The rest ring's node: its pose's `left` is the share of the rest still to go, 1 to 0.
  final GerakNode ring = GerakNode(name: 'rest ring');
  Timeline? _rest;
  bool _restOver = false;

  /// Called once when a rest has run out (or been dragged to its end).
  void Function()? onRestOver;

  /// Called as a rest, a hold or the time to get in place for one has 3, 2 and 1 seconds left.
  void Function()? onTick;

  /// The hold of a timed exercise, with the time to get in place before it: it drains [ring] too.
  Timeline? _hold;
  double _holdMs = 0;
  bool _holdOver = false;
  void Function()? _cancelHold;

  /// Called once as a hold starts by itself, the time to get in place being up.
  void Function()? onHoldStart;

  /// Called once when a hold has reached its goal.
  void Function()? onHoldOver;

  /// While Moko does a logged set: a clock that runs as long as the set, and what waits for the
  /// set to end (Moko's rest and cheer), so neither cuts the set short.
  final GerakNode _setNode = GerakNode(name: 'set clock');
  Timeline? _set;
  final List<void Function()> _afterSet = [];

  /// Whether Moko is on (see `features/moko`); while it is off, Moko's inputs do nothing.
  final bool moko;

  PlayerStage({
    FrameClock? clock,
    this._policy = MotionPolicy.full,
    required int cards,
    this.moko = false,
  }) : _ownClock = clock == null,
       clock = clock ?? FrameClock() {
    final scene = motionScene<GerakNode>(engine, (name, _) => node(name));
    _plate = plateWith(scene);
    _moko = moko ? mokoWith(scene, calm: reduced) : MokoInputs.asleep();
    queue = QueueMotion(scene, rows: cards);
    _done = doneWith(scene);
    _button = engine.element(node('done button'), const {'scale': 1})
      ..lane('press', mode: LaneMode.add, order: 1);
    _clock = engine.element(node('set time'), const {'ms': 0, 'opacity': 0});
    // A new exercise waits on Play: Moko stands breathing with the bar down.
    _moko.rest();
    engine
        .element(node('switch bar'), undoBarShown(0))
        .run(
          posed,
          undoBarShown,
          time: engine.smooth(_switched, spring: springs.spatial.normal),
        );
    // The plate and title under the finger, and "Later" at the side they move off.
    final aside = engine.smooth(_aside, spring: springs.spatial.fast);
    for (final (name, pose) in [
      ('later swipe', (double dx) => {'x': dx}),
      ('later left', (double dx) => {'opacity': _laterShown(dx)}),
      ('later right', (double dx) => {'opacity': _laterShown(-dx)}),
    ]) {
      engine.element(node(name), pose(0)).run(onValue, pose, time: aside);
    }
    // The page stands still under no past session's details, which Done can open.
    standStill();
    // The guide's layer rests hidden from the start, so it never shows before a guide plays.
    _guideLayer;
  }

  late final GerakElement<GerakNode> _clock;

  late final _switched = engine.value(0);
  late final _aside = engine.value(0);

  /// The bar that says another exercise took the playing one's place, with Undo: it rises, or
  /// goes.
  void switchBar(bool shown) => _switched.set(shown ? 1 : 0);

  /// The plate and title are dragged aside by [dx] px; at 0 they spring back.
  void swipeAside(double dx) => _aside.set(dx);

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
      KickParams(speed: const {'scale': -4.2}, spring: _pressSpring),
      lane: 'press',
    );
  }

  /// Plays what a tap changed in [session]; what it changed happened [late] ms ago (a hold that
  /// ended with the phone away).
  void apply(Session session, List<SessionEffect> effects, {int late = 0}) {
    for (final effect in effects) {
      switch (effect) {
        case Started(:final ms) when session.current?.timed ?? false:
          _endSet();
          _startHold(session.goalFor(session.playing!) * 1000, ms.toDouble());
        case Started(:final ms):
          _endSet();
          _work();
          // The clock starts afresh (or where a set taken back had got to): a jump on purpose.
          _setClock(ms.toDouble());
        case Stopped():
          _endHold();
          _clock.stop();
          _plate['rest']!();
          _moko.rest();
        case Logged(:final reps, :final quick):
          _endHold();
          _clock.stop();
          _plate['bump']!();
          if (quick) {
            _moko.set(reps);
            _startSet(mokoSetMs(reps, calm: reduced));
          } else {
            _moko.down();
            _startSet(reduced ? 200 : downMs);
          }
        case Unlogged():
          _endSet();
          _endRest();
        case Planned(:final reps):
          if (_hold case final hold?) {
            _startHold(reps * 1000, hold.time - getReadyMs);
          }
        case Rested(:final ms):
          _plate['rest']!();
          _whenSetDone(() => _moko.rest());
          _startRest(ms.toDouble(), from: late.toDouble());
        case RestChanged(:final ms):
          _changeRest(ms.toDouble());
        case Resumed():
          _endRest();
        case Ticked():
          _whenSetDone(() => _moko.cheer(0));
        case Switched(:final resting):
          _endSet();
          _endHold();
          if (!resting) _endRest();
          _clock.stop();
          _plate['flip']!();
          _plate['rest']!();
          _moko.rest();
        case Reordered():
          break;
        case Finished():
          _endRest();
          _endHold();
          _clock.stop();
          _plate['rest']!();
          _whenSetDone(() => _moko.rest());
      }
    }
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
    bool undo = false,
  }) {
    _whenSetDone(() => _moko.cheer(0));
    // The big button turns to its ✓ and holds it a beat before the controls give way.
    _cancelDone = engine.after(doneHoldMs, () {
      _cancelDone = null;
      _done['show']!(from, to, evolves ? 1 : 0, best ? 1 : 0, undo ? 1 : 0);
      if (evolves) {
        _moko.cheer(swapAt + evolveTurnMs);
      } else if (to.floor() > from.floor()) {
        _moko.cheer(levelAt);
      }
    });
  }

  void Function()? _cancelDone;

  /// Done was undone: its panel sinks away (or never comes), and the controls come back.
  void hideDone() {
    if (_cancelDone case final cancel?) {
      cancel();
      _cancelDone = null;
      return;
    }
    _done['hide']!();
  }

  /// The last Done can't be undone any more: its Undo fades from the Done panel.
  void undoEndGone() => _done['undo gone']!();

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

  /// A rest of [ms] in all that has run [from] ms already: a page opened during a rest.
  void restFrom(double ms, double from) => _startRest(ms, from: from);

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
    var last = from;
    rest
      ..onTime((time) {
        // Only as it runs: not as the ring is dragged on, or found later on.
        if (time > last && time - last < 400) {
          for (final left in const [3000, 2000, 1000]) {
            if (last < ms - left && time >= ms - left) onTick?.call();
          }
        }
        last = time;
        if (time >= ms && !_restOver) {
          _restOver = true;
          scheduleMicrotask(() => onRestOver?.call());
        }
      })
      ..seek(from)
      ..play();
  }

  /// A hold of [goal] ms that has run [at] ms already; less than 0 while there is still time to get
  /// in place. Its last seconds tick, and it ends by itself.
  void _startHold(int goal, double at) {
    final going = _hold != null && at >= 0;
    _endHold();
    _holdMs = goal.toDouble();
    final all = getReadyMs + _holdMs;
    final hold = createTimeline<GerakNode>(
      clock: clock,
      writer: _widgets,
      ms: all,
      label: (node) => node.name,
      build: (engine) {
        engine
            .element(ring, const {'left': 1, 'opacity': 1})
            .run(_holdOn, _holdMs);
        engine
            .element(node('hold time'), const {'ms': -getReadyMs * 1.0})
            .run(_holdTime, _holdMs);
      },
    );
    _hold = hold;
    // One already over as its page opens is logged once the page has landed.
    _holdOver = at >= _holdMs;
    if (_holdOver) {
      _cancelHold = engine.after(holdLandMs, () => onHoldOver?.call());
    }
    if (!going) _setClock(at);
    if (at >= 0 && !going) _work();
    var last = at + getReadyMs;
    hold
      ..onTime((time) {
        if (_hold != hold) return;
        bool crossed(double at) => last < at && time >= at;
        // Only as it runs: not when it is found later on.
        if (time - last < 400) {
          for (final left in const [3000, 2000, 1000]) {
            if (crossed(getReadyMs - left.toDouble()) || crossed(all - left)) {
              onTick?.call();
            }
          }
        }
        if (crossed(getReadyMs.toDouble()) && time < all) {
          _work();
          _setClock(time - getReadyMs);
          scheduleMicrotask(() {
            if (_hold == hold) onHoldStart?.call();
          });
        }
        last = time;
        if (time >= all && !_holdOver) {
          _holdOver = true;
          scheduleMicrotask(() {
            if (_hold == hold) onHoldOver?.call();
          });
        }
      })
      ..seek(last)
      ..play();
  }

  /// The set [session] plays has run [ms] ms, more than shows here, as this clock stood still while
  /// the phone slept: its clock, or its hold, goes on from there.
  void catchUp(Session session, double ms) {
    if (session.current?.timed ?? false) {
      final held = (_hold?.time ?? 0) >= getReadyMs;
      _startHold(session.goalFor(session.playing!) * 1000, ms);
      if (!held && ms >= 0) _work();
    }
    _setClock(ms);
  }

  /// A set plays: the plate turns, and Moko lifts.
  void _work() {
    _plate['work']!();
    _moko.work();
    _moko.lift();
  }

  /// The set's clock runs from [ms]: a jump on purpose.
  void _setClock(double ms) => _clock
    ..cut()
    ..run(_tick, ms);

  void _endHold() {
    _cancelHold?.call();
    _cancelHold = null;
    _hold?.dispose();
    _hold = null;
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
        time: engine.smooth(_guideShown, spring: springs.effects.slow),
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
      _moko.work();
      _moko.lift();
    } else {
      _moko.down();
      _plate['rest']!();
      _whenSetDone(() => _moko.rest());
      _startSet(reduced ? 200 : downMs);
    }
  }

  /// The engine stops for good and closes its writer, so nothing still moving writes after the
  /// screen goes; then the clock stops, if this stage made it.
  void dispose() {
    _guideTimeline?.dispose();
    _endSet();
    _endRest();
    _endHold();
    engine.dispose();
    if (_ownClock) clock.stop();
  }
}

/// How much of "Later" shows with the plate dragged [dx] px off it.
double _laterShown(double dx) => (dx / laterDrag).clamp(0.0, 1.0);

/// How far the plate, or a row of the queue, is dragged sideways before letting go sends its
/// exercise to the end, in px.
const laterDrag = 72.0;

/// The rest ring draining over [ms]: `left` falls evenly from 1 to 0 as it fades in.
final _drain = Move<double>((t, _, ms, _) {
  if (t > ms + 40) return null;
  return {
    'left': (1 - t / ms).clamp(0.0, 1.0),
    'opacity': (t / 220).clamp(0.0, 1.0),
  };
}, name: 'drain');

/// The ring draining over a hold of [ms], once the time to get in place is up: `left` falls evenly
/// from 1 to 0.
final _holdOn = Move<double>((t, _, ms, _) {
  final held = t - getReadyMs;
  if (held > ms + 40) return null;
  return {'left': (1 - held / ms).clamp(0.0, 1.0), 'opacity': 1};
}, name: 'hold');

/// The big button's countdown for a hold of [ms]: `ms` is how long it has been held, less than 0
/// while there is still time to get in place.
final _holdTime = Move<double>(
  (t, _, ms, _) => t > getReadyMs + ms + 40
      ? null
      : {'ms': (t - getReadyMs).clamp(-getReadyMs * 1.0, ms)},
  name: 'hold time',
);

/// How long after Now playing opens onto a hold that is over already it is logged, in ms: the cover
/// has landed on the plate by then.
const holdLandMs = 900.0;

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
