import 'package:flutter_test/flutter_test.dart';
import 'package:playlift/src/domain/draft.dart';
import 'package:playlift/src/domain/workout.dart';

void main() {
  final blank = Draft.blank(5);
  final curl = catalog.firstWhere((e) => e.id == 'curl');
  final bench = catalog.firstWhere((e) => e.id == 'bench');
  final plank = catalog.firstWhere((e) => e.id == 'plank');

  test('a blank draft has no name, no exercises and cannot be saved', () {
    expect(blank.title, '');
    expect(blank.exercises, isEmpty);
    expect(blank.cover, coverColors[5]);
    expect(blank.canSave, isFalse);
    expect(blank.named('Back day').canSave, isFalse);
    expect(blank.add(curl).canSave, isFalse);
    expect(blank.named('  ').add(curl).canSave, isFalse);
    expect(blank.named('Back day').add(curl).canSave, isTrue);
  });

  test('the cover turns round the colours', () {
    expect(Draft.blank(7).nextCover().cover, coverColors[0]);
    expect(blank.nextCover().cover, coverColors[6]);
  });

  test('adding keeps the usual sets, reps and rest and gives a new id', () {
    final draft = blank.add(curl).add(curl);
    expect(draft.exercises.map((e) => e.id), ['curl', 'curl-2']);
    expect(draft.exercises.first.reps, 12);
    expect(draft.offered.any((e) => e.name == 'Bicep curl'), isFalse);
    expect(blank.offered.length, catalog.length);
  });

  test('settings change within their ranges', () {
    var draft = blank.add(bench);
    draft = draft.change('bench', Setting.reps, 3);
    expect(draft.exercises.single.reps, 11);
    draft = draft.change('bench', Setting.sets, -9);
    expect(draft.exercises.single.sets, 1);
    draft = draft.change('bench', Setting.rest, 1);
    expect(draft.exercises.single.restSeconds, 105);
    draft = draft.change('bench', Setting.rest, 99);
    expect(draft.exercises.single.restSeconds, 300);
    draft = draft.change('bench', Setting.reps, 99);
    expect(draft.exercises.single.reps, 50);
  });

  test('moving and removing tracks', () {
    final draft = blank.add(bench).add(curl).add(plank);
    expect(draft.move('plank', 0).exercises.map((e) => e.id), [
      'plank',
      'bench',
      'curl',
    ]);
    expect(draft.move('bench', 9).exercises.map((e) => e.id), [
      'curl',
      'plank',
      'bench',
    ]);
    expect(draft.move('curl', 1), same(draft));
    expect(draft.remove('curl').exercises.map((e) => e.id), ['bench', 'plank']);
  });

  test(
    'a draft of a workout saves under its own id; a new one under the new id',
    () {
      final arm = library.first;
      final draft = Draft.of(arm);
      expect(draft.sameAs(Draft.of(arm)), isTrue);
      expect(draft.change('curl', Setting.sets, 1).sameAs(draft), isFalse);
      expect(draft.toWorkout('w9').id, 'arm');
      expect(blank.named(' Back day ').add(curl).toWorkout('w9').id, 'w9');
      expect(blank.named(' Back day ').toWorkout('w9').title, 'Back day');
    },
  );
}
