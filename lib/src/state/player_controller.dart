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

/// Now playing's state: the session, and what the plate shows on each of its sides. Each tap goes
/// through the session's rules (`step`), and the stage plays what changed.
class PlayerController extends ChangeNotifier {
  final PlayerStage stage;
  Session _session;

  /// The exercise on each side the plate has turned to, from the first: the plate shows side
  /// `n` where it has turned `n` half turns.
  final List<String> faces;

  /// Whether the queue's sheet is up.
  bool queueOpen = false;

  /// Moko as it grows: a finished workout adds its reps to Moko's points. Null while Moko is
  /// off, and then nothing grows.
  final MokoGrowth? growth;

  /// When the workout's first set started (or was logged), and when it ended, on the app's clock.
  int? _startedAt;
  int? _endedAt;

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

  PlayerController({
    required this.stage,
    required Workout workout,
    this.growth,
    this.history,
    this.store,
    this.feel,
  }) : _session = Session.start(workout),
       faces = [workout.exercises.first.id] {
    stage
      ..onRestOver = (() => send(RestOver(stage.now)))
      ..placeQueue(_session);
    // The first time Now playing opens, the guide shows how Play and Done work, once the cover
    // has landed on the plate.
    if (feel != null && !feel!.guided && _session.phase != Phase.finished) {
      stage.startGuide(after: guideDelayMs);
    }
  }

  Session get session => _session;

  /// Exercise [id]'s best set before this workout, or null when it has none.
  Best? bestOf(String id) => history?.bestOf(id);

  /// Hands [event] to the session's rules, and the stage plays what changed.
  void send(SessionEvent event) {
    final (next, effects) = step(_session, event);
    if (identical(next, _session) && effects.isEmpty) return;
    _session = next;
    for (final effect in effects) {
      if (effect is Switched) faces.add(effect.to);
      if (effect is Started || effect is Logged) _startedAt ??= stage.now;
    }
    _cue(event, effects);
    stage.apply(next, effects);
    if (effects.any((e) => e is Finished)) _finish();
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

  /// Play was pressed: the exercise's first set starts, and later sets autoplay after each rest.
  /// How long after Now playing opens the first-run guide starts, in ms.
  static const guideDelayMs = 1200.0;

  /// Whether the first-run guide is up.
  bool get guiding => stage.guiding;

  /// Plays the first-run guide again (from the menu).
  void showGuide() {
    if (_session.phase == Phase.finished) return;
    stage.startGuide(after: 200);
    notifyListeners();
  }

  /// Closes the guide (any tap while it shows), and remembers that it was seen.
  void closeGuide() {
    if (!stage.guiding) return;
    stage.closeGuide();
    feel?.markGuided();
    notifyListeners();
  }

  void play() {
    stage.press();
    send(Played(stage.now));
  }

  /// Done was pressed after a set: the set is logged with the reps Done shows and its time.
  void done() {
    stage.press();
    send(SetLogged(stage.now));
  }

  /// Log 12 was pressed before Play: a set done already is logged, with no time.
  void log() => send(SetLogged(stage.now));

  /// − or + was pressed ([by] is -1 or 1): before or during a set it changes that set's reps,
  /// during a rest it changes the rest by ten seconds.
  void nudge(int by) => send(
    _session.phase == Phase.resting
        ? RestNudged(by * restStep)
        : RepsNudged(by),
  );

  /// Undo was pressed: during a set it takes Play back, during a rest the set just logged.
  void undo() => send(const SetUndone());

  /// How long the workout took, in ms: from its first set to its end (or to now).
  int get workoutMs {
    final start = _startedAt;
    if (start == null) return 0;
    return (_endedAt ?? stage.now) - start;
  }

  /// The workout is over: Moko gets its points (if any set was logged, and Moko is on), and Done
  /// plays.
  void _finish() {
    _endedAt = stage.now;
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
    final evolves = won?.evolves ?? false;
    // The new form's turn is needed a couple of seconds from now.
    if (won != null && evolves) MokoArt.loadTurn(MokoStage.at(won.toLevel));
    stage.showDone(
      won?.fromFill ?? 0,
      won?.toFill ?? 0,
      evolves: evolves,
      best: beaten.isNotEmpty,
    );
  }

  /// Opens or closes the queue's sheet; closing it scrolls it back to the playing exercise.
  void showQueue(bool open) {
    if (open == queueOpen) return;
    queueOpen = open;
    stage.openQueue(open ? 1 : 0);
    if (!open) stage.placeQueue(_session, browse: 0);
    notifyListeners();
  }

  @override
  void dispose() {
    stage.onRestOver = null;
    super.dispose();
  }
}
