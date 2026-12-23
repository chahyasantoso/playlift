import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../domain/amount.dart';
import '../domain/history.dart';
import '../domain/session.dart';
import '../domain/workout.dart';
import '../features/moko/domain/moko_stage.dart';
import '../motion/player_stage.dart';
import '../features/moko/ui/moko_art.dart';
import 'feel.dart';
import 'history_store.dart';
import 'phone.dart';
import '../features/moko/state/moko_growth.dart';
import 'workout_store.dart';

/// The workout in progress: the session, its times, and what the plate shows on each of its
/// sides. Each tap goes through the session's rules (`step`), and Now playing's motion stage,
/// while one is attached, plays what changed.
///
/// It outlives Now playing: going back to the Library leaves the workout running, and a new Now
/// playing page attaches its own stage ([attach]) and picks it up where it is. Its times are on
/// [now], the wall clock on a phone, so a workout written to the phone ([toJson]) still means
/// something after the app restarts.
class PlayerController extends ChangeNotifier {
  Session _session;

  /// The time now, in ms: when Play, Done and the end of a rest happen.
  final int Function() now;

  /// The exercise on each side the plate has turned to, from the first: the plate shows side
  /// `n` where it has turned `n` half turns. A newly attached plate starts again from the
  /// exercise playing.
  final List<String> faces;

  /// Moko as it grows: a finished workout adds its reps to Moko's points. Null while Moko is
  /// off, and then nothing grows.
  final MokoGrowth? growth;

  /// When the workout's first set started (or was logged), and when it ended.
  int? _startedAt;
  int? _endedAt;

  /// When the rest running now started, and how long it is in all, in ms; null when no rest
  /// runs.
  int? _restStartedAt;
  int _restMs = 0;

  /// What the finished workout gave Moko; null until it is finished, and while Moko is off.
  Gain? gain;

  /// The finished sessions and each exercise's best set; a finished workout is kept here.
  final HistoryStore? history;

  /// The workouts: a rest changed during the workout is kept for its exercise in each of them.
  final WorkoutStore? store;

  /// The exercises whose best set the finished workout beat; empty until it is finished.
  List<NewBest> beaten = const [];

  /// The phone's buzz and the plate's click on Play, Done, autoplay and − / +.
  final Feel? feel;

  /// The phone's screen and notifications: kept on while a set or a rest shows, and standing in
  /// for the app while it is out of sight.
  final PhoneOut? phone;

  /// Called after every change, to keep the workout in progress on the phone.
  void Function(PlayerController player)? onChanged;

  PlayerStage? _stage;
  Timer? _timer;

  PlayerController({
    required Workout workout,
    required this.now,
    this.growth,
    this.history,
    this.store,
    this.feel,
    this.phone,
  }) : _session = Session.start(workout),
       faces = [workout.exercises.first.id];

  /// A workout in progress as [toJson] wrote it, or null when [json] can't be read.
  static PlayerController? fromJson(
    Object? json, {
    required int Function() now,
    MokoGrowth? growth,
    HistoryStore? history,
    WorkoutStore? store,
    Feel? feel,
    PhoneOut? phone,
  }) {
    try {
      if (json case {'session': final Object sessionJson}) {
        final session = Session.fromJson(sessionJson);
        if (session.phase == Phase.finished || session.playing == null) {
          return null;
        }
        final player = PlayerController(
          workout: session.workout,
          now: now,
          growth: growth,
          history: history,
          store: store,
          feel: feel,
          phone: phone,
        );
        player._session = session;
        player.faces
          ..clear()
          ..add(session.playing!);
        player._startedAt = json['startedAt'] as int?;
        if (session.phase == Phase.resting) {
          player._restStartedAt = json['restStartedAt'] as int?;
          player._restMs = session.restSeconds * 1000;
          player._restStartedAt ??= now();
        }
        player._watchClock();
        return player;
      }
    } on Object catch (error) {
      debugPrint(
        'Playlift: the workout in progress could not be read ($error)',
      );
    }
    return null;
  }

