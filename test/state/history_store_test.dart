import 'package:flutter_test/flutter_test.dart';
import 'package:playlift/src/domain/history.dart';
import 'package:playlift/src/domain/session.dart';
import 'package:playlift/src/domain/workout.dart';
import 'package:playlift/src/state/history_store.dart';
import 'package:playlift/src/state/workout_store.dart';

const _small = Workout(
  id: 'w',
  title: 'Test',
  cover: 0xFF123456,
  exercises: [
    Exercise(id: 'x', name: 'X', sets: 1, reps: 12),
    Exercise(id: 'y', name: 'Y', sets: 1, reps: 8),
  ],
);

/// One timed set of X, taking [ms].
Session _played(int ms) {
  var s = Session.start(_small);
  for (final event in [const Played(0), SetLogged(ms)]) {
    (s, _) = step(s, event);
  }
  return s;
}

DateTime _now() => DateTime(2026, 12, 17, 8);

void main() {
  test('a first session sets the bests but beats none', () {
    final history = HistoryStore(now: _now);
    final beaten = history.record(_played(40000), ms: 300000);
    expect(beaten, isEmpty);
    expect(history.bestOf('x'), const Best(12, 40000));
    expect(history.sessions.single.serial, 1);
    expect(history.sessions.single.finishedAt, _now());
  });

  test('a faster set beats the best and is named', () {
    final history = HistoryStore(now: _now)..record(_played(40000), ms: 300000);
    final beaten = history.record(_played(35000), ms: 300000);
    expect(beaten.single.name, 'X');
    expect(beaten.single.best, const Best(12, 35000));
    expect(history.sessions.map((s) => s.serial), [2, 1]);
    expect(history.record(_played(50000), ms: 1), isEmpty);
    expect(history.bestOf('x'), const Best(12, 35000));
  });

  test('a session with no set logged is not kept', () {
    final history = HistoryStore(now: _now);
    expect(history.record(Session.start(_small), ms: 1000), isEmpty);
    expect(history.sessions, isEmpty);
  });

  test('a new session waits off the shelf until revealed', () {
    final history = HistoryStore(now: _now)..record(_played(1), ms: 1);
    expect(history.shelf, isEmpty);
    history.reveal(after: 900);
    expect(history.shelf.single.serial, 1);
    expect(history.revealAfter, 900);
  });

  test('the shelf shows the newest eight, and thirty are kept', () {
    final history = HistoryStore(now: _now);
    for (var i = 0; i < 33; i++) {
      history.record(_played(1000 + i), ms: 1);
    }
    history.reveal();
    expect(history.sessions, hasLength(keptSessions));
    expect(history.sessions.first.serial, 33);
    expect(history.shelf.map((s) => s.serial), [
      33,
      32,
      31,
      30,
      29,
      28,
      27,
      26,
    ]);
  });

  test(
    'what was written is read back; what cannot be read starts afresh',
    () async {
      final saver = MemorySaver();
      HistoryStore(saver: saver, now: _now).record(_played(40000), ms: 9000);
      final again = await HistoryStore.load(saver, now: _now);
      expect(again.sessions.single.ms, 9000);
      expect(again.shelf.single.serial, 1);
      expect(again.bestOf('x'), const Best(12, 40000));

      await saver.write('{"nope": 1}');
      expect((await HistoryStore.load(saver)).sessions, isEmpty);
    },
  );

  group('a past set put right', () {
    test('changes the session, and the best that came from it', () {
      final saver = MemorySaver();
      final history = HistoryStore(saver: saver, now: _now)
        ..record(_played(40000), ms: 1)
        ..record(_played(35000), ms: 1);
      history.fix(2, 'x', [9]);
      expect(history.session(2)!.reps, 9);
      expect(history.session(2)!.exercises.single.times, [35000]);
      expect(history.bestOf('x'), const Best(12, 40000));
      history.fix(1, 'x', [15]);
      expect(history.bestOf('x'), const Best(15, 40000));
      expect(
        HistoryStore.decode(saver.written!).bestOf('x'),
        const Best(15, 40000),
      );
    });

    test('leaves a best from a session no longer kept', () {
      final history = HistoryStore(now: _now, bests: const {'x': Best(20)})
        ..record(_played(40000), ms: 1)
        ..fix(1, 'x', [9]);
      expect(history.bestOf('x'), const Best(20));
    });

    test('ignores a session or exercise that is not there', () {
      final history = HistoryStore(now: _now)
        ..record(_played(40000), ms: 1)
        ..fix(7, 'x', [9])
        ..fix(1, 'nope', [9]);
      expect(history.session(1)!.reps, 12);
    });
  });

  group('remembered rest', () {
    test(
      'a rest changed in a workout is kept for its exercise everywhere',
      () async {
        final saver = MemorySaver();
        final store = await WorkoutStore.load(saver);
        expect(store.restOf('curl'), isNull);
        store.rememberRests({'curl': 50});
        expect(store.restOf('curl'), 50);
        for (final w in store.workouts) {
          for (final e in w.exercises.where((e) => e.id == 'curl')) {
            expect(e.restSeconds, 50, reason: w.title);
          }
        }
        final again = await WorkoutStore.load(saver);
        expect(again.restOf('curl'), 50);
        expect(again.workout('arm').exercises.first.restSeconds, 50);
      },
    );
  });

  test('the first hold sets the best over an old rep, and beats nothing', () {
    const workout = Workout(
      id: 'w',
      title: 'Core',
      cover: 0xFF123456,
      exercises: [
        Exercise.timed(id: 'plank', name: 'Plank', sets: 1, seconds: 45),
      ],
    );
    Session held(int seconds) => [
      const Played(0),
      const Played(0),
      SetLogged(seconds * 1000),
    ].fold(Session.start(workout), (s, e) => step(s, e).$1);
    const old = PastExercise(
      id: 'plank',
      name: 'Plank',
      logged: [1],
      times: [40000],
    );
    final history = HistoryStore(
      now: _now,
      bests: {'plank': old.best!},
      sessions: [
        PastSession(
          serial: 1,
          workoutId: 'w',
          title: 'Core',
          cover: 0xFF123456,
          finishedAt: _now(),
          ms: 1,
          exercises: const [old],
        ),
      ],
    );
    expect(history.record(held(30), ms: 1), isEmpty);
    expect(history.bestOf('plank'), const Best.held(30));
    expect(history.record(held(40), ms: 1).single.best, const Best.held(40));
    history.fix(3, 'plank', [20]);
    expect(history.bestOf('plank'), const Best.held(30));
    history.fix(2, 'plank', [10]);
    expect(history.bestOf('plank'), const Best.held(20), reason: 'not the rep');

    final back = HistoryStore.decode(history.encode(), now: _now);
    expect(back.bestOf('plank'), const Best.held(20));
    expect(back.sessions.first.held, 20);
    expect(back.sessions.last.reps, 1);
  });
}
