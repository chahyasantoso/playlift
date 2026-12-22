import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/history.dart';
import '../domain/session.dart';
import '../domain/workout.dart';
import '../features/moko/domain/moko_stage.dart';
import '../motion/player_stage.dart';
import '../features/moko/ui/moko_art.dart';
import 'feel.dart';
import 'history_store.dart';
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

  /// Called after every change, to keep the workout in progress on the phone.
  void Function(PlayerController player)? onChanged;

  PlayerStage? _stage;
  Timer? _restTimer;

  PlayerController({
    required Workout workout,
    required this.now,
    this.growth,
    this.history,
    this.store,
    this.feel,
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
        );
        player._session = session;
        player.faces
          ..clear()
          ..add(session.playing!);
        player._startedAt = json['startedAt'] as int?;
        if (session.phase == Phase.resting) {
          player._restStartedAt = json['restStartedAt'] as int?;
          player._restMs = session.restFor(session.playing!) * 1000;
          player._restStartedAt ??= now();
        }
        player._watchRest();
        return player;
      }
    } on Object catch (error) {
      debugPrint(
        'Playlift: the workout in progress could not be read ($error)',
      );
    }
    return null;
  }

  /// The workout in progress as JSON, for [fromJson].
  Map<String, Object?> toJson() => {
    'session': _session.toJson(),
    'startedAt': _startedAt,
    'restStartedAt': _restStartedAt,
  };

  Session get session => _session;

  /// Whether the workout is over.
  bool get finished => _session.phase == Phase.finished;

  /// The stage attached now, while Now playing is on screen.
  PlayerStage? get stage => _stage;

  /// How long the set playing now has run, in ms; null when none plays.
  int? get setMs {
    final start = _session.startedAt;
    if (_session.phase != Phase.working || start == null) return null;
    return now() - start;
  }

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
    stage.onRestOver = _restRanOut;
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
    _watchRest();
  }

  /// Now playing's page has gone with [stage]: the workout runs on without it.
  void detach(PlayerStage stage) {
    if (_stage != stage) return;
    stage.onRestOver = null;
    _stage = null;
    _watchRest();
  }

  /// The stage's ring ran out (or was dragged to its end) on screen. Found well after the rest's
  /// end, the phone was away meanwhile (locked, or the app hidden), so the next set waits on Play.
  void _restRanOut() {
    final left = restLeftMs;
    final late = left == null
        ? false
        : left == 0 && now() - (_restStartedAt! + _restMs) > lateMs;
    send(RestOver(now(), autoplay: !late));
  }

  /// How long after a rest's end it counts as found late, in ms.
  static const lateMs = 1500;

  /// While no stage is attached, a timer ends the rest on time; it then waits on Play.
  void _watchRest() {
    _restTimer?.cancel();
    _restTimer = null;
    final left = restLeftMs;
    if (_stopped || _stage != null || left == null) return;
    _restTimer = Timer(Duration(milliseconds: left), () {
      _restTimer = null;
      send(RestOver(now(), autoplay: false));
    });
  }

  /// Exercise [id]'s best set before this workout, or null when it has none.
  Best? bestOf(String id) => history?.bestOf(id);

  /// Hands [event] to the session's rules, and the stage (if any) plays what changed.
  void send(SessionEvent event) {
    final (next, effects) = step(_session, event);
    if (identical(next, _session) && effects.isEmpty) return;
    _session = next;
    for (final effect in effects) {
      if (effect is Switched) faces.add(effect.to);
      if (effect is Started || effect is Logged) _startedAt ??= now();
      if (effect is Rested) {
        _restStartedAt = now();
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
    _cue(event, effects);
    _stage?.apply(next, effects);
    if (effects.any((e) => e is Finished)) _finish();
    _watchRest();
    onChanged?.call(this);
    notifyListeners();
  }

  /// The phone answers what [event] did: a buzz (and a click) as a set starts or ends, a tick as
  /// − or + changes it.
  void _cue(SessionEvent event, List<SessionEffect> effects) {
    final feel = this.feel;
    if (feel == null) return;
    for (final effect in effects) {
      switch (effect) {
        case Started() when event is Played:
          feel.cue(Cue.play);
        case Started() when event is RestOver:
          feel.cue(Cue.autoplay);
        case Logged():
          feel.cue(Cue.done);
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

  /// Play was pressed: the exercise's first set starts, and later sets autoplay after each rest.
  void play() {
    _stage?.press();
    send(Played(now()));
  }

  /// Done was pressed after a set: the set is logged with the reps Done shows and its time.
  void done() {
    _stage?.press();
    send(SetLogged(now()));
  }

  /// Log 12 was pressed before Play: a set done already is logged, with no time.
  void log() => send(SetLogged(now()));

  /// − or + was pressed ([by] is -1 or 1): before or during a set it changes that set's reps,
  /// during a rest it changes the rest by ten seconds.
  void nudge(int by) => send(
    _session.phase == Phase.resting
        ? RestNudged(by * restStep)
        : RepsNudged(by),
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
    _watchRest();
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

  /// The workout is over: Moko gets its points (if any set was logged, and Moko is on), and Done
  /// plays.
  void _finish() {
    _endedAt = now();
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
      beaten = history?.record(_session, ms: workoutMs) ?? const [];
      store?.rememberRests(_session.rests);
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
    );
  }

  /// Stops the workout's own timer: it is no longer the workout in progress. The page showing it
  /// may still be closing, so it isn't disposed.
  void stop() {
    _restTimer?.cancel();
    _restTimer = null;
    _stopped = true;
  }

  bool _stopped = false;

  @override
  void dispose() {
    stop();
    _stage?.onRestOver = null;
    super.dispose();
  }
}
