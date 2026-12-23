import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// A route that starts to open once its page is up. Building a whole page takes longer than a
/// frame on a phone, and Flutter counts that time as part of the opening: the cover would set off
/// in one slow frame and jump on the next. Here the page is built while all stands still, and the
/// motion runs evenly from the frame after it.
mixin StartsOnceBuilt<T> on TransitionRoute<T> {
  /// Whether the route opens this way; false leaves its opening to Flutter.
  bool get waitsForPage => true;

  @override
  Simulation? createSimulation({required bool forward}) =>
      forward && waitsForPage
      ? OpenOnceBuilt(transitionDuration.inMicroseconds / 1e6)
      : super.createSimulation(forward: forward);
}

/// Goes evenly from 0 to 1 in [seconds], counted from the first frame after the one it starts in.
final class OpenOnceBuilt extends Simulation {
  final double seconds;

  OpenOnceBuilt(this.seconds);

  /// How far the first step goes, a short frame, however long the page took to build.
  static const _firstStep = 1 / 120;

  /// The longest a page is waited for: past this, the opening catches up.
  static const _longest = 0.15;

  double? _waited;

  double _since(double time) {
    if (time <= 0) return 0;
    final waited = _waited ??= (time - _firstStep).clamp(0.0, _longest);
    return math.max(0, time - waited);
  }

  @override
  double x(double time) => (_since(time) / seconds).clamp(0.0, 1.0);

  @override
  double dx(double time) => isDone(time) ? 0 : 1 / seconds;

  @override
  bool isDone(double time) => _since(time) >= seconds;
}
