import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../domain/workout.dart';
import 'player_controller.dart';
import 'workout_store.dart';

/// The workout in progress, if any, at the app's level: it outlives Now playing, so going back to
/// the Library leaves it running (the Library shows it in its mini player), and it is written to
/// [saver] after every change, so it is still there when the app starts again.
class Playing extends ChangeNotifier {
  /// Where the workout in progress is kept between runs; an empty string when there is none.
  final WorkoutSaver saver;

  /// Makes the controller for a new workout.
  final PlayerController Function(Workout workout) make;

  PlayerController? _current;

  Playing({required this.make, WorkoutSaver? saver, PlayerController? resumed})
    : saver = saver ?? MemorySaver() {
    if (resumed != null && resumed.begun) _take(resumed);
  }

  /// The workout in progress, or null when none is. A finished one stays until its Now playing
  /// page has gone ([end]).
  PlayerController? get current => _current;

  /// The workout in progress that has begun and isn't over yet, or null: one only opened, with
  /// nothing played, isn't in progress.
  PlayerController? get live => switch (_current) {
    final player? when player.begun && !player.finished && !player.discarded =>
      player,
    _ => null,
  };

  /// Starts [workout] as the workout in progress, in place of any other (which is dropped as it
  /// is; end it first to keep what it logged).
  ///
  /// With [quiet], nobody is told (the app is being built, opening straight onto it).
  PlayerController start(Workout workout, {bool quiet = false}) {
    _drop();
    final player = make(workout);
    _take(player);
    _save(player);
    if (!quiet) notifyListeners();
    return player;
  }

  /// The workout in progress has ended and its page has gone: there is none now.
  void end() {
    if (_current == null) return;
    _drop();
    saver.write('');
    notifyListeners();
  }

  void _take(PlayerController player) {
    _current = player..onChanged = _changed;
  }

  void _changed(PlayerController player) {
    _save(player);
    notifyListeners();
  }

  void _save(PlayerController player) {
    // One not begun has nothing to come back to. One just ended stays, as before its last Done, for as long as Undo can bring it back.
    final over =
        !player.begun ||
        player.discarded ||
        (player.finished && !player.canUndoEnd);
    saver.write(over ? '' : jsonEncode(player.toJson()));
  }

  void _drop() {
    final player = _current;
    _current = null;
    if (player == null) return;
    player.onChanged = null;
    player.stop();
  }

  @override
  void dispose() {
    _current?.stop();
    super.dispose();
  }
}