  /// The workout in progress as JSON, for [fromJson]; one just ended, as it was before its last
  /// Done, for as long as Undo can bring it back.
  Map<String, Object?> toJson() => {
    'session': (_beforeEnd ?? _session).toJson(),
    'startedAt': _startedAt,
    'restStartedAt': _restStartedAt,
  };

  Session get session => _session;

  /// Whether the workout is over.
  bool get finished => _session.phase == Phase.finished;

  /// Whether the workout has begun: a set is logged, playing or being rested from. Until the first
  /// Play or Log (or once they are taken back) it is only open, not in progress, and there is
  /// nothing to come back to.
  bool get begun =>
      _session.phase == Phase.working ||
      _session.phase == Phase.resting ||
      _session.totals.sets > 0;

  /// The stage attached now, while Now playing is on screen.
  PlayerStage? get stage => _stage;

  /// How long the set playing now has run, in ms; null when none plays. A hold's is less than 0
  /// while there is still time to get in place, and stops at its goal.
  int? get setMs {
    final start = _session.startedAt;
    if (_session.phase != Phase.working || start == null) return null;
    return switch (_session.holdEnds) {
      final ends? => math.min(now(), ends) - start,
      null => now() - start,
    };
  }

  /// Whether Play was pressed for a hold that hasn't started: there is still time to get in place.
  bool get gettingReady => _session.holdEnds != null && (setMs ?? 0) < 0;

  /// How long of the hold playing now is still to go, in ms, all of it while getting in place; null
  /// when none plays.
  int? get holdLeftMs => switch (_session.holdEnds) {
    final ends? => ends - _session.startedAt! - math.max(0, setMs ?? 0),
    null => null,
  };

  /// How long of the rest is still to go, in ms; null when no rest runs.
  int? get restLeftMs {
    final start = _restStartedAt;
    if (_session.phase != Phase.resting || start == null) return null;
    return (start + _restMs - now()).clamp(0, _restMs);
  }

  /// Whether the next Done ends the workout: the workout's very last set is playing.
  bool get lastSet {
    final playing = _session.playing;
    if (playing == null) return false;
    final sets = _session.progressOf(playing).sets + 1;
    return sets >= _session.exercise(playing).sets &&
        _session.nextAfter(playing) == null;
  }

  /// Now playing's page is up with [stage]: it takes the workout as it is now (a set running from
  /// where it had got to, or the rest ring part drained), and plays what changes from here.
  void attach(PlayerStage stage) {
    _stage = stage;
    stage
      ..onRestOver = _restRanOut
      ..onHoldStart = _holdStarted
      ..onHoldOver = _holdRanOut
      ..onTick = () => feel?.cue(Cue.countdown);
    faces
      ..clear()
      ..add(_session.playing ?? _session.workout.exercises.first.id);
    if (_session.phase == Phase.working) {
      stage.apply(_session, [Started(setMs ?? 0)]);
    } else if (_session.phase == Phase.resting) {
      stage.restFrom(
        _restMs.toDouble(),
        (_restMs - (restLeftMs ?? 0)).toDouble(),
      );
    }
    // The first time Now playing opens, the guide shows how Play and Done work, once the cover
    // has landed on the plate.
    if (feel != null && !feel!.guided && _session.phase != Phase.finished) {
      stage.startGuide(after: guideDelayMs);
    }
    _watchClock();
    _light();
  }

  /// Now playing's page has gone with [stage]: the workout runs on without it.
  void detach(PlayerStage stage) {
    if (_stage != stage) return;
    stage
      ..onRestOver = null
      ..onHoldStart = null
      ..onHoldOver = null
      ..onTick = null;
    _stage = null;
    _dropSwitch();
    _watchClock();
    _light();
  }

  /// The screen stays on while Now playing shows a set or a rest, and sleeps as usual otherwise.
  void _light() {
    final on =
        !_stopped &&
        _stage != null &&
        (_session.phase == Phase.working || _session.phase == Phase.resting);
    if (on == _lit) return;
    _lit = on;
    phone?.keepAwake(on);
  }

  bool _lit = false;

