import '../../../domain/workout.dart';

/// How an exercise moves, which picks its artwork. A handful covers every exercise, the user's own
/// included, so nobody has to choose one.
enum Movement {
  /// A weight sinks and is driven up: squats, presses, dips.
  press,

  /// Pulled up from below: curls, deadlifts.
  pullUp,

  /// Pulled in from the side: rows, flies.
  pullIn,

  /// Pulled down from above: pulldowns, pushdowns, crunches.
  pullDown,

  /// Held still under tension: planks, and anything counted in time.
  hold;

  /// How long one rep of it takes in the artwork, in ms.
  double get repMs => switch (this) {
    press => 2300,
    pullUp || pullIn || pullDown => 1950,
    hold => double.infinity,
  };
}

const _byId = {
  'curl': Movement.pullUp,
  'hammer': Movement.pullUp,
  'deadlift': Movement.pullUp,
  'rdl': Movement.pullUp,
  'legcurl': Movement.pullUp,
  'raise': Movement.pullUp,
  'lateral': Movement.pullUp,
  'row': Movement.pullIn,
  'seatedrow': Movement.pullIn,
  'facepull': Movement.pullIn,
  'fly': Movement.pullIn,
  'pullup': Movement.pullDown,
  'pulldown': Movement.pullDown,
  'pushdown': Movement.pullDown,
  'crunch': Movement.pullDown,
};

/// How [exercise] moves: a hold when it is counted in time, as the list says when it is on it, and
/// otherwise a press.
Movement movementOf(Exercise exercise) => exercise.timed
    ? Movement.hold
    // A second one of the same exercise in a workout has a number after its id.
    : _byId[exercise.id.replaceFirst(RegExp(r'-\d+$'), '')] ?? Movement.press;
