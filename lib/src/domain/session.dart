import 'workout.dart';

/// Where a session is: waiting on Play before an exercise's first set, doing a set, resting
/// after one, or over.
enum Phase { ready, working, resting, finished }

/// The fewest and most reps a set can be logged with, and the shortest and longest rest, in
/// seconds; − and + move the rest by [restStep].
const minReps = 1;
const maxReps = 99;
const minRest = 10;
const maxRest = 300;
const restStep = 10;

/// How far one exercise has got: the reps of each set logged so far, in order, and how long
/// each took in ms (null for a set logged without Play, which has no time).
final class Progress {
  final List<int> logged;
  final List<int?> times;

  const Progress([this.logged = const [], this.times = const []]);

  /// This progress with one more set of [reps], which took [ms].
  Progress plus(int reps, int? ms) =>
      Progress([...logged, reps], [...times, ms]);

  /// This progress less its last set.
  Progress less() => Progress(
    logged.sublist(0, logged.length - 1),
    times.sublist(0, times.length - 1),
  );

  /// How many sets are logged.
  int get sets => logged.length;

  /// Every rep logged, across its sets.
  int get reps => logged.fold(0, (a, b) => a + b);

  /// Whether every set of [exercise] is logged.
  bool doneFor(Exercise exercise) => sets >= exercise.sets;

