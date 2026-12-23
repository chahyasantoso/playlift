/// One exercise of a workout: a track on the album.
final class Exercise {
  /// Unique within its workout.
  final String id;
  final String name;

  /// How many sets, and how many reps make a set (1 for a [timed] exercise).
  final int sets;
  final int reps;

  /// How long each set is held, in seconds, or null for an exercise counted in reps.
  final int? seconds;

  /// How long the rest after each set lasts, in seconds: 30 unless a workout says otherwise.
  final int restSeconds;

  const Exercise({
    required this.id,
    required this.name,
    required this.sets,
    required this.reps,
    this.restSeconds = 30,
  }) : seconds = null;

  /// An exercise whose sets are held for [seconds].
  const Exercise.timed({
    required this.id,
    required this.name,
    required this.sets,
    required int this.seconds,
    this.restSeconds = 30,
  }) : reps = 1;

  const Exercise._({
    required this.id,
    required this.name,
    required this.sets,
    required this.reps,
    required this.seconds,
    required this.restSeconds,
  });

  /// Whether its sets are counted in time rather than reps.
  bool get timed => seconds != null;

  /// What makes a set: its reps, or its seconds when [timed].
  int get goal => seconds ?? reps;

  Exercise copyWith({
    String? id,
    String? name,
    int? sets,
    int? reps,
    int? seconds,
    int? restSeconds,
  }) => Exercise._(
    id: id ?? this.id,
    name: name ?? this.name,
    sets: sets ?? this.sets,
    reps: reps ?? this.reps,
    seconds: seconds ?? this.seconds,
    restSeconds: restSeconds ?? this.restSeconds,
  );

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'sets': sets,
    'reps': reps,
    'seconds': ?seconds,
    'rest': restSeconds,
  };

  /// The exercise [json] holds, as [toJson] wrote it; throws [FormatException] when it is not.
  factory Exercise.fromJson(Object? json) {
    if (json case {
      'id': final String id,
      'name': final String name,
      'sets': final int sets,
      'reps': final int reps,
      'rest': final int rest,
    }) {
      return Exercise._(
        id: id,
        name: name,
        sets: sets,
        reps: reps,
        seconds: json['seconds'] as int?,
        restSeconds: rest,
      );
    }
    throw FormatException('not an exercise: $json');
  }

  @override
  bool operator ==(Object other) =>
      other is Exercise &&
      other.id == id &&
      other.name == name &&
      other.sets == sets &&
      other.reps == reps &&
      other.seconds == seconds &&
      other.restSeconds == restSeconds;

  @override
  int get hashCode => Object.hash(id, name, sets, reps, seconds, restSeconds);
}

/// Whether [a] and [b] name the same exercise: capitals and spare spaces don't matter.
bool sameName(String a, String b) => _plain(a) == _plain(b);

String _plain(String name) =>
    name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// A workout: an album whose tracks are its exercises, in the order it was written.
final class Workout {
  final String id;
  final String title;

  /// The cover's colour, as 0xAARRGGBB, so the domain needs no Flutter.
  final int cover;
  final List<Exercise> exercises;

  const Workout({
    required this.id,
    required this.title,
    required this.cover,
    required this.exercises,
  });

  /// The exercise with [id]; throws when there is none.
  Exercise exercise(String id) => exercises.firstWhere((e) => e.id == id);

  /// This workout with exercise [id] at [sets] sets.
  Workout withSets(String id, int sets) => Workout(
    id: this.id,
    title: title,
    cover: cover,
    exercises: [
      for (final e in exercises) e.id == id ? e.copyWith(sets: sets) : e,
    ],
  );

  /// This workout with exercise [id] called [name]; itself when it has no such exercise.
  Workout renamed(String id, String name) =>
      !exercises.any((e) => e.id == id && e.name != name)
      ? this
      : Workout(
          id: this.id,
          title: title,
          cover: cover,
          exercises: [
            for (final e in exercises) e.id == id ? e.copyWith(name: name) : e,
          ],
        );

