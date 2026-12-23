import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:playlift/src/domain/session.dart';
import 'package:playlift/src/domain/workout.dart';

const _small = Workout(
  id: 'w',
  title: 'Test',
  cover: 0xFF000000,
  exercises: [
    Exercise(id: 'x', name: 'X', sets: 2, reps: 12),
    Exercise(id: 'y', name: 'Y', sets: 1, reps: 8, restSeconds: 60),
    Exercise(id: 'z', name: 'Z', sets: 1, reps: 10),
  ],
);

(Session, List<SessionEffect>) _run(Session s, List<SessionEvent> events) {
  var effects = <SessionEffect>[];
  for (final event in events) {
    (s, effects) = step(s, event);
  }
  return (s, effects);
}

/// Play at 0 ms, Done at 40 s: one timed set of x.
const _firstSet = [Played(0), SetLogged(40000)];

void main() {
  test('starts on the first exercise, waiting on Play', () {
    final s = Session.start(_small);
    expect(s.playing, 'x');
    expect(s.phase, Phase.ready);
    expect(s.queue, ['x', 'y', 'z']);
    expect(s.upNext, 'y');
    expect(s.goalFor('x'), 12);
    expect(s.restFor('x'), 30);
  });

  test('Play starts the set', () {
    final (s, fx) = step(Session.start(_small), const Played(5000));
    expect(s.phase, Phase.working);
    expect(s.startedAt, 5000);
    expect(fx.single, isA<Started>().having((x) => x.ms, 'ms', 0));
    expect(step(s, const Played(6000)).$2, isEmpty);
  });

  test('Done logs the whole set with its time and starts a 30 second rest', () {
    final (s, fx) = _run(Session.start(_small), const [
      Played(1000),
      SetLogged(43000),
    ]);
    expect(s.phase, Phase.resting);
    expect(s.progressOf('x'), const Progress([12], [42000]));
    expect(
      fx.first,
      isA<Logged>()
          .having((l) => l.reps, 'reps', 12)
          .having((l) => l.quick, 'quick', isFalse),
    );
    expect(
      fx.last,
      isA<Rested>()
          .having((r) => r.set, 'set', 1)
          .having((r) => r.ms, 'ms', 30000),
    );
  });

  test('Log 12 before Play logs the set quickly, with no time', () {
    final (s, fx) = step(Session.start(_small), const SetLogged(9000));
    expect(s.phase, Phase.resting);
    expect(s.progressOf('x'), const Progress([12], [null]));
    expect(fx.first, isA<Logged>().having((l) => l.quick, 'quick', isTrue));
  });

  test('when the rest ends, the next set plays by itself', () {
    var (s, fx) = _run(Session.start(_small), [
      ..._firstSet,
      const RestOver(70000),
    ]);
    expect(s.phase, Phase.working);
    expect(s.startedAt, 70000);
    expect(fx, [isA<Resumed>(), isA<Started>()]);
    (s, _) = step(s, const SetLogged(100000));
    expect(s.progressOf('x').times, [40000, 30000]);
  });

  test('minus and plus change this set only, before or during it', () {
    var (s, fx) = step(Session.start(_small), const RepsNudged(-2));
    expect(s.goalFor('x'), 10);
    expect(fx.single, isA<Planned>().having((p) => p.reps, 'reps', 10));
    (s, _) = step(s, const Played(0));
    (s, _) = step(s, const RepsNudged(1));
    expect(s.goalFor('x'), 11);
    (s, _) = step(s, const SetLogged(1000));
    expect(s.progressOf('x').logged, [11]);
    expect(s.goalFor('x'), 12, reason: 'the next set goes back to the plan');
    (s, _) = step(s, const RestOver(2000));
    (s, fx) = step(s, const RepsNudged(-50));
    expect(s.goalFor('x'), minReps);
    (s, fx) = step(s, const RepsNudged(-1));
    expect(fx, isEmpty);
  });

  test('during the rest, minus and plus change the rest and keep it', () {
    var (s, fx) = _run(Session.start(_small), [
      ..._firstSet,
      const RestNudged(restStep),
    ]);
    expect(fx.single, isA<RestChanged>().having((r) => r.ms, 'ms', 40000));
    (s, _) = _run(s, const [RestOver(90000), SetLogged(120000)]);
    expect(s.restFor('x'), 40);
    (s, fx) = step(s, const RestNudged(-1000));
    expect(s.restFor('x'), minRest);
    expect(step(Session.start(_small), const RestNudged(10)).$2, isEmpty);
  });

  test('Done does nothing while resting', () {
    final (s, _) = _run(Session.start(_small), _firstSet);
    final (after, fx) = step(s, const SetLogged(50000));
    expect(fx, isEmpty);
    expect(after, same(s));
  });

  test('undo during a set takes Play back', () {
    var (s, fx) = _run(Session.start(_small), const [Played(0), SetUndone()]);
    expect(s.phase, Phase.ready);
    expect(s.startedAt, isNull);
    expect(fx.single, isA<Stopped>());
    (s, fx) = step(s, const SetUndone());
    expect(fx, isEmpty, reason: 'nothing to undo before Play');
  });

  test(
    'undo in the rest takes the set back, and it plays on from its start',
    () {
      final (s, fx) = _run(Session.start(_small), const [
        Played(1000),
        RepsNudged(-3),
        SetLogged(41000),
        SetUndone(),
      ]);
      expect(s.phase, Phase.working);
      expect(s.progressOf('x'), const Progress());
      expect(s.goalFor('x'), 9);
      expect(s.startedAt, 1000);
      expect(fx, [
        isA<Unlogged>().having((u) => u.reps, 'reps', 9),
        isA<Resumed>(),
        isA<Started>().having((x) => x.ms, 'ms', 40000),
      ]);
    },
  );

  test('undo of a set logged without Play goes back to waiting on Play', () {
    final (s, fx) = _run(Session.start(_small), const [
      SetLogged(0),
      SetUndone(),
    ]);
    expect(s.phase, Phase.ready);
    expect(s.progressOf('x'), const Progress());
    expect(fx, [isA<Unlogged>(), isA<Resumed>()]);
  });

  test(
    'the last set of an exercise rests too, then the next one waits on Play',
    () {
      var (s, fx) = _run(Session.start(_small), [
        ..._firstSet,
        const RestOver(70000),
        const SetLogged(100000),
      ]);
      expect(s.isDone('x'), isTrue);
      expect(s.phase, Phase.resting);
      expect(s.playing, 'x');
      expect(fx.whereType<Ticked>().single.id, 'x');
      expect(fx.last, isA<Rested>().having((r) => r.set, 'set', 2));
      (s, fx) = step(s, const RestOver(130000));
      expect(s.playing, 'y');
      expect(s.phase, Phase.ready);
      expect(s.startedAt, isNull);
      expect(fx.last, isA<Switched>().having((w) => w.to, 'to', 'y'));
    },
  );

  test('undo after the last set un-ticks the exercise', () {
    final (s, _) = _run(Session.start(_small), [
      ..._firstSet,
      const RestOver(70000),
      const SetLogged(100000),
      const SetUndone(),
    ]);
    expect(s.isDone('x'), isFalse);
    expect(s.playing, 'x');
    expect(s.phase, Phase.working);
  });

  test('picking another exercise keeps the progress and waits on Play', () {
    var (s, _) = _run(Session.start(_small), const [
      ..._firstSet,
      RestOver(70000, autoplay: false),
    ]);
    (s, _) = step(s, const Picked('z'));
    expect(s.playing, 'z');
    expect(s.phase, Phase.ready);
    expect(s.progressOf('x'), const Progress([12], [40000]));
    (s, _) = step(s, const Played(50000));
    (s, _) = step(s, const Picked('x'));
    expect(s.phase, Phase.ready, reason: 'a set left mid-way is not logged');
    expect(s.progressOf('x').sets, 1);
  });

  test('a rest runs on over an exercise picked during it', () {
    var (s, fx) = _run(Session.start(_small), const [
      ..._firstSet,
      Picked('z'),
    ]);
    expect(s.playing, 'z');
    expect(s.phase, Phase.resting);
    expect(s.restingFrom, 'x');
    expect(s.restSeconds, 30);
    expect(
      fx.single,
      isA<Switched>().having((w) => w.resting, 'resting', isTrue),
    );
    // − and + still change the rest of the exercise that was done.
    (s, _) = step(s, const RestNudged(10));
    expect(s.restFor('x'), 40);
    expect(s.restFor('z'), 30);
    expect(s.restingFrom, 'x');
    expect(Session.fromJson(s.toJson()).restingFrom, 'x');
    // It ends with the picked one waiting on Play, never playing by itself.
    (s, fx) = step(s, const RestOver(80000));
    expect(s.playing, 'z');
    expect(s.phase, Phase.ready);
    expect(s.restingFrom, isNull);
    expect(fx.single, isA<Resumed>());
  });

  test('picking the first exercise again during the rest puts all back', () {
    final (s, _) = _run(Session.start(_small), const [
      ..._firstSet,
      Picked('z'),
      Picked('x'),
    ]);
    expect(s.playing, 'x');
    expect(s.restOf, isNull);
    final (next, _) = step(s, const RestOver(70000));
    expect(next.phase, Phase.working, reason: 'the next set autoplays');
  });

  test('Undo during a carried rest takes back the set that started it', () {
    final (s, fx) = _run(Session.start(_small), const [
      ..._firstSet,
      SentToEnd('x'),
      SetUndone(),
    ]);
    expect(s.playing, 'x');
    expect(s.phase, Phase.working);
    expect(s.progressOf('x').sets, 0);
    expect(fx.whereType<Switched>().single.to, 'x');
    expect(fx.last, isA<Started>());
  });

  test('a rest after a last set carries over, and then waits on Play', () {
    final (s, _) = _run(Session.start(_small), const [
      Picked('y'),
      SetLogged(0),
      Picked('z'),
      RestOver(60000),
    ]);
    expect(s.isDone('y'), isTrue);
    expect(s.playing, 'z');
    expect(s.phase, Phase.ready);
  });

  test('a busy exercise goes to the end, and the next one comes up', () {
    final (s, fx) = _run(Session.start(_small), const [
      Played(0),
      SentToEnd('x'),
    ]);
    expect(s.queue, ['y', 'z', 'x']);
    expect(s.playing, 'y');
    expect(s.phase, Phase.ready);
    expect(fx.first, isA<Reordered>());
    expect(fx.last, isA<Switched>().having((w) => w.to, 'to', 'y'));
  });

  test('sending a waiting exercise to the end keeps the one playing', () {
    final (s, fx) = step(Session.start(_small), const SentToEnd('y'));
    expect(s.queue, ['x', 'z', 'y']);
    expect(s.playing, 'x');
    expect(fx.single, isA<Reordered>());
  });

  test('done exercises cannot be picked or sent away, and stay in place', () {
    final (s, _) = _run(Session.start(_small), const [
      Picked('y'),
      SetLogged(0),
      RestOver(60000),
    ]);
    expect(s.isDone('y'), isTrue);
    expect(s.queue, ['x', 'y', 'z']);
    final (picked, fx) = step(s, const Picked('y'));
    expect(fx, isEmpty);
    expect(picked, same(s));
    final (sent, fx2) = step(s, const SentToEnd('y'));
    expect(fx2, isEmpty);
    expect(sent, same(s));
  });

  test('order x, z, y: the very last set finishes at once, with no rest', () {
    final (s, fx) = _run(Session.start(_small), const [
      Played(0),
      SetLogged(1000),
      RestOver(2000),
      SetLogged(3000),
      RestOver(4000), // x done, y comes up
      SentToEnd('y'), // y busy: z comes up
      Played(5000),
      SetLogged(6000),
      RestOver(7000), // z done: y comes up
      Played(8000),
      SetLogged(9000), // y done: all ticked
    ]);
    expect(s.phase, Phase.finished);
    expect(s.playing, isNull);
    expect(s.queue, ['x', 'z', 'y']);
    expect(fx.whereType<Rested>(), isEmpty);
    expect(fx.last, isA<Finished>());
    expect(s.totals, (reps: 42, sets: 4, held: 0, exercises: 3));
  });

  test('ending early finishes with what was done', () {
    final (s, fx) = _run(Session.start(_small), [
      ..._firstSet,
      const EndPressed(),
    ]);
    expect(s.phase, Phase.finished);
    expect(fx.single, isA<Finished>());
    expect(s.totals, (reps: 12, sets: 1, held: 0, exercises: 0));
    expect(step(s, const SetLogged(0)).$2, isEmpty);
    expect(step(s, const Played(0)).$2, isEmpty);
  });

  test('arm day matches the routine: 3 sets of 12 curls, 30 second rests', () {
    final arm = library.first;
    expect(arm.exercises.first.name, 'Bicep curl');
    expect(arm.exercises.first.sets, 3);
    expect(arm.exercises.first.reps, 12);
    expect(arm.exercises.every((e) => e.restSeconds == 30), isTrue);
  });

  test('the library is well formed', () {
    for (final w in library) {
      expect(w.exercises, isNotEmpty, reason: w.id);
      expect({for (final e in w.exercises) e.id}.length, w.exercises.length);
    }
  });

  test('a rest that ends unseen waits on Play instead of autoplaying', () {
    final (s, fx) = _run(Session.start(_small), const [
      ..._firstSet,
      RestOver(70000, autoplay: false),
    ]);
    expect(s.phase, Phase.ready);
    expect(s.playing, 'x');
    expect(s.startedAt, isNull);
    expect(s.progressOf('x').sets, 1);
    expect(fx, [isA<Resumed>()]);
  });

  test('an unseen rest after the last set still brings up the next', () {
    final (s, fx) = _run(Session.start(_small), const [
      ..._firstSet,
      RestOver(70000),
      SetLogged(100000),
      RestOver(130000, autoplay: false),
    ]);
    expect(s.playing, 'y');
    expect(s.phase, Phase.ready);
    expect(fx.last, isA<Switched>());
  });

  test('a session survives its JSON, mid-rest', () {
    final (s, _) = _run(Session.start(_small), const [
      ..._firstSet,
      RestNudged(10),
      SentToEnd('y'),
    ]);
    final back = Session.fromJson(s.toJson());
    expect(back.workout.id, 'w');
    expect(back.queue, s.queue);
    expect(back.progressOf('x'), s.progressOf('x'));
    expect(back.restFor('x'), 40);
    expect(back.phase, Phase.resting);
    expect(back.playing, 'x');
    expect(back.startedAt, s.startedAt);
    // Rules go on from where it was.
    final (next, _) = step(back, const RestOver(90000));
    expect(next.phase, Phase.working);
  });

  group('a set put right', () {
    test('takes the new reps, keeps its time, and changes nothing else', () {
      final (s, _) = _run(Session.start(_small), const [
        ..._firstSet,
        Picked('y'),
        SetFixed('x', 0, 9),
      ]);
      expect(s.progressOf('x'), const Progress([9], [40000]));
      expect(s.totals.reps, 9);
      expect(s.phase, Phase.resting);
      expect(s.restOf, 'x', reason: 'the rest is still the rest of x');
    });

    test('only a logged one, within the fewest and most reps', () {
      final (s, _) = _run(Session.start(_small), _firstSet);
      expect(step(s, const SetFixed('x', 1, 9)).$1, same(s));
      expect(step(s, const SetFixed('x', 0, 12)).$1, same(s));
      expect(step(s, const SetFixed('x', 0, 0)).$1.progressOf('x').logged, [1]);
      expect(step(s, const SetFixed('x', 0, 500)).$1.progressOf('x').logged, [
        99,
      ]);
    });
  });

  group('one more set', () {
    // Y's only set is logged, with x and z still to do.
    final (yDone, _) = _run(Session.start(_small), const [
      Picked('y'),
      SetLogged(1000),
      RestOver(2000),
    ]);

    test('of a done exercise puts it back up next', () {
      expect(yDone.isDone('y'), isTrue);
      final (s, _) = step(yDone, const SetAdded('y'));
      expect(s.isDone('y'), isFalse);
      expect(s.exercise('y').sets, 2);
      expect(s.ticked, 0);
      expect(s.extras, isEmpty, reason: 'not done yet');
      final (done, _) = _run(s, const [Picked('y'), SetLogged(5000)]);
      expect(done.progressOf('y').sets, 2);
      expect(done.extras, {'y': 1});
    });

    test('one at a time, and it can be taken back until it is done', () {
      final (s, _) = step(yDone, const SetAdded('y'));
      expect(step(s, const SetAdded('y')).$1, same(s));
      final (back, _) = step(s, const SetDropped('y'));
      expect(back.isDone('y'), isTrue);
      expect(back.exercise('y').sets, 1);
      // Up now, it can't go from under the person; and a planned set never goes.
      final (up, _) = step(s, const Picked('y'));
      expect(up.canDrop('y'), isFalse);
      expect(step(up, const SetDropped('y')).$1, same(up));
      expect(step(yDone, const SetDropped('x')).$1, same(yDone));
    });

    test('added during the rest after the last set, it plays next', () {
      final (s, _) = _run(Session.start(_small), const [
        Picked('y'),
        SetLogged(1000),
        SetAdded('y'),
        RestOver(61000),
      ]);
      expect(s.playing, 'y');
      expect(s.phase, Phase.working);
    });

    test('is kept in the JSON', () {
      final (s, _) = step(yDone, const SetAdded('y'));
      final back = Session.fromJson(jsonDecode(jsonEncode(s.toJson())));
      expect(back.added, {'y': 1});
      expect(back.exercise('y').sets, 2);
      // One written before sets could be added still reads.
      final old = s.toJson()..remove('added');
      expect(Session.fromJson(jsonDecode(jsonEncode(old))).added, isEmpty);
    });
  });

  test('JSON that is not a session is refused', () {
    expect(() => Session.fromJson({'phase': 'ready'}), throwsFormatException);
  });
}
