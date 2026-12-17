import 'package:flutter_test/flutter_test.dart';
import 'package:playlift/src/domain/history.dart';
import 'package:playlift/src/domain/session.dart';
import 'package:playlift/src/domain/workout.dart';

const _small = Workout(
  id: 'w',
  title: 'Test',
  cover: 0xFF123456,
  exercises: [
    Exercise(id: 'x', name: 'X', sets: 2, reps: 12),
    Exercise(id: 'y', name: 'Y', sets: 1, reps: 8),
  ],
);

Session _run(List<SessionEvent> events) {
  var s = Session.start(_small);
  for (final event in events) {
    (s, _) = step(s, event);
  }
  return s;
}

void main() {
  group('Best', () {
    test('more reps beat fewer, whatever the time', () {
      expect(const Best(12, 60000).beats(const Best(10, 20000)), isTrue);
      expect(const Best(10, 20000).beats(const Best(12, 60000)), isFalse);
    });

    test('a tie goes to the faster timed set', () {
      expect(const Best(12, 30000).beats(const Best(12, 40000)), isTrue);
      expect(const Best(12, 40000).beats(const Best(12, 30000)), isFalse);
      expect(const Best(12, 30000).beats(const Best(12)), isTrue);
    });

    test('a set with no time never wins a tie, and anything beats none', () {
      expect(const Best(12).beats(const Best(12, 90000)), isFalse);
      expect(const Best(12).beats(const Best(12)), isFalse);
      expect(const Best(1).beats(null), isTrue);
    });

    test('reads back what it wrote, and nothing from a bad entry', () {
      expect(Best.fromJson(const Best(9, 1234).toJson()), const Best(9, 1234));
      expect(Best.fromJson(const Best(9).toJson()), const Best(9));
      expect(Best.fromJson({'reps': 0, 'ms': 1}), isNull);
      expect(Best.fromJson('nine'), isNull);
    });
  });

  test('a past exercise\'s best is its most reps, ties to the faster', () {
    const e = PastExercise(
      id: 'x',
      name: 'X',
      logged: [12, 12, 10],
      times: [40000, 35000, 20000],
    );
    expect(e.best, const Best(12, 35000));
  });

  test('a session keeps the exercises with a set logged, as played', () {
    final s = _run(const [
      Played(0),
      SetLogged(40000),
      RestOver(70000),
      SetLogged(110000),
    ]);
    final past = PastSession.of(
      s,
      serial: 4,
      finishedAt: DateTime(2026, 12, 17, 9),
      ms: 110000,
    );
    expect(past.exercises.map((e) => e.id), ['x']);
    expect(past.exercises.single.logged, [12, 12]);
    expect(past.exercises.single.times, [40000, 40000]);
    expect(past.sets, 2);
    expect(past.reps, 24);
    expect(past.title, 'Test');
    expect(past.cover, 0xFF123456);

    final back = PastSession.fromJson(past.toJson());
    expect(back.serial, 4);
    expect(back.finishedAt, DateTime(2026, 12, 17, 9));
    expect(back.exercises.single.times, [40000, 40000]);
  });
}
