import 'package:flutter_test/flutter_test.dart';
import 'package:playlift/src/domain/workout.dart';
import 'package:playlift/src/state/workout_store.dart';

void main() {
  const back = Workout(
    id: 'w6',
    title: 'Back day',
    cover: 0xFFB45AFF,
    exercises: [Exercise(id: 'pullup', name: 'Pull-up', sets: 3, reps: 8)],
  );

  test('a first run starts from the made-up library', () async {
    final store = await WorkoutStore.load(MemorySaver());
    expect(store.order, ['arm', 'leg', 'push', 'pull', 'core']);
    expect(store.newId(), 'w6');
  });

  test(
    'a new workout goes first and is written; the next run reads it back',
    () async {
      final saver = MemorySaver();
      final store = await WorkoutStore.load(saver);
      store.put(back);
      expect(store.order.first, 'w6');
      expect(store.coverOf('w6'), 5);
      final again = await WorkoutStore.load(saver);
      expect(again.order, store.order);
      expect(again.workout('w6').exercises.single.name, 'Pull-up');
    },
  );

  test('a changed workout keeps its place and its cover', () async {
    final store = WorkoutStore();
    final arm = store.workout('arm');
    store.put(
      Workout(
        id: 'arm',
        title: 'Arms',
        cover: arm.cover,
        exercises: arm.exercises,
      ),
    );
    expect(store.order.first, 'arm');
    expect(store.coverOf('arm'), 0);
    expect(store.workout('arm').title, 'Arms');
  });

  test('the order is kept, and what cannot be read starts afresh', () async {
    final saver = MemorySaver();
    final store = WorkoutStore(saver: saver)
      ..reorder(['leg', 'arm', 'push', 'pull', 'core']);
    expect((await WorkoutStore.load(saver)).order.first, 'leg');
    expect((await WorkoutStore.load(MemorySaver('{oops'))).order.first, 'arm');
    expect(store.full, isFalse);
  });
}