  /// The app went out of sight (the phone locked, or another app came up): a workout just ended
  /// is kept, and one in progress is left to the phone's notifications.
  void away() {
    keep();
    _left = (
      at: now(),
      stage: switch (_stage) {
        final stage? => stage.clock.now(),
        null => 0,
      },
    );
    final playing = _session.playing;
    if (finished || discarded || !begun || playing == null) return;
    final exercise = _session.exercise(playing);
    final set = _session.progressOf(playing).sets + 1;
    final left = restLeftMs ?? 0;
    // After an exercise's last set the next one comes up.
    final done = _session.isDone(playing);
    final next = done ? _session.nextAfter(playing) : null;
    final holdEnds = _session.holdEnds;
    final hold = holdEnds != null && holdEnds > now() ? holdEnds : null;
    // The rest after a hold; the workout's very last set has none.
    final restAfter = hold == null || lastSet
        ? null
        : hold + _session.restFor(playing) * 1000;
    final after = switch (_session.nextAfter(playing)) {
      _ when set < exercise.sets => 'set ${set + 1} of ${exercise.sets}',
      final id? => _session.exercise(id).name,
      null => null,
    };
    final what = hold != null
        ? set < exercise.sets
              ? '${exercise.name}, $after'
              : after ?? ''
        : next == null
        ? '${exercise.name}, set $set of ${exercise.sets}'
        : _session.exercise(next).name;
    phone?.away(
      Notice(
        title: '${_session.workout.title} · ${exercise.name}',
        text: switch (_session.phase) {
          Phase.working when exercise.timed =>
            'Set $set of ${exercise.sets}, '
                '${clockText(_session.goalFor(playing))}',
          Phase.working => 'Set $set of ${exercise.sets}',
          Phase.resting when left > 0 =>
            next == null
                ? 'Rest, then set $set of ${exercise.sets}'
                : 'Rest, then $what',
          _ => next == null ? 'Set $set of ${exercise.sets} · Ready' : what,
        },
        since: _session.phase == Phase.working && !exercise.timed
            ? _session.startedAt
            : null,
        holdEnds: hold,
        after: restAfter == null
            ? 'That was the last set'
            : 'Rest, then $after',
        restEnds: left > 0 ? now() + left : restAfter,
        next: what,
      ),
    );
  }

  /// When the app was last left, by the time of day and by the stage's clock.
  ({int at, double stage})? _left;

  /// Whether the app is out of sight, where the phone's notifications do the buzzing.
  bool get _away => _left != null;

  /// The app is coming back in sight. The stage's clock, and any timer, stand still while the phone
  /// sleeps, so the set, hold or rest is put where the time of day says it is, and one that ended
  /// meanwhile is over.
  void seen() {
    final left = _left;
    _left = null;
    if (left == null || _stopped) return;
    final stage = _stage;
    if (stage == null) return _watchClock();
    final slept = (now() - left.at) - (stage.clock.now() - left.stage);
    if (slept < 100) return;
    if (_session.phase == Phase.resting) {
      final rest = restLeftMs ?? 0;
      if (rest == 0) return _restRanOut();
      stage.restFrom(_restMs.toDouble(), (_restMs - rest).toDouble());
    } else if (_session.phase == Phase.working) {
      if (holdLeftMs == 0) return _holdRanOut();
      stage.catchUp(_session, (setMs ?? 0).toDouble());
    }
    notifyListeners();
  }

  /// The stage's ring ran out (or was dragged to its end) on screen. Found well after the rest's
  /// end, the phone was away meanwhile (locked, or the app hidden), so the next set waits on Play,
  /// and nothing buzzes again. It waits on Play too with autoplay switched off.
  void _restRanOut() {
    final late = _restLate;
    final autoplay = feel?.autoplay ?? true;
    _send(RestOver(now(), autoplay: autoplay && !late), silent: late);
  }

  /// Whether the rest was over a while ago already.
  bool get _restLate =>
      restLeftMs == 0 && now() - (_restStartedAt! + _restMs) > lateMs;

  /// How long after a rest's end, or a hold's, it counts as found late, in ms.
  static const lateMs = 1500;

