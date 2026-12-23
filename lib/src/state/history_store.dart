import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../domain/history.dart';
import '../domain/session.dart';
import 'workout_store.dart';

/// How many past sessions are kept on the phone, newest first.
const keptSessions = 30;

/// How many of them the Library's Recently played shelf shows.
const shelfSessions = 8;

/// An exercise whose best set a session beat: its name and the new best.
typedef NewBest = ({String name, Best best});

/// The sessions played to the end, newest first, and each exercise's best set; written to
/// [saver] whenever a session is kept.
///
/// A session just kept stays off the shelf ([shelf]) until [reveal], so it can slide on as the
/// Library comes back into view rather than while it is hidden.
class HistoryStore extends ChangeNotifier {
  final WorkoutSaver saver;
  final List<PastSession> _sessions;
  final Map<String, Best> _bests;

  /// How many of the newest sessions the shelf doesn't show yet.
  int _hidden = 0;

  /// How long from [reveal] the newest session slides onto the shelf, in ms.
  double revealAfter = 0;

  /// The time now: when a session ends, and what the shelf's dates are counted from.
  final DateTime Function() now;

  HistoryStore({
    WorkoutSaver? saver,
    List<PastSession> sessions = const [],
    Map<String, Best> bests = const {},
    DateTime Function()? now,
  }) : saver = saver ?? MemorySaver(),
       now = now ?? DateTime.now,
       _sessions = [...sessions],
       _bests = {...bests};

  /// The history [saver] wrote last, or an empty one on a first run or when what was written
  /// cannot be read.
  static Future<HistoryStore> load(
    WorkoutSaver saver, {
    DateTime Function()? now,
  }) async {
    try {
      final json = await saver.read();
      if (json != null) {
        return HistoryStore.decode(json, saver: saver, now: now);
      }
    } on Object catch (error) {
      debugPrint('Playlift: history starts afresh ($error)');
    }
    return HistoryStore(saver: saver, now: now);
  }

  /// The history [json] holds, as [encode] wrote it; throws [FormatException] when it is not.
  factory HistoryStore.decode(
    String json, {
    WorkoutSaver? saver,
    DateTime Function()? now,
  }) {
    if (jsonDecode(json) case {
      'sessions': final List<Object?> sessions,
      'bests': final Map<String, Object?> bests,
    }) {
      return HistoryStore(
        saver: saver,
        now: now,
        sessions: [for (final s in sessions) PastSession.fromJson(s)],
        bests: {
          for (final MapEntry(:key, :value) in bests.entries)
            key: ?Best.fromJson(value),
        },
      );
    }
    throw const FormatException('not Playlift history');
  }

  String encode() => jsonEncode({
    'version': 1,
    'sessions': [for (final s in _sessions) s.toJson()],
    'bests': {
      for (final MapEntry(:key, :value) in _bests.entries) key: value.toJson(),
    },
  });

  /// Every kept session, newest first.
  List<PastSession> get sessions => List.unmodifiable(_sessions);

  /// The sessions the Recently played shelf shows, newest first.
  List<PastSession> get shelf =>
      List.unmodifiable(_sessions.skip(_hidden).take(shelfSessions));

  /// Exercise [id]'s best set, or null when it has never been played.
  Best? bestOf(String id) => _bests[id];

  /// [session] was played to the end just now, having taken [ms]: it is kept as the newest, off
  /// the shelf until [reveal], and each exercise's best set is updated. Returns the exercises
  /// whose best it beat (not the ones played for the first time).
  List<NewBest> record(Session session, {required int ms}) {
    final past = PastSession.of(
      session,
      serial: (_sessions.isEmpty ? 0 : _sessions.first.serial) + 1,
      finishedAt: now(),
      ms: ms,
    );
    if (past.exercises.isEmpty) return const [];
    final beaten = _beatenBy(past);
    for (final e in past.exercises) {
      final best = e.best;
      if (best != null && best.beats(_bests[e.id])) _bests[e.id] = best;
    }
    _sessions.insert(0, past);
    if (_sessions.length > keptSessions) _sessions.removeLast();
    _hidden++;
    notifyListeners();
    saver.write(encode());
    return beaten;
  }

  /// The exercises whose best set [session] beats, before it is kept ([record]).
  List<NewBest> beatenBy(Session session) =>
      _beatenBy(PastSession.of(session, serial: 0, finishedAt: now(), ms: 0));

  List<NewBest> _beatenBy(PastSession past) => [
    for (final e in past.exercises)
      if (e.best case final best?)
        // The first hold of an exercise counted in reps until now sets its best, but beats nothing.
        if (_bests[e.id] case final before?
            when before.timed == best.timed && best.beats(before))
          (name: e.name, best: best),
  ];

  /// The kept session numbered [serial], or null when it is no longer kept.
  PastSession? session(int serial) =>
      _sessions.where((s) => s.serial == serial).firstOrNull;

  /// Exercise [id]'s sets in session [serial] are put right as [logged], and its best set with
  /// them: a best that came from a set that was wrong falls back to the best of the kept sessions.
  void fix(int serial, String id, List<int> logged) {
    final at = _sessions.indexWhere((s) => s.serial == serial);
    if (at < 0) return;
    final was = _sessions[at].exercises.where((e) => e.id == id).firstOrNull;
    if (was == null || was.logged.length != logged.length) return;
    if (listEquals(was.logged, logged)) return;
    _sessions[at] = _sessions[at].fixed(id, logged);
    // Only this session's own best can be wrong now; an older one, maybe no longer kept, stands.
    Best? best = _bests[id] == was.best ? null : _bests[id];
    for (final past in _sessions) {
      for (final e in past.exercises) {
        if (e.id != id) continue;
        if (e.best case final set? when set.beats(best)) best = set;
      }
    }
    if (best != null) _bests[id] = best;
    notifyListeners();
    saver.write(encode());
  }

  /// The user's own exercise [id] is called [name] now: past sessions that have it show that.
  void rename(String id, String name) {
    var changed = false;
    for (final (i, past) in _sessions.indexed) {
      if (!past.exercises.any((e) => e.id == id && e.name != name)) continue;
      _sessions[i] = past.renamed(id, name);
      changed = true;
    }
    if (!changed) return;
    notifyListeners();
    saver.write(encode());
  }

  /// The sessions kept since the last reveal go onto the shelf, sliding on [after] ms from now.
  void reveal({double after = 0}) {
    if (_hidden == 0) return;
    _hidden = 0;
    revealAfter = after;
    notifyListeners();
  }
}
