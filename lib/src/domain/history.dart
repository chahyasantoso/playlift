import 'session.dart';

/// One set's best: the most reps in one set, ties going to the faster set; or, when [timed], the
/// longest hold. [ms] is null for a set logged without Play, which has no time, and for a hold.
final class Best {
  /// Its reps, or its seconds when [timed].
  final int count;
  final int? ms;
  final bool timed;

  const Best(this.count, [this.ms]) : timed = false;

  /// A hold of [count] seconds.
  const Best.held(this.count) : ms = null, timed = true;

  /// Whether this set beats [other]: more reps, or as many in less time. A set with no time never
  /// wins a tie. A hold beats any set from when its exercise was still counted in reps.
  bool beats(Best? other) {
    if (other == null) return true;
    if (timed != other.timed) return timed;
    if (count != other.count) return count > other.count;
    final mine = ms, theirs = other.ms;
    if (mine == null) return false;
    return theirs == null || mine < theirs;
  }

  Map<String, Object?> toJson() => {
    'reps': count,
    'ms': ms,
    if (timed) 'timed': true,
  };

  static Best? fromJson(Object? json) => switch (json) {
    {'reps': final int held, 'timed': true} when held > 0 => Best.held(held),
    {'reps': final int reps, 'ms': final int? ms} when reps > 0 => Best(
      reps,
      ms,
    ),
    _ => null,
  };

  @override
  bool operator ==(Object other) =>
      other is Best &&
      other.count == count &&
      other.ms == ms &&
      other.timed == timed;

  @override
  int get hashCode => Object.hash(count, ms, timed);

  @override
  String toString() => timed ? 'Best.held($count)' : 'Best($count, $ms)';
}

/// One exercise of a past session: the reps of each set logged (or its seconds, when [timed]), and
/// how long each took in ms (null for a set logged without Play).
final class PastExercise {
  final String id;
  final String name;
  final List<int> logged;
  final List<int?> times;

  /// Whether its sets were held for a time, rather than counted in reps.
  final bool timed;

  const PastExercise({
    required this.id,
    required this.name,
    required this.logged,
    required this.times,
    this.timed = false,
  });

  /// This exercise called [name], or with its sets put right as [logged].
  PastExercise copyWith({String? name, List<int>? logged}) => PastExercise(
    id: id,
    name: name ?? this.name,
    logged: logged ?? this.logged,
    times: times,
    timed: timed,
  );

  Best _set(int i) => timed
      ? Best.held(logged[i])
      : Best(logged[i], i < times.length ? times[i] : null);

  /// Which of its sets was the best (the first, of equals), or null when none was logged.
  int? get bestSet {
    int? best;
    for (var i = 0; i < logged.length; i++) {
      if (best == null || _set(i).beats(_set(best))) best = i;
    }
    return best;
  }

  /// Its best set, or null when no set was logged.
  Best? get best => switch (bestSet) {
    final i? => _set(i),
    null => null,
  };

  /// Every rep (or second) logged.
  int get total => logged.fold(0, (a, b) => a + b);

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'logged': logged,
    'times': times,
    if (timed) 'timed': true,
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
        timed: json['timed'] == true,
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
            timed: session.exercise(id).timed,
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
      for (final e in exercises) e.id == id ? e.copyWith(logged: logged) : e,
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
      for (final e in exercises) e.id == id ? e.copyWith(name: name) : e,
    ],
  );

  int get sets => exercises.fold(0, (sum, e) => sum + e.logged.length);
  int get reps => exercises.fold(0, (sum, e) => e.timed ? sum : sum + e.total);

  /// The seconds held in its timed exercises, which are never counted as reps.
  int get held => exercises.fold(0, (sum, e) => e.timed ? sum + e.total : sum);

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
