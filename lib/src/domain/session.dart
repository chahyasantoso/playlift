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

/// The shortest and longest hold a set of a timed exercise can be, in seconds; − and + move it by
/// [holdStep]. One stopped early is logged as what it was, from 1 second.
const minHold = 5;
const maxHold = 600;
const holdStep = 5;

/// How long Play gives to get in place before a hold starts, in ms.
const getReadyMs = 5000;

/// The most sets an exercise can have.
const maxSets = 10;

/// How far one exercise has got: the reps of each set logged so far (or the seconds it was held, for
/// a timed exercise), in order, and how long each took in ms (null for a set logged without Play,
/// which has no time).
final class Progress {
  final List<int> logged;
  final List<int?> times;

  const Progress([this.logged = const [], this.times = const []]);

  /// This progress with one more set of [count], which took [ms].
  Progress plus(int count, int? ms) =>
      Progress([...logged, count], [...times, ms]);

  /// This progress less its last set.
  Progress less() => Progress(
    logged.sublist(0, logged.length - 1),
    times.sublist(0, times.length - 1),
  );

  /// This progress with set [set] (from 0) logged as [count] instead; its time stays.
  Progress fixed(int set, int count) =>
      Progress([...logged]..[set] = count, times);

  /// How many sets are logged.
  int get sets => logged.length;

  /// Every rep (or second) logged, across its sets.
  int get total => logged.fold(0, (a, b) => a + b);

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
  /// The workout as it is being played: as it started, and any sets [added] since.
  final Workout workout;

  /// How many sets each exercise was given during the workout, over its plan.
  final Map<String, int> added;

  /// Exercise ids in play order. Done ones stay where they were.
  final List<String> queue;
  final Map<String, Progress> progress;

  /// The reps (or seconds) the next set of each exercise will log when Done is tapped, where − or +
  /// changed them from its plan.
  final Map<String, int> planned;

  /// Each exercise's rest in seconds, where − or + changed it during a rest.
  final Map<String, int> rests;

  /// The exercise playing now; null once the session is over. While resting it is still the
  /// exercise whose set was just logged, even when that set was its last, unless another was
  /// picked meanwhile (see [restOf]).
  final String? playing;
  final Phase phase;

  /// While resting: the exercise whose set started the rest, when another exercise was picked
  /// during it and is [playing] now; otherwise null.
  final String? restOf;

  /// When the set playing now (or the one just logged with Play) started, in ms on the app's
  /// clock; null when no set has been played since the exercise came up. A hold's is [getReadyMs]
  /// after Play, so until then there is time to get in place.
  final int? startedAt;