  /// The time to get in place is up, and the hold runs.
  void _holdStarted() {
    // The stage's clock may be a moment ahead of this one: the hold starts now all the same.
    if (gettingReady) _session = step(_session, Played(now())).$1;
    feel?.cue(Cue.play);
    notifyListeners();
  }

  /// The hold reached its goal: it is logged as it ended, and the rest has run since. Found well
  /// after that, the phone was away and has buzzed already.
  void _holdRanOut() {
    final ends = _session.holdEnds;
    if (ends == null) return;
    _send(
      SetLogged(ends),
      silent: _away || now() - ends > lateMs,
      timeUp: true,
    );
  }

  /// While no stage is attached, a timer ends the rest, or the hold, on time; after a rest it waits
  /// on Play. The hold that ends the workout only buzzes, and is logged as Now playing opens, for
  /// Done to play there. Found late, as the phone slept, nothing buzzes again.
  void _watchClock() {
    _timer?.cancel();
    _timer = null;
    if (_stopped || _stage != null) return;
    if (_session.holdEnds case final ends?) {
      final left = ends - now();
      final last = lastSet;
      if (last && left <= 0) return;
      _timer = Timer(Duration(milliseconds: math.max(0, left)), () {
        _timer = null;
        if (!last) return _holdRanOut();
        if (!_away && now() - ends <= lateMs) feel?.cue(Cue.timeUp);
        notifyListeners();
      });
      return;
    }
    final left = restLeftMs;
    if (left == null) return;
    _timer = Timer(Duration(milliseconds: left), () {
      _timer = null;
      _send(RestOver(now(), autoplay: false), silent: _away || _restLate);
    });
  }

  /// Exercise [id]'s best set before this workout, or null when it has none (or only one from when
  /// it was still counted in reps).
  Best? bestOf(String id) => switch (history?.bestOf(id)) {
    final best? when best.timed == _session.exercise(id).timed => best,
    _ => null,
  };

  /// The user's own exercise [id] is called [name] now; the workout goes on as it was.
  void rename(String id, String name) {
    if (!_session.workout.exercises.any((e) => e.id == id)) return;
    _session = _session.renamed(id, name);
    _beforeEnd = _beforeEnd?.renamed(id, name);
    _beforeSwitch = _beforeSwitch?.renamed(id, name);
    onChanged?.call(this);
    notifyListeners();
  }

  /// Hands [event] to the session's rules, and the stage (if any) plays what changed.
  void send(SessionEvent event) => _send(event);

  /// With [timeUp] a hold ended by itself.
  void _send(SessionEvent event, {bool silent = false, bool timeUp = false}) {
    final before = _session;
    // A hold is logged as it ended, which may be a while ago.
    final at = event is SetLogged ? event.at : now();
    final (next, effects) = step(before, event);
    if (identical(next, before) && effects.isEmpty) return;
    _session = next;
    _offerSwitchBack(before, event, effects);
    for (final effect in effects) {
      if (effect is Switched) faces.add(effect.to);
      if (effect is Started || effect is Logged) _startedAt ??= now();
      if (effect is Rested) {
        _restStartedAt = at;
        _restMs = effect.ms;
      }
      if (effect is RestChanged) {
        _restMs = effect.ms;
        // Cut shorter than the time already rested: the rest ends now.
        final start = _restStartedAt;
        if (start != null && now() - start > _restMs) {
          _restStartedAt = now() - _restMs;
        }
      }
      if (effect is Resumed || effect is Finished) _restStartedAt = null;
    }
    if (!silent) _cue(event, effects, timeUp: timeUp);
    _stage?.apply(next, effects, late: math.max(0, now() - at));
    if (effects.any((e) => e is Finished)) {
      // The last set can be taken back for a moment. With Moko on it can't: its points are given
      // as the workout ends.
      final last = event is SetLogged && growth == null && _stage != null;
      _finish(at, before: last ? before : null);
    }
    if (_stage != null &&
        (_session.holdEnds != null || effects.any((e) => e is Rested))) {
      _askToNotify();
    }
    _changed();
  }

