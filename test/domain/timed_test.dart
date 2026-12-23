import 'package:flutter_test/flutter_test.dart';
import 'package:playlift/src/domain/amount.dart';
import 'package:playlift/src/domain/draft.dart';
import 'package:playlift/src/domain/history.dart';
import 'package:playlift/src/domain/session.dart';
import 'package:playlift/src/domain/workout.dart';

/// Exercises counted in time: how a hold starts, ends and is logged, and what it counts towards.
void main() {
  const workout = Workout(
    id: 'core',
    title: 'Core',
    cover: 0xFF7CF05A,
    exercises: [
      Exercise.timed(id: 'plank', name: 'Plank', sets: 2, seconds: 45),
      Exercise(id: 'crunch', name: 'Crunch', sets: 1, reps: 15),
    ],
  );

  Session after(List<SessionEvent> events) =>
      events.fold(Session.start(workout), (s, e) => step(s, e).$1);

  test('Play gives five seconds to get in place, and a tap starts at once', () {
    final (s, effects) = step(Session.start(workout), const Played(1000));
    expect(s.phase, Phase.working);
    expect(s.startedAt, 1000 + getReadyMs);
    expect(s.holdEnds, 1000 + getReadyMs + 45000);
    expect((effects.single as Started).ms, -getReadyMs);

    final (now, started) = step(s, const Played(3000));
    expect(now.startedAt, 3000);
    expect((started.single as Started).ms, 0);
    expect(step(now, const Played(9000)).$2, isEmpty, reason: 'it plays');
    expect(
      step(s, const SetLogged(3000)).$2,
      isEmpty,
      reason: 'nothing is held yet',
    );
  });

  test('a hold is logged as long as it was held, up to its goal', () {
    Progress held(int ms) =>
        after([const Played(0), const Played(0), SetLogged(ms)])
            .progressOf('plank');
    // Play at 0, started at once by a tap at 0.
    expect(held(13900).logged, [13]);
    expect(held(200).logged, [1]);
    expect(held(45000), const Progress([45], [45000]));
    expect(held(99000), const Progress([45], [45000]), reason: 'found late');
    expect(after([const SetLogged(0)]).progressOf('plank').times, [null]);
  });

  test('− and + move a hold by five seconds, not below what is held', () {
    var s = after([const Played(0), const Played(0)]);
    s = step(s, const RepsNudged(1, at: 1000)).$1;
    expect(s.goalFor('plank'), 50);
    s = step(s, const RepsNudged(-1, at: 44000)).$1;
    expect(s.goalFor('plank'), 45);
    expect(step(s, const RepsNudged(-1, at: 41000)).$2, isEmpty);

    var short = Session.start(workout);
    for (var i = 0; i < 20; i++) {
      short = step(short, const RepsNudged(-1)).$1;
    }
    expect(short.goalFor('plank'), minHold);
  });

  test('Undo goes back to waiting on Play', () {
    final playing = after([const Played(0), const RepsNudged(1)]);
    final back = step(playing, const SetUndone()).$1;
    expect(back.phase, Phase.ready);
    expect(back.goalFor('plank'), 50);

    final early = after([
      const Played(0),
      const Played(0),
      const SetLogged(13000),
      const SetUndone(),
    ]);
    expect(early.phase, Phase.ready);
    expect(early.progressOf('plank').sets, 0);
    expect(early.goalFor('plank'), 45, reason: 'its plan, not the 13 held');
  });

  test('the next hold plays by itself after the rest', () {
    final (s, effects) = step(
      after([const SetLogged(0)]),
      const RestOver(60000),
    );
    expect(s.phase, Phase.working);
    expect(s.startedAt, 60000);
    expect(effects.whereType<Started>().single.ms, 0);
  });

  test('time held is never counted as reps, and can be put right', () {
    var s = after([
      const SetLogged(0),
      const RestOver(0),
      const SetLogged(20000),
      const RestOver(0),
      const SetLogged(0),
    ]);
    expect(s.phase, Phase.finished);
    expect(s.totals, (reps: 15, sets: 3, held: 65, exercises: 2));

    s = after([const SetLogged(0), const SetFixed('plank', 0, 5000)]);
    expect(s.progressOf('plank').logged, [maxHold]);
  });

  test('a session with a hold is read back as it was', () {
    final s = after([const Played(0), const RepsNudged(1)]);
    final back = Session.fromJson(s.toJson());
    expect(back.workout.exercises, workout.exercises);
    expect(back.holdEnds, s.holdEnds);
  });

  test('the best is the longest hold, over any set counted in reps', () {
    expect(const Best.held(50).beats(const Best.held(45)), isTrue);
    expect(const Best.held(45).beats(const Best.held(45)), isFalse);
    expect(const Best.held(5).beats(const Best(12, 3000)), isTrue);
    expect(const Best(12, 3000).beats(const Best.held(5)), isFalse);
    expect(Best.fromJson(const Best.held(45).toJson()), const Best.held(45));
    expect(Best.fromJson(const Best(4, 900).toJson()), const Best(4, 900));
  });

  test('a past session keeps its holds apart from its reps', () {
    final past = PastSession.of(
      after([
        const SetLogged(0),
        const RestOver(0),
        const SetLogged(20000),
        const RestOver(0),
        const SetLogged(0),
      ]),
      serial: 1,
      finishedAt: DateTime(2026, 12, 23),
      ms: 1,
    );
    final back = PastSession.fromJson(past.toJson());
    expect((back.reps, back.held, back.sets), (15, 65, 3));
    expect(back.exercises.first.best, const Best.held(45));
    expect(back.exercises.first.bestSet, 0);
    expect(back.fixed('plank', [45, 50]).exercises.first.bestSet, 1);
    expect(talliedText(reps: 45, held: 232), '45 reps · 3:52 held');
    expect(talliedText(reps: 0, held: 45), '0:45 held');
    expect(talliedText(reps: 0, held: 0), '0 reps');
  });

  test('a track held for a time moves by five seconds, and stays timed', () {
    var draft = Draft.of(workout).change('plank', Setting.time, -1);
    expect(draft.exercises.first.seconds, 40);
    draft = draft.change('plank', Setting.sets, 1).renamed('plank', 'Hold');
    expect(
      draft.exercises.first,
      const Exercise.timed(id: 'plank', name: 'Hold', sets: 3, seconds: 40),
    );
    expect(
      draft.change('crunch', Setting.time, 1).exercises.last.timed,
      isFalse,
    );
    final json = draft.exercises.first.toJson();
    expect(Exercise.fromJson(json), draft.exercises.first);
    expect(json['reps'], 1, reason: 'an older Playlift reads it still');
  });
}
