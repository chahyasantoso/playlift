import 'draft.dart' show Setting, rangeOf;
import 'workout.dart';

/// The most letters an exercise's name takes.
const maxExerciseName = 24;

/// One of the user's own exercises being made, or changed, on Add's blank track: its name, whether
/// its sets are counted in reps or time, and the sets, reps (or seconds) and rest it starts with in a
/// workout. Pure: each change returns a new form.
final class ExerciseForm {
  /// The id of the exercise being changed, or null for a new one.
  final String? id;
  final String name;
  final int sets;
  final int reps;

  /// How long each set is held, when [timed]. Both numbers are kept, so going from reps to time and
  /// back loses neither.
  final int seconds;

  /// Whether its sets are counted in time: as [picked], or as the exercise on the list with its name
  /// is.
  final bool timed;

  /// Whether time was picked for it.
  final bool picked;
  final int restSeconds;

  /// Whether a number was set by hand: until then a new exercise with the name of one on the list
  /// takes that one's numbers.
  final bool set;

  const ExerciseForm._({
    this.id,
    required this.name,
    required this.sets,
    required this.reps,
    required this.seconds,
    required this.timed,
    required this.picked,
    required this.restSeconds,
    required this.set,
  });

  /// A new exercise: no name yet, 3 sets of 10 (or of 45 seconds) and half a minute of rest.
  static const blank = ExerciseForm._(
    name: '',
    sets: 3,
    reps: 10,
    seconds: 45,
    timed: false,
    picked: false,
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
        seconds: exercise.seconds ?? blank.seconds,
        timed: exercise.timed,
        picked: exercise.timed,
        restSeconds: exercise.restSeconds,
        set: true,
      );

  /// Whether it changes an exercise rather than making one.
  bool get changing => id != null;

  bool get named => name.trim().isNotEmpty;

  /// The form with [name]. A new one is counted as [match] is, the exercise on the list with that
  /// name; while no number was set by hand, its numbers are that one's too, or the blank form's.
  ExerciseForm called(String name, {Exercise? match}) {
    final timed = changing ? this.timed : match?.timed ?? picked;
    if (set) return _with(name: name, timed: timed);
    return _with(
      name: name,
      timed: timed,
      sets: match?.sets ?? blank.sets,
      reps: match == null || match.timed ? blank.reps : match.reps,
      seconds: match?.seconds ?? blank.seconds,
      restSeconds: match?.restSeconds ?? blank.restSeconds,
    );
  }

  /// The form of a new exercise counted in time, or in reps.
  ExerciseForm countedIn({required bool time}) =>
      changing ? this : _with(timed: time, picked: time);

  /// The form with [setting] [steps] steps up (or down, when negative), within its range.
  ExerciseForm change(Setting setting, int steps) {
    final range = rangeOf(setting);
    int moved(int value) =>
        (value + steps * range.step).clamp(range.min, range.max);
    return switch (setting) {
      Setting.sets => _with(sets: moved(sets), set: true),
      Setting.reps => _with(reps: moved(reps), set: true),
      Setting.time => _with(seconds: moved(seconds), set: true),
      Setting.rest => _with(restSeconds: moved(restSeconds), set: true),
    };
  }

  /// What it holds as the exercise [id].
  Exercise toExercise(String id) => timed
      ? Exercise.timed(
          id: id,
          name: name.trim(),
          sets: sets,
          seconds: seconds,
          restSeconds: restSeconds,
        )
      : Exercise(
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
    int? seconds,
    bool? timed,
    bool? picked,
    int? restSeconds,
    bool? set,
  }) => ExerciseForm._(
    id: id,
    name: name ?? this.name,
    sets: sets ?? this.sets,
    reps: reps ?? this.reps,
    seconds: seconds ?? this.seconds,
    timed: timed ?? this.timed,
    picked: picked ?? this.picked,
    restSeconds: restSeconds ?? this.restSeconds,
    set: set ?? this.set,
  );
}