  void _changed() {
    _watchClock();
    _light();
    onChanged?.call(this);
    notifyListeners();
  }

  /// At the first rest or hold, the phone is asked once whether it may buzz when one ends.
  void _askToNotify() {
    final feel = this.feel;
    final phone = this.phone;
    if (feel == null || phone == null || feel.asked) return;
    feel.markAsked();
    phone.askToNotify();
  }

  /// How long Undo stays up after another exercise took the playing one's place, and how long
  /// after the last Done, whose Undo comes up with the Done panel, about a second later; in ms.
  static const undoSwitchMs = 5000;
  static const undoEndMs = 6000;

  Session? _beforeSwitch;
  Timer? _switchTimer;

  /// The exercise that just took the playing one's place, while Undo can still put it back; null
  /// otherwise.
  String? get switchedTo => _beforeSwitch == null || _session.playing == null
      ? null
      : _session.exercise(_session.playing!).name;

  /// After [event], offers to undo it if it left a set unlogged, or sent the playing exercise to
  /// the end; whatever is done next takes the offer away.
  void _offerSwitchBack(
    Session before,
    SessionEvent event,
    List<SessionEffect> effects,
  ) {
    final switched =
        effects.any((e) => e is Switched) &&
        (event is SentToEnd ||
            event is Picked && before.phase == Phase.working);
    if (!switched) {
      _dropSwitch();
      return;
    }
    // Nothing to show it on, and nothing on the Library switches.
    if (_stage == null) return;
    _beforeSwitch = before;
    _stage!.switchBar(true);
    _switchTimer?.cancel();
    _switchTimer = Timer(const Duration(milliseconds: undoSwitchMs), () {
      _dropSwitch();
      notifyListeners();
    });
  }

  void _dropSwitch() {
    _switchTimer?.cancel();
    _switchTimer = null;
    if (_beforeSwitch == null) return;
    _beforeSwitch = null;
    _stage?.switchBar(false);
  }

  /// [session] with its hold, if one is running, back to waiting on Play: it can't be picked up where
  /// it was left.
  static Session _unheld(Session session) =>
      session.holdEnds == null ? session : step(session, const SetUndone()).$1;

  /// Undo after a switch: the exercise that was playing is back as it was, its set still running
  /// from its start (a hold waits on Play), and the queue in its old order.
  void undoSwitch() {
    final before = _beforeSwitch;
    final from = _session.playing;
    final to = before?.playing;
    if (before == null || from == null || to == null) return;
    _dropSwitch();
    _session = _unheld(before);
    faces.add(to);
    _stage?.apply(_session, [
      Switched(from, to, resting: before.phase == Phase.resting),
      if (setMs case final ms?) Started(ms),
    ]);
    _changed();
  }

  Session? _beforeEnd;
  Timer? _keepTimer;

  /// Whether Undo can still take back the Done that ended the workout.
  bool get canUndoEnd => _beforeEnd != null;

  /// Undo on the Done panel: the last set is taken back, and it plays on from its start (or waits
  /// on Play, if it was logged without Play or was a hold).
  void undoEnd() {
    final before = _beforeEnd;
    if (before == null) return;
    _keepTimer?.cancel();
    _beforeEnd = null;
    _session = _unheld(before);
    _endedAt = null;
    beaten = const [];
    _stage
      ?..hideDone()
      ..apply(_session, [
        Unlogged(before.goalFor(before.playing!)),
        if (setMs case final ms?) Started(ms),
      ]);
    _changed();
  }

  /// The workout that ended is kept in the history, and Undo goes: its time is up, the page is
  /// left, or the app goes out of sight.
  void keep() {
    if (_beforeEnd == null) return;
    _keepTimer?.cancel();
    _beforeEnd = null;
    _stage?.undoEndGone();
    _record();
    onChanged?.call(this);
    notifyListeners();
  }

  /// The finished workout's number in the history, once it is kept there; null before that.
  int? kept;

