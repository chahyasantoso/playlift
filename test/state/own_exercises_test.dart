import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:playlift/src/domain/draft.dart';
import 'package:playlift/src/domain/history.dart';
import 'package:playlift/src/domain/workout.dart';
import 'package:playlift/src/state/history_store.dart';
import 'package:playlift/src/state/workout_store.dart';

Exercise _make(WorkoutStore store, String name) =>
    store.makeOwn(name, sets: 4, reps: 12, restSeconds: 60);

Workout _with(String id, List<Exercise> exercises) =>
    Workout(id: id, title: id, cover: 0xFFB45AFF, exercises: exercises);

void main() {
  test('names are the same whatever their capitals and spaces', () {
    expect(sameName('Hip thrust', '  hip  THRUST '), isTrue);
    expect(sameName('Hip thrust', 'Hip thrusts'), isFalse);
  });

  test("Playlift's list has every exercise of the starting workouts", () {
    final ids = {for (final e in catalog) e.id};
    expect(ids.length, catalog.length);
    for (final w in library) {
      for (final e in w.exercises) {
        expect(ids, contains(e.id), reason: e.name);
        expect(catalog.firstWhere((c) => c.id == e.id).name, e.name);
      }
    }
  });

  test('one made is kept, first of them, and read back next run', () async {
    final saver = MemorySaver();
    final store = WorkoutStore(saver: saver);
    final thrust = _make(store, ' Hip thrust ');
    final walk = _make(store, 'Farmer walk');
    expect(thrust.name, 'Hip thrust');
    expect([thrust.id, walk.id], ['own1', 'own2']);

    final next = await WorkoutStore.load(saver);
    expect(next.own, [walk, thrust]);
    expect(next.named('hip THRUST'), thrust);
    expect(next.named('Bench press')?.id, 'bench');
    expect(next.named('hip thrust', except: thrust.id), isNull);
  });

  test('a library written before there were any reads as before', () {
    final old = jsonDecode(WorkoutStore().encode()) as Map<String, Object?>
      ..remove('own')
      ..remove('ownGone');
    final store = WorkoutStore.decode(jsonEncode(old));
    expect(store.own, isEmpty);
    expect(
      [for (final w in store.workouts) w.toJson()],
      [for (final w in library) w.toJson()],
    );
  });

  test('one that cannot be read is left out, and the rest stay', () {
    final store = WorkoutStore();
    final made = _make(store, 'Hip thrust');
    final json = jsonDecode(store.encode()) as Map<String, Object?>;
    json['own'] = [
      ...json['own']! as List<Object?>,
      {'id': 3},
      'nonsense',
    ];
    expect(WorkoutStore.decode(jsonEncode(json)).own, [made]);
  });

  test('a new name shows in every workout; its numbers stay theirs', () {
    final store = WorkoutStore();
    final made = _make(store, 'Hip thrust');
    store.put(_with('w6', [made, catalog.first]));
    expect(store.uses(made.id), isTrue);

    store.changeOwn(made.copyWith(name: 'Glute drive', reps: 20));
    final kept = store.workout('w6').exercises.first;
    expect(kept.name, 'Glute drive');
    expect(kept.reps, 12);
    expect(store.workout('w6').exercises.last, catalog.first);
    expect(store.own.single.reps, 20);
  });

  test('a rest set by hand wins over the one last used in a workout', () {
    final store = WorkoutStore();
    final made = _make(store, 'Hip thrust');
    store.rememberRests({made.id: 90});
    expect(store.usual(store.own.single).restSeconds, 90);
    store.changeOwn(made.copyWith(name: 'Glute drive'));
    expect(store.usual(store.own.single).restSeconds, 90);
    store.changeOwn(made.copyWith(restSeconds: 45));
    expect(store.usual(store.own.single).restSeconds, 45);
  });

  test('one removed leaves the list, not the workouts, and can come back', () {
    final store = WorkoutStore();
    final first = _make(store, 'Hip thrust');
    final second = _make(store, 'Step-up');
    store
      ..put(_with('w6', [first]))
      ..removeOwn(first.id);
    expect(store.own, [second]);
    expect(store.named('Hip thrust'), isNull);
    expect(store.workout('w6').exercises.single, first);

    store.restoreOwn(first.id);
    expect(store.own, [second, first]);
  });

  test('a removed name made again is the same exercise, ids never reused', () {
    final saver = MemorySaver();
    final store = WorkoutStore(saver: saver);
    final first = _make(store, 'Hip thrust');
    store.removeOwn(first.id);

    final next = WorkoutStore.decode(saver.written!);
    expect(next.own, isEmpty);
    expect(_make(next, 'Step-up').id, 'own2');
    final again = next.makeOwn('hip thrust', sets: 5, reps: 5, restSeconds: 30);
    expect(again.id, first.id);
    expect(again.name, 'Hip thrust');
    expect(next.own.first.sets, 5);
  });

  test('a draft offers nothing it has already, by id or by name', () {
    final bench = catalog.firstWhere((e) => e.id == 'bench');
    final mine = bench.copyWith(id: 'own1', name: 'BENCH press');
    final draft = Draft.blank(0).add(mine);
    expect(draft.has(bench), isTrue);
    expect(draft.offered.any((e) => e.id == 'bench'), isFalse);
    expect(draft.renamed('own1', 'Wide press').has(bench), isFalse);
  });

  test('a new name shows in past sessions, and is written', () {
    final saver = MemorySaver();
    final history = HistoryStore(
      saver: saver,
      sessions: [
        PastSession(
          serial: 1,
          workoutId: 'w6',
          title: 'Glutes',
          cover: 0xFFB45AFF,
          finishedAt: DateTime(2026, 12, 20),
          ms: 60000,
          exercises: const [
            PastExercise(
              id: 'own1',
              name: 'Hip thrust',
              logged: [10],
              times: [null],
            ),
          ],
        ),
      ],
    )..rename('own1', 'Glute drive');
    expect(history.sessions.single.exercises.single.name, 'Glute drive');
    expect(saver.written, contains('Glute drive'));

    saver.written = null;
    history
      ..rename('own1', 'Glute drive')
      ..rename('own9', 'Nobody');
    expect(saver.written, isNull);
  });

  test('one removed and made again as the other kind is a new one', () {
    final store = WorkoutStore();
    final reps = store.makeOwn('Hang', sets: 3, reps: 10, restSeconds: 30);
    store.removeOwn(reps.id);
    final timed = store.makeOwn('Hang', sets: 3, seconds: 45, restSeconds: 30);
    expect(timed.id, isNot(reps.id));
    expect(timed.seconds, 45);
    store.removeOwn(timed.id);
    final again = store.makeOwn('hang', sets: 3, seconds: 20, restSeconds: 30);
    expect(again.id, timed.id);
    expect(WorkoutStore.decode(store.encode()).own, store.own);
  });

  test('saved planks counted in reps are held for a time from now on', () {
    Workout plank(String id, String exercise, int reps) => Workout(
      id: id,
      title: id,
      cover: coverColors.first,
      exercises: [
        Exercise(id: exercise, name: 'Plank hold', sets: 4, reps: reps),
        const Exercise(id: 'plankton', name: 'Swim', sets: 1, reps: 1),
      ],
    );
    final saved = WorkoutStore(
      workouts: [plank('a', 'plank', 1), plank('b', 'plank-2', 62)],
    ).encode();
    final store = WorkoutStore.decode(saved);
    final [a, b] = [for (final w in store.workouts) w.exercises.first];
    expect((a.seconds, a.sets, a.reps), (45, 4, 1));
    expect(b.seconds, 60);
    expect(store.workouts.first.exercises.last.timed, isFalse);
    expect(
      WorkoutStore.decode(store.encode()).workouts.first.exercises,
      store.workouts.first.exercises,
    );
  });
}
