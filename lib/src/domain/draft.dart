import 'session.dart' show holdStep, maxHold, maxSets, minHold;
import 'workout.dart';

/// What a track row's − and + change: [time] in place of [reps] for a timed exercise.
enum Setting { sets, reps, time, rest }

/// The smallest and largest value of each [Setting], and one step: rest goes in 15 s steps, and
/// the time a set is held in 5 s ones.
({int min, int max, int step}) rangeOf(Setting setting) => switch (setting) {
  Setting.sets => (min: 1, max: maxSets, step: 1),
  Setting.reps => (min: 1, max: 50, step: 1),
  Setting.time => (min: minHold, max: maxHold, step: holdStep),
  Setting.rest => (min: 0, max: 300, step: 15),
};

/// A workout being made or changed in the editor: its name, its cover's colour and its exercises
/// in order. Pure: each change returns a new draft, and nothing is kept until it is saved
/// ([toWorkout]).
final class Draft {
  /// The id of the workout being changed, or null for a new one.
  final String? id;
  final String title;

  /// The cover's colour, as 0xAARRGGBB, one of [coverColors].
  final int cover;
  final List<Exercise> exercises;

  const Draft({
    this.id,
    this.title = '',
    required this.cover,
    this.exercises = const [],
  });

  /// A blank album for a new workout, in the [nth] colour round [coverColors].
  factory Draft.blank(int nth) =>
      Draft(cover: coverColors[nth % coverColors.length]);

  /// A draft of [workout], to change it.
  factory Draft.of(Workout workout) => Draft(
    id: workout.id,
    title: workout.title,
    cover: workout.cover,
    exercises: workout.exercises,
  );

  /// Whether it can be saved: it has a name and at least one exercise.
  bool get canSave => title.trim().isNotEmpty && exercises.isNotEmpty;

  /// The draft with a new name.
  Draft named(String title) => _with(title: title);

  /// The draft with the cover turned to the next colour round [coverColors].
  Draft nextCover() {
    final at = coverColors.indexOf(cover);
    return _with(cover: coverColors[(at + 1) % coverColors.length]);
  }

  /// The exercises of [catalog] not on the draft yet, by name: what Add still offers.
  List<Exercise> get offered => [
    for (final exercise in catalog)
      if (!has(exercise)) exercise,
  ];

  /// Whether [exercise] is on the draft already.
  bool has(Exercise exercise) => exercises.any(
    (e) => e.id == exercise.id || sameName(e.name, exercise.name),
  );

  /// The draft with exercise [id] called [name].
  Draft renamed(String id, String name) => _with(
    exercises: [
      for (final e in exercises) e.id == id ? e.copyWith(name: name) : e,
    ],
  );

  /// [exercise] added at the end, with its usual sets, reps and rest, and an id no other track
  /// on the draft has.
  Draft add(Exercise exercise) {
    var id = exercise.id;
    for (var n = 2; exercises.any((e) => e.id == id); n++) {
      id = '${exercise.id}-$n';
    }
    return _with(
      exercises: [
        ...exercises,
        exercise.copyWith(id: id),
      ],
    );
  }

  /// Track [id]'s [setting] changed by [steps] steps (negative for −), kept within its range.
  Draft change(String id, Setting setting, int steps) {
    final range = rangeOf(setting);
    return _with(
      exercises: [
        for (final e in exercises)
          if (e.id != id)
            e
          else
            switch (setting) {
              Setting.sets => e.copyWith(
                sets: (e.sets + steps * range.step).clamp(range.min, range.max),
              ),
              Setting.reps => e.copyWith(
                reps: (e.reps + steps * range.step).clamp(range.min, range.max),
              ),
              // Only for one held for a time already.
              Setting.time => e.copyWith(
                seconds: switch (e.seconds) {
                  final held? => (held + steps * range.step).clamp(
                    range.min,
                    range.max,
                  ),
                  null => null,
                },
              ),
              Setting.rest => e.copyWith(
                restSeconds: (e.restSeconds + steps * range.step).clamp(
                  range.min,
                  range.max,
                ),
              ),
            },
      ],
    );
  }

  /// Track [id] moved to place [to] (from 0), kept within the list; the others close up behind it.
  Draft move(String id, int to) {
    final from = exercises.indexWhere((e) => e.id == id);
    if (from < 0) return this;
    final kept = to.clamp(0, exercises.length - 1);
    if (kept == from) return this;
    final moved = [...exercises];
    final exercise = moved.removeAt(from);
    moved.insert(kept, exercise);
    return _with(exercises: moved);
  }

  /// Track [id] taken off.
  Draft remove(String id) =>
      _with(exercises: [...exercises.where((e) => e.id != id)]);

  /// The workout this draft saves as, under [newId] when it is a new one. The name is trimmed.
  Workout toWorkout(String newId) => Workout(
    id: id ?? newId,
    title: title.trim(),
    cover: cover,
    exercises: exercises,
  );

  /// Whether [other] holds the same workout: nothing changed between them.
  bool sameAs(Draft other) =>
      other.id == id &&
      other.title == title &&
      other.cover == cover &&
      other.exercises.length == exercises.length &&
      [
        for (var i = 0; i < exercises.length; i++)
          other.exercises[i] == exercises[i],
      ].every((same) => same);

  Draft _with({String? title, int? cover, List<Exercise>? exercises}) => Draft(
    id: id,
    title: title ?? this.title,
    cover: cover ?? this.cover,
    exercises: exercises ?? this.exercises,
  );
}