  void _record() {
    history?.record(_session, ms: workoutMs);
    kept = history?.sessions.firstOrNull?.serial;
    store?.rememberRests(_session.rests);
  }

  /// The sets [keepExtras] has added to the workout already.
  final Map<String, int> _savedExtras = {};

  /// The sets given to exercises during the workout and logged, that the workout itself could keep:
  /// none when it has been deleted, or no longer has the exercise.
  Map<String, int> get extras {
    final store = this.store;
    final id = _session.workout.id;
    if (store == null || store.coverOf(id) < 0 || store.isRemoved(id)) {
      return const {};
    }
    final has = {for (final e in store.workout(id).exercises) e.id};
    return {
      for (final MapEntry(:key, :value) in _session.extras.entries)
        if (has.contains(key) && value > (_savedExtras[key] ?? 0))
          key: value - (_savedExtras[key] ?? 0),
    };
  }

  /// Whether extra sets were added to the workout ([keepExtras]).
  bool get extrasSaved => _savedExtras.isNotEmpty;

  /// Keep was tapped on Done: the workout has [extras] from now on, on top of what it is now (it
  /// may have been edited meanwhile). The finished workout is kept with it, and Undo goes.
  void keepExtras() {
    keep();
    final more = extras;
    if (more.isEmpty) return;
    final store = this.store!;
    var workout = store.workout(_session.workout.id);
    for (final MapEntry(key: id, value: n) in more.entries) {
      final sets = (workout.exercise(id).sets + n).clamp(1, maxSets);
      workout = workout.withSets(id, sets);
      _savedExtras[id] = (_savedExtras[id] ?? 0) + n;
    }
    store.put(workout);
    onWorkoutChanged?.call();
    notifyListeners();
  }

  /// Called when the workout itself was changed from Done, so the Library shows it.
  void Function()? onWorkoutChanged;

  /// How long a set runs before it is asked about ("Still on set 2?"), in ms.
  static const longSetMs = 10 * 60 * 1000;

  int? _askedAbout;

  /// Whether to ask if the set playing now is really still going: it has run for [longSetMs] or
  /// more. True once for a set.
  bool askStillOn() {
    final start = _session.startedAt;
    // A hold ends by itself.
    if (_session.holdEnds != null) return false;
    if ((setMs ?? 0) < longSetMs || start == _askedAbout) return false;
    _askedAbout = start;
    return true;
  }

  /// The set playing now was done, but nobody knows when: it is logged with no time.
  void logUntimed() {
    if (_session.phase != Phase.working) return;
    send(const SetUndone());
    log();
  }

  /// The workout is dropped with nothing kept, as when it is ended with no set logged.
  void discard() {
    if (finished || discarded) return;
    discarded = true;
    onChanged?.call(this);
  }

  /// Whether the workout was dropped ([discard]).
  bool discarded = false;

  /// The phone answers what [event] did: a buzz (and a click) as a set starts or ends, a buzz as a
  /// rest ends with nothing playing by itself, a tick as − or + changes it.
  void _cue(
    SessionEvent event,
    List<SessionEffect> effects, {
    bool timeUp = false,
  }) {
    final feel = this.feel;
    if (feel == null) return;
    for (final effect in effects) {
      switch (effect) {
        case Started(:final ms) when event is Played:
          feel.cue(ms < 0 ? Cue.ready : Cue.play);
        case Started() when event is RestOver:
          feel.cue(Cue.autoplay);
        case Resumed()
            when event is RestOver && !effects.any((e) => e is Started):
          feel.cue(Cue.restOver);
        case Logged():
          feel.cue(timeUp ? Cue.timeUp : Cue.done);
        case Planned() || RestChanged()
            when event is RepsNudged || event is RestNudged:
          feel.cue(Cue.nudge);
        default:
          break;
      }
    }
  }

  /// How long after Now playing opens the first-run guide starts, in ms.
  static const guideDelayMs = 1200.0;

  /// Whether the first-run guide is up.
  bool get guiding => _stage?.guiding ?? false;

