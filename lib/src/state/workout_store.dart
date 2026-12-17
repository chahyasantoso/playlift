import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/workout.dart';

/// How many workouts the Library holds at most; with that many, the blank cover goes.
const maxWorkouts = 12;

/// Where the workouts are kept between runs: one JSON string.
abstract interface class WorkoutSaver {
  /// What was written last, or null on a first run.
  Future<String?> read();

  Future<void> write(String json);
}

/// Keeps one JSON string on the phone, in its shared preferences, under [key]: the workouts by
/// default, Moko's growth under `playlift.moko`.
final class PrefsSaver implements WorkoutSaver {
  final String key;

  PrefsSaver([this.key = 'playlift.workouts']);

  @override
  Future<String?> read() async =>
      (await SharedPreferences.getInstance()).getString(key);

  @override
  Future<void> write(String json) async =>
      (await SharedPreferences.getInstance()).setString(key, json);
}

/// Keeps the workouts in memory only: for tests, and a run that starts afresh each time.
final class MemorySaver implements WorkoutSaver {
  String? written;

  MemorySaver([this.written]);

  @override
  Future<String?> read() async => written;

  @override
  Future<void> write(String json) async => written = json;
}

/// The user's workouts and the Library's order of them, written to [saver] on every change.
///
/// A workout keeps its place in [workouts] for good (a new one goes at the end), so its place is
/// also its cover's on the Library's drum; [order] is the shelf's order, which the user changes.
/// A deleted workout leaves [order] but keeps its place, so it can be brought back; a new workout
/// takes a deleted one's place only once every place is taken.
class WorkoutStore extends ChangeNotifier {
  final WorkoutSaver saver;
  final List<Workout> _workouts;
  List<String> _order;

  /// The workouts deleted from the Library: off the shelf, kept until their place is needed.
  final Set<String> _removed;

  /// Each exercise's rest, in seconds, as it was last changed during a workout.
  final Map<String, int> _rests;

  /// A store of [workouts] in [order] (their own order when null). Starts with the made-up
  /// library.
  WorkoutStore({
    WorkoutSaver? saver,
    List<Workout> workouts = library,
    List<String>? order,
    Map<String, int> rests = const {},
    Set<String> removed = const {},
  }) : saver = saver ?? MemorySaver(),
       _workouts = [...workouts],
       _removed = {...removed},
       _order = [
         for (final id in order ?? [for (final w in workouts) w.id])
           if (!removed.contains(id)) id,
       ],
       _rests = {...rests};

  /// The store [saver] wrote last, or the made-up library on a first run or when what was written
  /// cannot be read.
  static Future<WorkoutStore> load(WorkoutSaver saver) async {
    try {
      final json = await saver.read();
      if (json != null) return WorkoutStore.decode(json, saver: saver);
    } on Object catch (error) {
      debugPrint('Playlift: starting from the made-up library ($error)');
    }
    return WorkoutStore(saver: saver);
  }

  /// The store [json] holds, as [encode] wrote it; throws [FormatException] when it is not.
  factory WorkoutStore.decode(String json, {WorkoutSaver? saver}) {
    final raw = jsonDecode(json);
    if (raw case {
      'workouts': final List<Object?> workouts,
      'order': final List<Object?> order,
    }) {
      final all = [for (final w in workouts) Workout.fromJson(w)];
      final removed = {
        if (raw['removed'] case final List<Object?> gone)
          for (final id in gone)
            if (id is String) id,
      };
      final ids = {
        for (final w in all)
          if (!removed.contains(w.id)) w.id,
      };
      final kept = [
        for (final id in order)
          if (id is String && ids.contains(id)) id,
      ];
      // A workout the order lost still shows, at the end.
      final shown = [...kept, ...ids.where((id) => !kept.contains(id))];
      return WorkoutStore(
        saver: saver,
        workouts: all,
        order: shown,
        removed: removed,
        rests: {
          if (raw['rests'] case final Map<String, Object?> rests)
            for (final MapEntry(:key, :value) in rests.entries)
              if (value is int) key: value,
        },
      );
    }
    throw FormatException('not a Playlift library: $json');
  }

  /// Every workout, in the order they were made.
  List<Workout> get workouts => List.unmodifiable(_workouts);

  /// The workouts' ids in the Library's order.
  List<String> get order => List.unmodifiable(_order);

  /// Whether the Library holds as many workouts as it can.
  bool get full => _workouts.length - _removed.length >= maxWorkouts;

  /// Whether workout [id] was deleted.
  bool isRemoved(String id) => _removed.contains(id);

  Workout workout(String id) => _workouts.firstWhere((w) => w.id == id);

  /// Where workout [id] stands among [workouts]: its cover on the drum.
  int coverOf(String id) => _workouts.indexWhere((w) => w.id == id);

  /// An id no workout has yet.
  String newId() {
    var n = _workouts.length + 1;
    while (_workouts.any((w) => w.id == 'w$n')) {
      n++;
    }
    return 'w$n';
  }

  /// [workout] kept: it takes the place of the one with its id, or goes at the end of
  /// [workouts] and the start of [order] as a new one.
  void put(Workout workout) {
    final at = coverOf(workout.id);
    if (at >= 0) {
      _workouts[at] = workout;
    } else {
      if (full) return;
      if (_workouts.length >= maxWorkouts) {
        // Every place is taken: the new workout takes the first deleted one's for good.
        final slot = _workouts.indexWhere((w) => _removed.contains(w.id));
        _removed.remove(_workouts[slot].id);
        _workouts[slot] = workout;
      } else {
        _workouts.add(workout);
      }
      _order = [workout.id, ..._order];
    }
    _changed();
  }

  /// Workout [id] is deleted: it leaves the shelf. Its past sessions stay in the history.
  void remove(String id) {
    if (!_order.contains(id)) return;
    _removed.add(id);
    _order = [..._order]..remove(id);
    _changed();
  }

  /// Deleted workout [id] comes back, at place [at] on the shelf.
  void restore(String id, int at) {
    if (!_removed.remove(id)) return;
    _order = [..._order]..insert(at.clamp(0, _order.length), id);
    _changed();
  }

  /// The Library's order is now [order].
  void reorder(List<String> order) {
    if (listEquals(order, _order)) return;
    _order = [...order];
    _changed();
  }

  /// The rest exercise [id] was last given during a workout, in seconds, or null.
  int? restOf(String id) => _rests[id];

  /// The rests changed during a workout, by exercise id, are kept: every workout with that
  /// exercise rests that long from now on, and a new track of it in the editor starts with it.
  void rememberRests(Map<String, int> rests) {
    var changed = false;
    for (final MapEntry(key: id, value: seconds) in rests.entries) {
      if (_rests[id] != seconds) {
        _rests[id] = seconds;
        changed = true;
      }
      for (var i = 0; i < _workouts.length; i++) {
        final w = _workouts[i];
        if (!w.exercises.any((e) => e.id == id && e.restSeconds != seconds)) {
          continue;
        }
        _workouts[i] = Workout(
          id: w.id,
          title: w.title,
          cover: w.cover,
          exercises: [
            for (final e in w.exercises)
              e.id == id ? e.copyWith(restSeconds: seconds) : e,
          ],
        );
        changed = true;
      }
    }
    if (changed) _changed();
  }

  /// The store as JSON, as [decode] reads it.
  String encode() => jsonEncode({
    'version': 1,
    'workouts': [for (final w in _workouts) w.toJson()],
    'order': _order,
    'removed': [..._removed],
    'rests': _rests,
  });

  void _changed() {
    notifyListeners();
    saver.write(encode());
  }
}