  const Session._({
    required this.workout,
    this.added = const {},
    required this.queue,
    required this.progress,
    required this.planned,
    required this.rests,
    required this.playing,
    required this.phase,
    this.restOf,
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

  /// This session with what is given changed. [restOf] only lasts as long as it is given again.
  Session _copy({
    Workout? workout,
    Map<String, int>? added,
    List<String>? queue,
    Map<String, Progress>? progress,
    Map<String, int>? planned,
    Map<String, int>? rests,
    String? Function()? playing,
    Phase? phase,
    String? restOf,
    int? Function()? startedAt,
  }) => Session._(
    workout: workout ?? this.workout,
    added: added ?? this.added,
    queue: queue ?? this.queue,
    progress: progress ?? this.progress,
    planned: planned ?? this.planned,
    rests: rests ?? this.rests,
    playing: playing == null ? this.playing : playing(),
    phase: phase ?? this.phase,
    restOf: restOf,
    startedAt: startedAt == null ? this.startedAt : startedAt(),
  );

  /// The session as JSON, to keep a workout in progress on the phone.
  Map<String, Object?> toJson() => {
    'workout': workout.toJson(),
    'added': added,
    'queue': queue,
    'progress': {
      for (final MapEntry(:key, :value) in progress.entries)
        key: {'logged': value.logged, 'times': value.times},
    },
    'planned': planned,
    'rests': rests,
    'playing': playing,
    'phase': phase.name,
    'restOf': restOf,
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
      final restOf = json['restOf'];
      return Session._(
        workout: w,
        added: {
          if (json['added'] case final Map<String, Object?> added)
            for (final MapEntry(:key, :value) in added.entries)
              if (value is int && ids.contains(key)) key: value,
        },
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
        restOf: restOf is String && ids.contains(restOf) ? restOf : null,
        startedAt: json['startedAt'] as int?,
      );
    }
    throw FormatException('not a session: $json');
  }

  /// This session with [id] up and waiting on Play.
  Session _upNext(String id) =>
      _copy(playing: () => id, phase: Phase.ready, startedAt: () => null);

  /// This session with exercise [id] called [name], everything else as it is.
  Session renamed(String id, String name) =>
      _copy(workout: workout.renamed(id, name), restOf: restOf);

  Exercise exercise(String id) => workout.exercise(id);

  Progress progressOf(String id) => progress[id] ?? const Progress();

  /// What the next set of [id] will log, its reps or its seconds: its plan, unless − or + changed
  /// it.
  int goalFor(String id) => planned[id] ?? exercise(id).goal;

  /// The rest after a set of [id], in seconds: its plan, unless − or + changed it.
  int restFor(String id) => rests[id] ?? exercise(id).restSeconds;

  /// The exercise whose set started the rest running now; null when no rest runs.
  String? get restingFrom => phase == Phase.resting ? restOf ?? playing : null;

  /// How long the rest running now is in all, in seconds; 0 when none runs.
  int get restSeconds => switch (restingFrom) {
    final id? => restFor(id),
    null => 0,
  };

  /// Whether exercise [id] is ticked: all its sets logged.
  bool isDone(String id) => progressOf(id).doneFor(exercise(id));

  /// Whether exercise [id] has a set it was given during the workout still to do.
  bool hasSpare(String id) => (added[id] ?? 0) > 0 && !isDone(id);

  /// Whether exercise [id] can be given one more set: it has none waiting, and room for it.
  bool canAdd(String id) =>
      phase != Phase.finished && !hasSpare(id) && exercise(id).sets < maxSets;

  /// Whether the set [id] was given can be taken back: not while it is the one up.
  bool canDrop(String id) =>
      hasSpare(id) &&
      !(id == playing &&
          phase != Phase.resting &&
          progressOf(id).sets == exercise(id).sets - 1);

  /// The sets given during the workout that were logged, by exercise.
  Map<String, int> get extras => {
    for (final MapEntry(key: id, value: n) in added.entries)
      if (progressOf(id).sets - (exercise(id).sets - n) case final done
          when done > 0)
        id: done,
  };

  /// This session with exercise [id] given [by] sets more (or fewer).
  Session _resized(String id, int by) => _copy(
    workout: workout.withSets(id, exercise(id).sets + by),
    added: {...added, id: (added[id] ?? 0) + by},
    restOf: restOf,
  );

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

  /// Every rep, set and exercise done so far, and the seconds held in timed ones, which are never
  /// counted as reps.
  ({int reps, int sets, int held, int exercises}) get totals {
    var reps = 0, sets = 0, held = 0;
    for (final id in queue) {
      final p = progressOf(id);
      sets += p.sets;
      if (exercise(id).timed) {
        held += p.total;
      } else {
        reps += p.total;
      }
    }
    return (reps: reps, sets: sets, held: held, exercises: ticked);
  }

  /// When the hold playing now is over, in ms on the app's clock; null when none plays.
  int? get holdEnds => switch ((phase, current, startedAt)) {
    (Phase.working, final e?, final start?) when e.timed =>
      start + goalFor(e.id) * 1000,
    _ => null,
  };
}

/// What the person does.
sealed class SessionEvent {
  const SessionEvent();
}

/// Tapped Play at [at] ms: the exercise's first set starts, or, for a timed one, the time to get in
/// place; tapped again during that, the hold starts at once.
final class Played extends SessionEvent {
  final int at;
  const Played(this.at);
}

/// Tapped Done at [at] ms after doing a set: it is logged with the reps the button shows and the
/// time since its start. Before Play (Log 12) it is logged with no time. A hold is logged as long as
/// it was held, up to its goal, which it reaches by itself.
final class SetLogged extends SessionEvent {
  final int at;
  const SetLogged(this.at);
}

/// Tapped − or + before or during a set, at [at] ms: that set's reps change by [by], or a hold by as
/// many steps of [holdStep], though never to less than is held already.
final class RepsNudged extends SessionEvent {
  final int by;
  final int at;
  const RepsNudged(this.by, {this.at = 0});
}

/// Tapped − or + while resting: this exercise's rest changes by [by] seconds, from now on.
final class RestNudged extends SessionEvent {
  final int by;
  const RestNudged(this.by);
}

/// Tapped Undo. During a set: Play is taken back, and the exercise waits on Play again. During a
/// rest: the set just logged is taken back, and it plays again from its start (or waits on Play,
/// if it was logged without Play, or was a hold, which can't be picked up where it was left).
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

/// Tapped an exercise in the queue to play it now. A set being done is left unlogged; a rest runs
/// on over the new exercise.
final class Picked extends SessionEvent {
  final String id;
  const Picked(this.id);
}

/// Swiped an exercise away, its machine busy: it goes to the end of the queue.
final class SentToEnd extends SessionEvent {
  final String id;
  const SentToEnd(this.id);
}

/// Put right a set logged earlier: set [set] (from 0) of [id] was [reps] reps (or seconds).
final class SetFixed extends SessionEvent {
  final String id;
  final int set;
  final int reps;
  const SetFixed(this.id, this.set, this.reps);
}

/// Gave exercise [id] one more set, for this workout.
final class SetAdded extends SessionEvent {
  final String id;
  const SetAdded(this.id);
}

/// Took back the set exercise [id] was given ([SetAdded]), before it was done.
final class SetDropped extends SessionEvent {
  final String id;
  const SetDropped(this.id);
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
/// when a set taken back plays again), or starts in as many when less than 0: the time to get in
/// place before a hold.
final class Started extends SessionEffect {
  final int ms;
  const Started([this.ms = 0]);
}

/// A Play was taken back: Moko puts the bar down and the plate slows to a stop.
final class Stopped extends SessionEffect {
  const Stopped();
}

/// A set of [reps] (or seconds) was logged. With [quick] it was logged without Play (Log 12): Moko does its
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

/// The next set's reps (or seconds) are now [reps].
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

/// A different exercise plays: [to] in place of [from]. With [resting], the rest runs on.
final class Switched extends SessionEffect {
  final String from;
  final String to;
  final bool resting;
  const Switched(this.from, this.to, {this.resting = false});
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
      final timed = s.exercise(playing).timed;
      if (s.phase == Phase.working && timed && at < s.startedAt!) {
        // Tapped while getting in place: the hold starts now.
        return (s._copy(startedAt: () => at), const [Started()]);
      }
      if (s.phase != Phase.ready) return (s, const []);
      final wait = timed ? getReadyMs : 0;
      return (
        s._copy(phase: Phase.working, startedAt: () => at + wait),
        [Started(-wait)],
      );
    case SetLogged(:final at):
      if (s.phase != Phase.working && s.phase != Phase.ready) {
        return (s, const []);
      }
      final quick = s.phase == Phase.ready;
      final e = s.exercise(playing);
      final goal = s.goalFor(playing);
      final p = s.progressOf(playing);
      var ms = quick ? null : at - s.startedAt!;
      var reps = goal;
      if (e.timed && ms != null) {
        // Nothing is held yet while getting in place.
        if (ms < 0) return (s, const []);
        ms = ms.clamp(0, goal * 1000);
        reps = (ms ~/ 1000).clamp(1, goal);
      }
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
    case RepsNudged(:final by, :final at):
      if (s.phase != Phase.working && s.phase != Phase.ready) {
        return (s, const []);
      }
      if (s.exercise(playing).timed) {
        final hold = (s.goalFor(playing) + by * holdStep).clamp(
          minHold,
          maxHold,
        );
        final held = s.phase == Phase.working ? at - s.startedAt! : 0;
        if (hold == s.goalFor(playing) || hold * 1000 <= held) {
          return (s, const []);
        }
        return (
          s._copy(planned: {...s.planned, playing: hold}),
          [Planned(hold)],
        );
      }
      final reps = (s.goalFor(playing) + by).clamp(minReps, maxReps);
      if (reps == s.goalFor(playing)) return (s, const []);
      return (s._copy(planned: {...s.planned, playing: reps}), [Planned(reps)]);
    case RestNudged(:final by):
      final of = s.restingFrom;
      if (of == null) return (s, const []);
      final rest = (s.restFor(of) + by).clamp(minRest, maxRest);
      if (rest == s.restFor(of)) return (s, const []);
      return (
        s._copy(rests: {...s.rests, of: rest}, restOf: s.restOf),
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
      // The set that started the rest, which may be another exercise's by now.
      final of = s.restingFrom;
      if (of == null) return (s, const []);
      final p = s.progressOf(of);
      if (p.sets == 0) return (s, const []);
      final reps = p.logged.last;
      final ms = p.times.last;
      final e = s.exercise(of);
      // The set comes back as it was logged, so Done shows the same reps again; a hold as it was
      // planned, or as long as it was held if that is longer.
      final planned = {...s.planned}..remove(of);
      if (e.timed ? reps > e.goal : reps != e.goal) planned[of] = reps;
      final back = s._copy(
        progress: {...s.progress, of: p.less()},
        planned: planned,
        playing: () => of,
      );
      final switched = [if (of != playing) Switched(playing, of)];
      if (ms == null || e.timed) {
        return (
          back._copy(phase: Phase.ready, startedAt: () => null),
          [Unlogged(reps), ...switched, const Resumed()],
        );
      }
      // Played: the set plays on from its start, as if Done had not been tapped.
      return (
        back._copy(phase: Phase.working),
        [Unlogged(reps), ...switched, const Resumed(), Started(ms)],
      );
    case RestOver(:final at, :final autoplay):
      if (s.phase != Phase.resting) return (s, const []);
      if (!s.isDone(playing) && (!autoplay || s.restOf != null)) {
        // Unseen, autoplay off, or another exercise picked during the rest: it waits on Play.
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
      return _switch(s, playing, id);
    case SentToEnd(:final id):
      if (!s.queue.contains(id) || s.isDone(id)) return (s, const []);
      final queue = [...s.queue]..remove(id);
      queue.add(id);
      final moved = s._copy(queue: queue, restOf: s.restOf);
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
      final (switched, effects) = _switch(moved, id, next);
      return (switched, [Reordered(id), ...effects]);
    case SetFixed(:final id, :final set, :final reps):
      if (!s.queue.contains(id)) return (s, const []);
      final p = s.progressOf(id);
      final fixed = s.exercise(id).timed
          ? reps.clamp(1, maxHold)
          : reps.clamp(minReps, maxReps);
      if (set < 0 || set >= p.sets || p.logged[set] == fixed) {
        return (s, const []);
      }
      return (
        s._copy(
          progress: {...s.progress, id: p.fixed(set, fixed)},
          restOf: s.restOf,
        ),
        const [],
      );
    case SetAdded(:final id):
      if (!s.queue.contains(id) || !s.canAdd(id)) return (s, const []);
      return (s._resized(id, 1), const []);
    case SetDropped(:final id):
      if (!s.queue.contains(id) || !s.canDrop(id)) return (s, const []);
      return (s._resized(id, -1), const []);
    case EndPressed():
      return (
        s._copy(playing: () => null, phase: Phase.finished),
        const [Finished()],
      );
  }
}

/// [s] with exercise [to] up in place of [from], waiting on Play; a rest running on runs on, still
/// the rest of the set that started it.
(Session, List<SessionEffect>) _switch(Session s, String from, String to) {
  final of = s.restingFrom;
  if (of == null) return (s._upNext(to), [Switched(from, to)]);
  return (
    s._copy(playing: () => to, restOf: of == to ? null : of),
    [Switched(from, to, resting: true)],
  );
}
