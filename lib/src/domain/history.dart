import 'session.dart';

/// One set's best: the most reps in one set, ties going to the faster set. [ms] is null for a set
/// logged without Play, which has no time.
final class Best {
  final int reps;
  final int? ms;

  const Best(this.reps, [this.ms]);

  /// Whether this set beats [other]: more reps, or as many in less time. A set with no time never
  /// wins a tie.
  bool beats(Best? other) {
    if (other == null) return true;
    if (reps != other.reps) return reps > other.reps;
    final mine = ms, theirs = other.ms;
    if (mine == null) return false;
    return theirs == null || mine < theirs;
  }

  Map<String, Object?> toJson() => {'reps': reps, 'ms': ms};

  static Best? fromJson(Object? json) => switch (json) {
    {'reps': final int reps, 'ms': final int? ms} when reps > 0 => Best(
      reps,
      ms,
    ),
    _ => null,
  };

  @override
  bool operator ==(Object other) =>
      other is Best && other.reps == reps && other.ms == ms;

  @override
  int get hashCode => Object.hash(reps, ms);

  @override
  String toString() => 'Best($reps, $ms)';
}

/// One exercise of a past session: the reps of each set logged, and how long each took in ms
/// (null for a set logged without Play).
final class PastExercise {
  final String id;
  final String name;
  final List<int> logged;
  final List<int?> times;

  const PastExercise({
    required this.id,
    required this.name,
    required this.logged,
    required this.times,
  });

  /// Its best set, or null when no set was logged.
  Best? get best {
    Best? best;
    for (var i = 0; i < logged.length; i++) {
      final set = Best(logged[i], i < times.length ? times[i] : null);
      if (set.beats(best)) best = set;
    }
    return best;
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'logged': logged,
    'times': times,
  };

  factory PastExercise.fromJson(Object? json) {
    if (json
        case {
          'id': final String id,
          'name': final String name,
          'logged': final List<Object?> logged,
          'times': final List<Object?> times,
        }
        when logged.every((r) => r is int) && times.every((t) => t is int?)) {
      return PastExercise(
        id: id,
        name: name,
        logged: logged.cast<int>(),
        times: times.cast<int?>(),
      );
    }
    throw FormatException('not a past exercise: $json');
  }
}

/// A finished workout, as it was played: kept even when the workout itself is later changed or
/// deleted, so it carries the title and cover it had.
final class PastSession {
  /// Counts up from 1 with each session finished, so a newer one has a bigger number.
  final int serial;
  final String workoutId;
  final String title;
  final int cover;

  /// When it ended.
  final DateTime finishedAt;

  /// How long it took, from its first set to its end, in ms.
  final int ms;

  /// The exercises that had a set logged, in the order they were played.
  final List<PastExercise> exercises;

  const PastSession({
    required this.serial,
    required this.workoutId,
    required this.title,
    required this.cover,
    required this.finishedAt,
    required this.ms,
    required this.exercises,
  });

  /// [session] as it ended at [finishedAt], having taken [ms].
  factory PastSession.of(
    Session session, {
    required int serial,
    required DateTime finishedAt,
    required int ms,
  }) => PastSession(
    serial: serial,
    workoutId: session.workout.id,
    title: session.workout.title,
    cover: session.workout.cover,
    finishedAt: finishedAt,
    ms: ms,
    exercises: [
      for (final id in session.queue)
        if (session.progressOf(id) case final p when p.sets > 0)
          PastExercise(
            id: id,
            name: session.exercise(id).name,
            logged: p.logged,
            times: p.times,
          ),
    ],
  );

  /// This session with exercise [id]'s sets put right as [logged]; their times stay.
  PastSession fixed(String id, List<int> logged) => PastSession(
    serial: serial,
    workoutId: workoutId,
    title: title,
    cover: cover,
    finishedAt: finishedAt,
    ms: ms,
    exercises: [
      for (final e in exercises)
        e.id == id
            ? PastExercise(
                id: e.id,
                name: e.name,
                logged: logged,
                times: e.times,
              )
            : e,
    ],
  );

  /// This session with exercise [id] called [name].
  PastSession renamed(String id, String name) => PastSession(
    serial: serial,
    workoutId: workoutId,
    title: title,
    cover: cover,
    finishedAt: finishedAt,
    ms: ms,
    exercises: [
      for (final e in exercises)
        e.id == id
            ? PastExercise(id: id, name: name, logged: e.logged, times: e.times)
            : e,
    ],
  );

  int get sets => exercises.fold(0, (sum, e) => sum + e.logged.length);
  int get reps =>
      exercises.fold(0, (sum, e) => sum + e.logged.fold(0, (a, b) => a + b));

  Map<String, Object?> toJson() => {
    'serial': serial,
    'workout': workoutId,
    'title': title,
    'cover': cover,
    'finishedAt': finishedAt.toIso8601String(),
    'ms': ms,
    'exercises': [for (final e in exercises) e.toJson()],
  };

  factory PastSession.fromJson(Object? json) {
    if (json case {
      'serial': final int serial,
      'workout': final String workoutId,
      'title': final String title,
      'cover': final int cover,
      'finishedAt': final String finishedAt,
      'ms': final int ms,
      'exercises': final List<Object?> exercises,
    }) {
      return PastSession(
        serial: serial,
        workoutId: workoutId,
        title: title,
        cover: cover,
        finishedAt: DateTime.parse(finishedAt),
        ms: ms,
        exercises: [for (final e in exercises) PastExercise.fromJson(e)],
      );
    }
    throw FormatException('not a past session: $json');
  }
}