  /// The track number of [id] on the album, from 1.
  int track(String id) => exercises.indexWhere((e) => e.id == id) + 1;

  Map<String, Object> toJson() => {
    'id': id,
    'title': title,
    'cover': cover,
    'exercises': [for (final exercise in exercises) exercise.toJson()],
  };

  /// The workout [json] holds, as [toJson] wrote it; throws [FormatException] when it is not.
  factory Workout.fromJson(Object? json) {
    if (json case {
      'id': final String id,
      'title': final String title,
      'cover': final int cover,
      'exercises': final List<Object?> exercises,
    }) {
      return Workout(
        id: id,
        title: title,
        cover: cover,
        exercises: [for (final e in exercises) Exercise.fromJson(e)],
      );
    }
    throw FormatException('not a workout: $json');
  }
}

/// [workout] with its planks held for a time: they were counted in reps before exercises could be,
/// as 1 rep, which is 45 seconds now. Reps set to 5 or more can only have meant seconds.
Workout withPlanksHeld(Workout workout) {
  bool old(Exercise e) => !e.timed && RegExp(r'^plank(-\d+)?$').hasMatch(e.id);
  if (!workout.exercises.any(old)) return workout;
  return Workout(
    id: workout.id,
    title: workout.title,
    cover: workout.cover,
    exercises: [
      for (final e in workout.exercises)
        if (old(e))
          Exercise.timed(
            id: e.id,
            name: e.name,
            sets: e.sets,
            seconds: e.reps < 5 ? 45 : (e.reps / 5).round() * 5,
            restSeconds: e.restSeconds,
          )
        else
          e,
    ],
  );
}

/// The colours a cover can take, as 0xAARRGGBB: the five workouts' own, then three more. A new
/// workout takes the next one round, and a tap on its cover in the editor turns it to the next.
const coverColors = <int>[
  0xFFFF5A1F,
  0xFFFFB21F,
  0xFFE8E2D6,
  0xFF2F80FF,
  0xFF7CF05A,
  0xFFB45AFF,
  0xFFFF4D8D,
  0xFF19C6B4,
];

/// The exercises the editor offers to add, each with its usual sets, reps and rest: every one the
/// starting [library] uses among them, so one taken off a workout can be added back.
const catalog = <Exercise>[
  Exercise(id: 'bench', name: 'Bench press', sets: 3, reps: 8, restSeconds: 90),
  Exercise(id: 'incline', name: 'Incline press', sets: 3, reps: 10),
  Exercise(id: 'pushup', name: 'Push-up', sets: 3, reps: 15, restSeconds: 45),
  Exercise(id: 'fly', name: 'Cable fly', sets: 3, reps: 12),
  Exercise(id: 'dips', name: 'Dips', sets: 3, reps: 8),
  Exercise(id: 'pullup', name: 'Pull-up', sets: 3, reps: 8, restSeconds: 90),
  Exercise(id: 'pulldown', name: 'Lat pulldown', sets: 3, reps: 10),
  Exercise(id: 'seatedrow', name: 'Seated row', sets: 3, reps: 10),
  Exercise(id: 'row', name: 'Barbell row', sets: 3, reps: 8, restSeconds: 90),
  Exercise(
    id: 'facepull',
    name: 'Face pull',
    sets: 3,
    reps: 15,
    restSeconds: 45,
  ),
  Exercise(
    id: 'deadlift',
    name: 'Deadlift',
    sets: 3,
    reps: 5,
    restSeconds: 150,
  ),
  Exercise(id: 'squat', name: 'Back squat', sets: 4, reps: 6, restSeconds: 120),
  Exercise(
    id: 'rdl',
    name: 'Romanian deadlift',
    sets: 3,
    reps: 10,
    restSeconds: 90,
  ),
  Exercise(id: 'press', name: 'Leg press', sets: 3, reps: 10, restSeconds: 90),
  Exercise(id: 'lunge', name: 'Walking lunge', sets: 3, reps: 12),
  Exercise(id: 'legcurl', name: 'Leg curl', sets: 3, reps: 12, restSeconds: 45),
  Exercise(id: 'calf', name: 'Calf raise', sets: 3, reps: 15, restSeconds: 45),
  Exercise(id: 'shoulder', name: 'Shoulder press', sets: 3, reps: 10),
  Exercise(
    id: 'ohp',
    name: 'Overhead press',
    sets: 3,
    reps: 8,
    restSeconds: 90,
  ),
  Exercise(id: 'lateral', name: 'Lateral raise', sets: 3, reps: 15),
  Exercise(id: 'curl', name: 'Bicep curl', sets: 3, reps: 12),
  Exercise(id: 'hammer', name: 'Hammer curl', sets: 3, reps: 12),
  Exercise(id: 'pushdown', name: 'Cable pushdown', sets: 3, reps: 12),
  Exercise.timed(
    id: 'plank',
    name: 'Plank hold',
    sets: 3,
    seconds: 45,
    restSeconds: 45,
  ),
  Exercise(
    id: 'crunch',
    name: 'Cable crunch',
    sets: 3,
    reps: 15,
    restSeconds: 45,
  ),
  Exercise(id: 'raise', name: 'Hanging leg raise', sets: 3, reps: 10),
];

