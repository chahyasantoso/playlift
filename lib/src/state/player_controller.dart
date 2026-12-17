import 'package:flutter/foundation.dart';

import '../domain/session.dart';
import '../domain/workout.dart';
import '../motion/player_stage.dart';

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

  PlayerController({required this.stage, required Workout workout})
    : _session = Session.start(workout),
      faces = [workout.exercises.first.id] {
    stage
      ..onRestOver = (() => send(RestOver(stage.now)))
      ..placeQueue(_session);
  }

  Session get session => _session;

  /// Hands [event] to the session's rules, and the stage plays what changed.
  void send(SessionEvent event) {
    final (next, effects) = step(_session, event);
    if (identical(next, _session) && effects.isEmpty) return;
    _session = next;
    for (final effect in effects) {
      if (effect is Switched) faces.add(effect.to);
    }
    stage.apply(next, effects);
    notifyListeners();
  }

  /// Play was pressed: the exercise's first set starts, and later sets autoplay after each rest.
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
