/// One exercise of a workout: a track on the album.
final class Exercise {
  /// Unique within its workout.
  final String id;
  final String name;

  /// How many sets, and how many reps make a set.
  final int sets;
  final int reps;

  /// How long the rest after each set lasts, in seconds: 30 unless a workout says otherwise.
  final int restSeconds;

  const Exercise({
    required this.id,
    required this.name,
    required this.sets,
    required this.reps,
    this.restSeconds = 30,
  });
}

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

  /// The track number of [id] on the album, from 1.
  int track(String id) => exercises.indexWhere((e) => e.id == id) + 1;
}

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
      Exercise(
        id: 'plank',
        name: 'Plank hold',
        sets: 3,
        reps: 1,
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
