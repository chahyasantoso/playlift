import 'package:flutter_test/flutter_test.dart';
import 'package:playlift/src/domain/draft.dart';
import 'package:playlift/src/domain/exercise_form.dart';
import 'package:playlift/src/domain/workout.dart';

void main() {
  final bench = catalog.firstWhere((e) => e.id == 'bench');

  test('a blank form has no name and starts at 3 x 10, half a minute', () {
    const form = ExerciseForm.blank;
    expect(form.named, isFalse);
    expect(form.changing, isFalse);
    expect(form.called('   ').named, isFalse);
    expect(
      form.called(' Hip thrust ').toExercise('own1'),
      const Exercise(
        id: 'own1',
        name: 'Hip thrust',
        sets: 3,
        reps: 10,
        restSeconds: 30,
      ),
    );
  });

  test('a name on the list brings its numbers, until one is set by hand', () {
    final matched = ExerciseForm.blank.called('bench press', match: bench);
    expect(matched.reps, bench.reps);
    expect(matched.restSeconds, bench.restSeconds);
    expect(matched.called('bench presses').reps, ExerciseForm.blank.reps);

    final byHand = ExerciseForm.blank.change(Setting.reps, 5);
    expect(byHand.called('bench press', match: bench).reps, 15);
  });

  test('settings stay within the ranges a track has', () {
    for (final setting in Setting.values) {
      final range = rangeOf(setting);
      int value(ExerciseForm f) => switch (setting) {
        Setting.sets => f.sets,
        Setting.reps => f.reps,
        Setting.rest => f.restSeconds,
      };
      expect(value(ExerciseForm.blank.change(setting, 999)), range.max);
      expect(value(ExerciseForm.blank.change(setting, -999)), range.min);
    }
  });

  test(
    'changing an exercise keeps its id and its numbers under a new name',
    () {
      final form = ExerciseForm.of(bench).called('Curl', match: catalog.last);
      expect(form.changing, isTrue);
      expect(form.id, 'bench');
      expect(form.reps, bench.reps);
    },
  );
}
