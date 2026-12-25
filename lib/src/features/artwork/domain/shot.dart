import 'package:flutter/foundation.dart' show immutable;

import '../../../domain/session.dart';
import '../../../domain/workout.dart';
import 'movement.dart';

/// What the artwork shows for where the workout is. Two equal shots are the same scene, so the
/// artwork changes only as the shot does.
@immutable
sealed class Shot {
  const Shot();

  /// The shot for [session].
  factory Shot.of(Session session) {
    final exercise = session.current;
    if (exercise == null) return const FinishedShot();
    final track = session.workout.track(exercise.id) - 1;
    return switch (session.phase) {
      Phase.ready => CoverShot(track),
      Phase.working => SetShot(
        track,
        movementOf(exercise),
        set: session.progressOf(exercise.id).sets + 1,
      ),
      Phase.resting => RestShot(track),
      Phase.finished => const FinishedShot(),
    };
  }

  /// The shot a workout's cover is a still of: its first exercise, under way.
  factory Shot.posterOf(Workout workout) => SetShot(
    0,
    workout.exercises.isEmpty
        ? Movement.press
        : movementOf(workout.exercises.first),
    set: workout.exercises.length,
  );
}

/// The exercise on [track] (from 0) waits on Play: the plate, large, as a record's cover.
final class CoverShot extends Shot {
  final int track;
  const CoverShot(this.track);

  @override
  bool operator ==(Object other) => other is CoverShot && other.track == track;

  @override
  int get hashCode => Object.hash(CoverShot, track);
}

/// Set number [set] of the exercise on [track] plays.
final class SetShot extends Shot {
  final int track;
  final Movement movement;
  final int set;
  const SetShot(this.track, this.movement, {required this.set});

  @override
  bool operator ==(Object other) =>
      other is SetShot &&
      other.track == track &&
      other.movement == movement &&
      other.set == set;

  @override
  int get hashCode => Object.hash(SetShot, track, movement, set);
}

/// A rest after a set of the exercise on [track].
final class RestShot extends Shot {
  final int track;
  const RestShot(this.track);

  @override
  bool operator ==(Object other) => other is RestShot && other.track == track;

  @override
  int get hashCode => Object.hash(RestShot, track);
}

/// The workout is over.
final class FinishedShot extends Shot {
  const FinishedShot();
}
