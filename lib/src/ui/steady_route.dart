import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// A route whose flight never jumps. Building a whole page, or laying the Library out again with a
/// new workout in it, takes longer than a frame on a phone, and Flutter counts that time as part
/// of the transition: the cover would set off in one slow frame and leap on the next. Here the
/// work is done while all stands still, and the flight runs evenly from the frame after it, there
/// and back.
mixin SteadyRoute<T> on TransitionRoute<T> {
  /// Whether the route moves this way; false leaves its transitions to Flutter.
  bool get steady => true;

  @override
  Simulation? createSimulation({required bool forward}) {
    if (!steady) return super.createSimulation(forward: forward);
    if (forward) {
      return SteadyFlight(transitionDuration.inMicroseconds / 1e6);
    }
    // Let go after a drag by hand, the page goes on from where the finger left it.
    if (controller?.value != 1) return super.createSimulation(forward: false);
    return SteadyFlight.back(reverseTransitionDuration.inMicroseconds / 1e6);
  }
}

/// Goes evenly from 0 to 1 in [seconds], or from 1 to 0, counted from the first frame after the
/// one it starts in. A frame held up on the way holds the flight up too, so it goes on from where
/// it was seen last instead of leaping ahead. It gives up only so much time this way: a phone that
/// is slow throughout still lands about when it should.
final class SteadyFlight extends Simulation {
  final double seconds;
  final bool _back;

  SteadyFlight(this.seconds) : _back = false;

  SteadyFlight.back(this.seconds) : _back = true;

  /// How far the first step goes, a short frame, however long the page took to build.
  static const _firstStep = 1 / 120;

  /// The longest step after it: two frames at 60 a second.
  static const _longestStep = 1 / 30;

  /// The longest the first frame is waited for, and all that later frames may add to it.
  static const _longestStart = 0.25, _longestLater = 0.15;

  double _seen = 0;
  double _gone = 0;
  double _spare = _longestLater;

  double _since(double time) {
    final step = time - _seen;
    if (step <= 0) return _gone;
    final double held;
    if (_seen == 0) {
      held = (step - _firstStep).clamp(0.0, _longestStart);
    } else {
      held = (step - _longestStep).clamp(0.0, _spare);
      _spare -= held;
    }
    _seen = time;
    return _gone += step - held;
  }

  @override
  double x(double time) {
    final t = math.min(1.0, _since(time) / seconds);
    return _back ? 1 - t : t;
  }

  @override
  double dx(double time) => isDone(time) ? 0 : (_back ? -1 : 1) / seconds;

  @override
  bool isDone(double time) => _since(time) >= seconds;
}
