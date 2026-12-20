import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../domain/moko_stage.dart';
import '../../../state/workout_store.dart';

/// Points Moko needs to go up one level: one point a rep.
const pointsPerLevel = 100;

/// What one finished workout gave Moko: its level and points before and after.
typedef Gain = ({int fromLevel, int fromPoints, int toLevel, int toPoints});

/// How far a [gain] has filled Moko's bar, from where it started to where it ends: in levels,
/// so 0.7 to 1.02 fills the last 30 points of one level and 2 points of the next.
extension GainFill on Gain {
  double get fromFill => fromPoints / pointsPerLevel;
  double get toFill => (toLevel - fromLevel) + toPoints / pointsPerLevel;
  bool get levelledUp => toLevel > fromLevel;

  /// Whether the new level is a new form of Moko's.
  bool get evolves => MokoStage.at(toLevel) != MokoStage.at(fromLevel);
}

/// Moko as it grows: its level, its points toward the next, and how many workouts it has
/// finished. Written to [saver] after every finished workout, so it keeps growing between runs.
class MokoGrowth extends ChangeNotifier {
  final WorkoutSaver saver;
  int _level;
  int _points;
  int _finished;
  String? _lastFinished;

  /// Moko starts as a hatchling near its next form, so the first finished workout in a demo
  /// reaches a new level and a new form.
  MokoGrowth({
    WorkoutSaver? saver,
    this._level = 4,
    this._points = 70,
    this._finished = 0,
    this._lastFinished,
  }) : saver = saver ?? MemorySaver();

  /// The growth [saver] wrote last, or the demo start on a first run or when what was written
  /// cannot be read.
  static Future<MokoGrowth> load(WorkoutSaver saver) async {
    try {
      final json = await saver.read();
      if (json != null) return MokoGrowth.decode(json, saver: saver);
    } on Object catch (error) {
      debugPrint('Playlift: Moko starts afresh ($error)');
    }
    return MokoGrowth(saver: saver);
  }

  /// The growth [json] holds, as [encode] wrote it; throws [FormatException] when it is not.
  factory MokoGrowth.decode(String json, {WorkoutSaver? saver}) {
    if (jsonDecode(json)
        case {
              'level': final int level,
              'points': final int points,
              'finished': final int finished,
            } &&
            final Map<String, Object?> raw
        when level >= 1 &&
            points >= 0 &&
            points < pointsPerLevel &&
            finished >= 0) {
      return MokoGrowth(
        saver: saver,
        level: level,
        points: points,
        finished: finished,
        lastFinished: raw['lastFinished'] as String?,
      );
    }
    throw const FormatException('not Moko\'s growth');
  }

  String encode() => jsonEncode({
    'level': _level,
    'points': _points,
    'finished': _finished,
    'lastFinished': _lastFinished,
  });

  int get level => _level;
  int get points => _points;

  /// How many workouts have been finished.
  int get finished => _finished;

  /// The workout finished last, or null.
  String? get lastFinished => _lastFinished;

  /// A workout of [reps] reps was finished: Moko gets a point a rep and goes up a level each
  /// [pointsPerLevel] points.
  Gain add(String workout, int reps) {
    final from = (level: _level, points: _points);
    var points = _points + reps;
    var level = _level;
    while (points >= pointsPerLevel) {
      points -= pointsPerLevel;
      level++;
    }
    _level = level;
    _points = points;
    _finished++;
    _lastFinished = workout;
    notifyListeners();
    saver.write(encode());
    return (
      fromLevel: from.level,
      fromPoints: from.points,
      toLevel: level,
      toPoints: points,
    );
  }
}
