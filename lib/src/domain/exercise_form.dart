import 'draft.dart' show Setting, rangeOf;
import 'workout.dart';

/// The most letters an exercise's name takes.
const maxExerciseName = 24;

/// One of the user's own exercises being made, or changed, on Add's blank track: its name, and the
/// sets, reps and rest it starts with in a workout. Pure: each change returns a new form.
final class ExerciseForm {
  /// The id of the exercise being changed, or null for a new one.
  final String? id;
  final String name;
  final int sets;
  final int reps;
  final int restSeconds;

  /// Whether a number was set by hand: until then a new exercise with the name of one on the list
  /// takes that one's numbers.
  final bool set;

  const ExerciseForm._({
    this.id,
    required this.name,
    required this.sets,
    required this.reps,
    required this.restSeconds,
    required this.set,
  });

  /// A new exercise: no name yet, 3 sets of 10 and half a minute of rest.
  static const blank = ExerciseForm._(
    name: '',
    sets: 3,
    reps: 10,
    restSeconds: 30,
    set: false,
  );

  /// A form to change [exercise].
  ExerciseForm.of(Exercise exercise)
    : this._(
        id: exercise.id,
        name: exercise.name,
        sets: exercise.sets,
        reps: exercise.reps,
        restSeconds: exercise.restSeconds,
        set: true,
      );

  /// Whether it changes an exercise rather than making one.
  bool get changing => id != null;

  bool get named => name.trim().isNotEmpty;

  /// The form with [name]. While no number was set by hand, its numbers are those of [match], the
  /// exercise on the list with that name, or the blank form's.
  ExerciseForm called(String name, {Exercise? match}) => set
      ? _with(name: name)
      : _with(
          name: name,
          sets: match?.sets ?? blank.sets,
          reps: match?.reps ?? blank.reps,
          restSeconds: match?.restSeconds ?? blank.restSeconds,
        );

  /// The form with [setting] [steps] steps up (or down, when negative), within its range.
  ExerciseForm change(Setting setting, int steps) {
    final range = rangeOf(setting);
    int moved(int value) =>
        (value + steps * range.step).clamp(range.min, range.max);
    return switch (setting) {
      Setting.sets => _with(sets: moved(sets), set: true),
      Setting.reps => _with(reps: moved(reps), set: true),
      Setting.rest => _with(restSeconds: moved(restSeconds), set: true),
    };
  }

  /// What it holds as the exercise [id].
  Exercise toExercise(String id) => Exercise(
    id: id,
    name: name.trim(),
    sets: sets,
    reps: reps,
    restSeconds: restSeconds,
  );

  ExerciseForm _with({
    String? name,
    int? sets,
    int? reps,
    int? restSeconds,
    bool? set,
  }) => ExerciseForm._(
    id: id,
    name: name ?? this.name,
    sets: sets ?? this.sets,
    reps: reps ?? this.reps,
    restSeconds: restSeconds ?? this.restSeconds,
    set: set ?? this.set,
  );
}