  /// Plays the first-run guide again (from the menu).
  void showGuide() {
    final stage = _stage;
    if (_session.phase == Phase.finished || stage == null) return;
    stage.startGuide(after: 200);
    notifyListeners();
  }

  /// Closes the guide (any tap while it shows), and remembers that it was seen.
  void closeGuide() {
    final stage = _stage;
    if (stage == null || !stage.guiding) return;
    stage.closeGuide();
    feel?.markGuided();
    notifyListeners();
  }

  /// Play was pressed: the exercise's first set starts, and later sets autoplay after each rest. A
  /// hold waits a few seconds first, unless it is pressed again.
  void play() {
    _stage?.press();
    send(Played(now()));
  }

  /// Done was pressed after a set: the set is logged with the reps Done shows and its time, or a hold
  /// with how long it was held.
  void done() {
    _stage?.press();
    send(SetLogged(now()));
  }

  /// Log 12 was pressed before Play: a set done already is logged, with no time.
  void log() => send(SetLogged(now()));

  /// − or + was pressed ([by] is -1 or 1): before or during a set it changes that set's reps
  /// (or a hold by five seconds), during a rest it changes the rest by ten seconds.
  void nudge(int by) => send(
    _session.phase == Phase.resting
        ? RestNudged(by * restStep)
        : RepsNudged(by, at: now()),
  );

  /// Undo was pressed: during a set it takes Play back, during a rest the set just logged.
  void undo() => send(const SetUndone());

  /// The rest ring was dragged round to [left] still to go (from 1 to 0); never back.
  void skipRest(double left) {
    final start = _restStartedAt;
    if (start == null) return;
    final gone = ((1 - left.clamp(0.0, 1.0)) * _restMs).round();
    final at = now() - gone;
    if (at < start) _restStartedAt = at;
    _stage?.skipRest(left);
    _watchClock();
  }

  /// How long the workout took, in ms: from its first set to its end (or to now).
  int get workoutMs {
    final start = _startedAt;
    if (start == null) return 0;
    return (_endedAt ?? now()) - start;
  }

  /// Ends the workout without Done: what was logged is kept in the history, as when another
  /// workout is started over it.
  void endQuietly() {
    if (finished) return;
    _quiet = true;
    send(const EndPressed());
  }

  bool _quiet = false;

  /// The workout was over at [at]: Moko gets its points (if any set was logged, and Moko is on), and Done
  /// plays. With [before], the workout as it was, the last Done can be undone for a moment, and it
  /// is kept after that.
  void _finish(int at, {Session? before}) {
    _endedAt = at;
    final totals = _session.totals;
    final growth = this.growth;
    final won = growth == null
        ? null
        : totals.sets > 0
        ? growth.add(_session.workout.id, totals.reps)
        : (
            fromLevel: growth.level,
            fromPoints: growth.points,
            toLevel: growth.level,
            toPoints: growth.points,
          );
    gain = won;
    if (totals.sets > 0) {
      beaten = history?.beatenBy(_session) ?? const [];
      if (before == null) {
        _record();
      } else {
        _beforeEnd = before;
        _keepTimer = Timer(const Duration(milliseconds: undoEndMs), keep);
      }
    }
    if (_quiet) return;
    final evolves = won?.evolves ?? false;
    // The new form's turn is needed a couple of seconds from now.
    if (won != null && evolves) MokoArt.loadTurn(MokoStage.at(won.toLevel));
    _stage?.showDone(
      won?.fromFill ?? 0,
      won?.toFill ?? 0,
      evolves: evolves,
      best: beaten.isNotEmpty,
      undo: canUndoEnd,
    );
  }

  /// Stops the workout's own timer: it is no longer the workout in progress. The page showing it
  /// may still be closing, so it isn't disposed.
  void stop() {
    _timer?.cancel();
    _timer = null;
    _switchTimer?.cancel();
    _keepTimer?.cancel();
    _stopped = true;
    _light();
  }

  bool _stopped = false;

  @override
  void dispose() {
    stop();
    _stage
      ?..onRestOver = null
      ..onHoldStart = null
      ..onHoldOver = null
      ..onTick = null;
    super.dispose();
  }
}
