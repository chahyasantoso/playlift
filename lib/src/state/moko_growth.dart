import 'package:flutter/foundation.dart';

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
}

/// Moko as it grows: its level, its points toward the next, and how many workouts it has
/// finished. Kept in memory while the app runs (the prototype saves nothing).
class MokoGrowth extends ChangeNotifier {
  int _level;
  int _points;
  int _finished = 0;
  String? _lastFinished;

  /// Moko starts a little way up so the first finished workout in a demo reaches a new level.
  MokoGrowth([this._level = 3, this._points = 70]);

  int get level => _level;
  int get points => _points;

  /// How many workouts have been finished since the app started.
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
    return (
      fromLevel: from.level,
      fromPoints: from.points,
      toLevel: level,
      toPoints: points,
    );
  }
}