  @override
  bool operator ==(Object other) {
    if (other is! Progress ||
        other.logged.length != logged.length ||
        other.times.length != times.length) {
      return false;
    }
    for (var i = 0; i < logged.length; i++) {
      if (other.logged[i] != logged[i]) return false;
    }
    for (var i = 0; i < times.length; i++) {
      if (other.times[i] != times[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(logged), Object.hashAll(times));

  @override
  String toString() => 'Progress($logged, $times)';
}

/// One workout being played: the queue of exercises in the order they will play, how far each
/// has got, which one plays, the reps the next set will log, each exercise's rest, and the
/// phase. Immutable; [step] makes the next one.
final class Session {
  final Workout workout;

  /// Exercise ids in play order. Done ones stay where they were.
  final List<String> queue;
  final Map<String, Progress> progress;

  /// The reps the next set of each exercise will log when Done is tapped, where − or + changed
  /// them from its plan.
  final Map<String, int> planned;

  /// Each exercise's rest in seconds, where − or + changed it during a rest.
  final Map<String, int> rests;

  /// The exercise playing now; null once the session is over. While resting it is still the
  /// exercise whose set was just logged, even when that set was its last.
  final String? playing;
  final Phase phase;

  /// When the set playing now (or the one just logged with Play) started, in ms on the app's
  /// clock; null when no set has been played since the exercise came up.
  final int? startedAt;

  const Session._({
    required this.workout,
    required this.queue,
    required this.progress,
    required this.planned,
    required this.rests,
    required this.playing,
    required this.phase,
    this.startedAt,
  });

  /// A fresh session of [workout], its first exercise up and waiting on Play.
  factory Session.start(Workout workout) => Session._(
    workout: workout,
    queue: [for (final e in workout.exercises) e.id],
    progress: {for (final e in workout.exercises) e.id: const Progress()},
    planned: const {},
    rests: const {},
    playing: workout.exercises.first.id,
    phase: Phase.ready,
  );

  Session _copy({
    List<String>? queue,
    Map<String, Progress>? progress,
    Map<String, int>? planned,
    Map<String, int>? rests,
    String? Function()? playing,
    Phase? phase,
    int? Function()? startedAt,
  }) => Session._(
    workout: workout,
    queue: queue ?? this.queue,
    progress: progress ?? this.progress,
    planned: planned ?? this.planned,
    rests: rests ?? this.rests,
    playing: playing == null ? this.playing : playing(),
    phase: phase ?? this.phase,
    startedAt: startedAt == null ? this.startedAt : startedAt(),
  );

  /// The session as JSON, to keep a workout in progress on the phone.
  Map<String, Object?> toJson() => {
    'workout': workout.toJson(),
    'queue': queue,
    'progress': {
      for (final MapEntry(:key, :value) in progress.entries)
        key: {'logged': value.logged, 'times': value.times},
    },
    'planned': planned,
    'rests': rests,
    'playing': playing,
    'phase': phase.name,
    'startedAt': startedAt,
  };

  /// The session [json] holds, as [toJson] wrote it; throws [FormatException] when it is not.
  factory Session.fromJson(Object? json) {
    if (json case {
      'workout': final Object workout,
      'queue': final List<Object?> queue,
      'progress': final Map<String, Object?> progress,
      'planned': final Map<String, Object?> planned,
      'rests': final Map<String, Object?> rests,
      'phase': final String phase,
    }) {
      final w = Workout.fromJson(workout);
      final ids = {for (final e in w.exercises) e.id};
      final order = [for (final id in queue) id as String];
      if (order.length != ids.length || !order.every(ids.contains)) {
        throw FormatException('queue does not match the workout: $json');
      }
      final playing = json['playing'];
      return Session._(
        workout: w,
        queue: order,
        progress: {
          for (final MapEntry(:key, :value) in progress.entries)
            key: switch (value) {
              {
                'logged': final List<Object?> logged,
                'times': final List<Object?> times,
              }
                  when logged.length == times.length =>
                Progress(
                  [for (final r in logged) r as int],
                  [for (final t in times) t as int?],
                ),
              _ => throw FormatException('not progress: $value'),
            },
        },
        planned: {
          for (final MapEntry(:key, :value) in planned.entries)
            key: value as int,
        },
        rests: {
          for (final MapEntry(:key, :value) in rests.entries) key: value as int,
        },
        playing: playing is String && ids.contains(playing) ? playing : null,
        phase: Phase.values.byName(phase),
        startedAt: json['startedAt'] as int?,
      );
    }
    throw FormatException('not a session: $json');
  }

  /// This session with [id] up and waiting on Play.
  Session _upNext(String id) =>
      _copy(playing: () => id, phase: Phase.ready, startedAt: () => null);

  Exercise exercise(String id) => workout.exercise(id);

  Progress progressOf(String id) => progress[id] ?? const Progress();

  /// The reps the next set of [id] will log: its plan, unless − or + changed it.
  int repsFor(String id) => planned[id] ?? exercise(id).reps;

  /// The rest after a set of [id], in seconds: its plan, unless − or + changed it.
  int restFor(String id) => rests[id] ?? exercise(id).restSeconds;

  /// Whether exercise [id] is ticked: all its sets logged.
  bool isDone(String id) => progressOf(id).doneFor(exercise(id));

  /// The exercise playing now, or null once over.
  Exercise? get current => playing == null ? null : exercise(playing!);

  /// How many exercises are ticked.
  int get ticked => queue.where(isDone).length;

  /// The first unticked exercise after [id] in the queue, going round to the start, other than
  /// [id] itself; null when every other one is ticked.
  String? nextAfter(String id) {
    final at = queue.indexOf(id);
    for (var k = 1; k < queue.length; k++) {
      final candidate = queue[(at + k) % queue.length];
      if (!isDone(candidate)) return candidate;
    }
    return null;
  }

  /// The exercise that plays after the current one, or null when none is left.
  String? get upNext => playing == null ? null : nextAfter(playing!);

  /// Every rep, set and exercise done so far.
  ({int reps, int sets, int exercises}) get totals {
    var reps = 0, sets = 0;
    for (final id in queue) {
      final p = progressOf(id);
      sets += p.sets;
      reps += p.reps;
    }
    return (reps: reps, sets: sets, exercises: ticked);
  }
}

/// What the person does.
sealed class SessionEvent {
  const SessionEvent();
}

/// Tapped Play at [at] ms: the exercise's first set starts.
final class Played extends SessionEvent {
  final int at;
  const Played(this.at);
}

/// Tapped Done at [at] ms after doing a set: it is logged with the reps the button shows and the
/// time since its start. Before Play (Log 12) it is logged with no time.
final class SetLogged extends SessionEvent {
  final int at;
  const SetLogged(this.at);
}

/// Tapped − or + before or during a set: that set's reps change by [by].
final class RepsNudged extends SessionEvent {
  final int by;
  const RepsNudged(this.by);
}

/// Tapped − or + while resting: this exercise's rest changes by [by] seconds, from now on.
final class RestNudged extends SessionEvent {
  final int by;
  const RestNudged(this.by);
}

/// Tapped Undo. During a set: Play is taken back, and the exercise waits on Play again. During a
/// rest: the set just logged is taken back, and it plays again from its start (or waits on Play,
/// if it was logged without Play).
final class SetUndone extends SessionEvent {
  const SetUndone();
}

/// The rest ran out at [at] ms, or was dragged to its end: the next set plays by itself. With
/// [autoplay] false (the rest ended while Now playing wasn't on screen) it waits on Play instead,
/// so a set's time never starts without the person there.
final class RestOver extends SessionEvent {
  final int at;
  final bool autoplay;
  const RestOver(this.at, {this.autoplay = true});
}

/// Tapped an exercise in the queue to play it now.
final class Picked extends SessionEvent {
  final String id;
  const Picked(this.id);
}

/// Swiped an exercise away, its machine busy: it goes to the end of the queue.
final class SentToEnd extends SessionEvent {
  final String id;
  const SentToEnd(this.id);
}

/// Chose End workout.
final class EndPressed extends SessionEvent {
  const EndPressed();
}

/// What changed, for the motion and the screen.
sealed class SessionEffect {
  const SessionEffect();
}

/// A set started: Moko lifts with you and the plate spins. It has run [ms] already (more than 0
/// when a set taken back plays again).
final class Started extends SessionEffect {
  final int ms;
  const Started([this.ms = 0]);
}

/// A Play was taken back: Moko puts the bar down and the plate slows to a stop.
final class Stopped extends SessionEffect {
  const Stopped();
}

/// A set of [reps] was logged. With [quick] it was logged without Play (Log 12): Moko does its
/// reps quickly; otherwise Moko, lifting already, puts the bar down.
final class Logged extends SessionEffect {
  final int reps;
  final bool quick;
  const Logged(this.reps, {this.quick = false});
}

/// The set of [reps] just logged was taken back.
final class Unlogged extends SessionEffect {
  final int reps;
  const Unlogged(this.reps);
}

/// The next set's reps are now [reps].
final class Planned extends SessionEffect {
  final int reps;
  const Planned(this.reps);
}

/// A rest of [ms] starts after set [set] (from 1) of the playing exercise.
final class Rested extends SessionEffect {
  final int set;
  final int ms;
  const Rested(this.set, this.ms);
}

/// The running rest is now [ms] long in all.
final class RestChanged extends SessionEffect {
  final int ms;
  const RestChanged(this.ms);
}

/// The rest is over (or was taken back).
final class Resumed extends SessionEffect {
  const Resumed();
}

/// Exercise [id] is ticked.
final class Ticked extends SessionEffect {
  final String id;
  const Ticked(this.id);
}

/// A different exercise plays: [to] in place of [from].
final class Switched extends SessionEffect {
  final String from;
  final String to;
  const Switched(this.from, this.to);
}

/// The queue's order changed: [id] went to the end.
final class Reordered extends SessionEffect {
  final String id;
  const Reordered(this.id);
}

/// The session is over.
final class Finished extends SessionEffect {
  const Finished();
}

/// The session after [event], and what changed. An event that does not apply changes nothing.
(Session, List<SessionEffect>) step(Session s, SessionEvent event) {
  final playing = s.playing;
  if (s.phase == Phase.finished || playing == null) return (s, const []);
  switch (event) {
    case Played(:final at):
      if (s.phase != Phase.ready) return (s, const []);
      return (
        s._copy(phase: Phase.working, startedAt: () => at),
        const [Started()],
      );
    case SetLogged(:final at):
      if (s.phase != Phase.working && s.phase != Phase.ready) {
        return (s, const []);
      }
      final quick = s.phase == Phase.ready;
      final e = s.exercise(playing);
      final reps = s.repsFor(playing);
      final p = s.progressOf(playing);
      final ms = quick ? null : at - s.startedAt!;
      // The next set goes back to the plan; − and + were for this one.
      final logged = s._copy(
        progress: {...s.progress, playing: p.plus(reps, ms)},
        planned: {...s.planned}..remove(playing),
      );
      final sets = p.sets + 1;
      final ticked = sets >= e.sets;
      // The workout's very last set needs no rest.
      if (ticked && logged.nextAfter(playing) == null) {
        return (
          logged._copy(playing: () => null, phase: Phase.finished),
          [Logged(reps, quick: quick), Ticked(playing), const Finished()],
        );
      }
      return (
        logged._copy(phase: Phase.resting),
        [
          Logged(reps, quick: quick),
          if (ticked) Ticked(playing),
          Rested(sets, logged.restFor(playing) * 1000),
        ],
      );
    case RepsNudged(:final by):
      if (s.phase != Phase.working && s.phase != Phase.ready) {
        return (s, const []);
      }
      final reps = (s.repsFor(playing) + by).clamp(minReps, maxReps);
      if (reps == s.repsFor(playing)) return (s, const []);
      return (s._copy(planned: {...s.planned, playing: reps}), [Planned(reps)]);
    case RestNudged(:final by):
      if (s.phase != Phase.resting) return (s, const []);
      final rest = (s.restFor(playing) + by).clamp(minRest, maxRest);
      if (rest == s.restFor(playing)) return (s, const []);
      return (
        s._copy(rests: {...s.rests, playing: rest}),
        [RestChanged(rest * 1000)],
      );
    case SetUndone():
      if (s.phase == Phase.working) {
        // A Play tapped by mistake: back to waiting on Play. A set that autoplayed after a rest
        // goes back to waiting on Play too.
        return (
          s._copy(phase: Phase.ready, startedAt: () => null),
          const [Stopped()],
        );
      }
      if (s.phase != Phase.resting) return (s, const []);
      final p = s.progressOf(playing);
      if (p.sets == 0) return (s, const []);
      final reps = p.logged.last;
      final ms = p.times.last;
      // The set comes back as it was logged, so Done shows the same reps again.
      final planned = {...s.planned}..remove(playing);
      if (reps != s.exercise(playing).reps) planned[playing] = reps;
      final back = s._copy(
        progress: {...s.progress, playing: p.less()},
        planned: planned,
      );
      if (ms == null) {
        return (
          back._copy(phase: Phase.ready, startedAt: () => null),
          [Unlogged(reps), const Resumed()],
        );
      }
      // Played: the set plays on from its start, as if Done had not been tapped.
      return (
        back._copy(phase: Phase.working),
        [Unlogged(reps), const Resumed(), Started(ms)],
      );
    case RestOver(:final at, :final autoplay):
      if (s.phase != Phase.resting) return (s, const []);
      if (!s.isDone(playing) && !autoplay) {
        // Unseen: the next set waits on Play.
        return (
          s._copy(phase: Phase.ready, startedAt: () => null),
          const [Resumed()],
        );
      }
      if (!s.isDone(playing)) {
        // Autoplay: the next set starts by itself.
        return (
          s._copy(phase: Phase.working, startedAt: () => at),
          const [Resumed(), Started()],
        );
      }
      // The rest after an exercise's last set is over: the next one comes up, waiting on Play.
      final next = s.nextAfter(playing);
      if (next == null) {
        return (
          s._copy(playing: () => null, phase: Phase.finished),
          const [Resumed(), Finished()],
        );
      }
      return (s._upNext(next), [const Resumed(), Switched(playing, next)]);
    case Picked(:final id):
      if (id == playing || !s.queue.contains(id) || s.isDone(id)) {
        return (s, const []);
      }
      return (s._upNext(id), [Switched(playing, id)]);
    case SentToEnd(:final id):
      if (!s.queue.contains(id) || s.isDone(id)) return (s, const []);
      final queue = [...s.queue]..remove(id);
      queue.add(id);
      final moved = s._copy(queue: queue);
      if (id != playing) return (moved, [Reordered(id)]);
      // The playing one is busy: the next one that waits comes up, if any; the one sent keeps its
      // sets for later.
      final before = s.queue.indexOf(id);
      String? next;
      for (var k = 0; k < queue.length - 1; k++) {
        final candidate = queue[(before + k) % (queue.length - 1)];
        if (!moved.isDone(candidate)) {
          next = candidate;
          break;
        }
      }
      if (next == null) return (moved, [Reordered(id)]);
      return (moved._upNext(next), [Reordered(id), Switched(id, next)]);
    case EndPressed():
      return (
        s._copy(playing: () => null, phase: Phase.finished),
        const [Finished()],
      );
  }
}