/// The made-up library the prototype starts with.
const library = <Workout>[
  Workout(
    id: 'arm',
    title: 'Arm day',
    cover: 0xFFFF5A1F,
    exercises: [
      Exercise(id: 'curl', name: 'Bicep curl', sets: 3, reps: 12),
      Exercise(id: 'hammer', name: 'Hammer curl', sets: 3, reps: 12),
      Exercise(id: 'pushdown', name: 'Cable pushdown', sets: 3, reps: 12),
      Exercise(id: 'dips', name: 'Dips', sets: 3, reps: 8),
    ],
  ),
  Workout(
    id: 'leg',
    title: 'Leg day',
    cover: 0xFFFFB21F,
    exercises: [
      Exercise(
        id: 'squat',
        name: 'Back squat',
        sets: 4,
        reps: 6,
        restSeconds: 120,
      ),
      Exercise(id: 'lunge', name: 'Walking lunge', sets: 3, reps: 12),
      Exercise(
        id: 'press',
        name: 'Leg press',
        sets: 3,
        reps: 10,
        restSeconds: 90,
      ),
      Exercise(
        id: 'calf',
        name: 'Calf raise',
        sets: 3,
        reps: 15,
        restSeconds: 45,
      ),
    ],
  ),
  Workout(
    id: 'push',
    title: 'Push',
    cover: 0xFFE8E2D6,
    exercises: [
      Exercise(
        id: 'bench',
        name: 'Bench press',
        sets: 4,
        reps: 8,
        restSeconds: 120,
      ),
      Exercise(
        id: 'ohp',
        name: 'Overhead press',
        sets: 3,
        reps: 8,
        restSeconds: 90,
      ),
      Exercise(id: 'fly', name: 'Cable fly', sets: 3, reps: 12),
    ],
  ),
  Workout(
    id: 'pull',
    title: 'Pull',
    cover: 0xFF2F80FF,
    exercises: [
      Exercise(
        id: 'deadlift',
        name: 'Deadlift',
        sets: 3,
        reps: 5,
        restSeconds: 150,
      ),
      Exercise(
        id: 'row',
        name: 'Barbell row',
        sets: 3,
        reps: 8,
        restSeconds: 90,
      ),
      Exercise(id: 'pulldown', name: 'Lat pulldown', sets: 3, reps: 10),
    ],
  ),
  Workout(
    id: 'core',
    title: 'Core',
    cover: 0xFF7CF05A,
    exercises: [
      Exercise.timed(
        id: 'plank',
        name: 'Plank hold',
        sets: 3,
        seconds: 45,
        restSeconds: 45,
      ),
      Exercise(
        id: 'crunch',
        name: 'Cable crunch',
        sets: 3,
        reps: 15,
        restSeconds: 45,
      ),
      Exercise(id: 'raise', name: 'Hanging leg raise', sets: 3, reps: 10),
    ],
  ),
];
