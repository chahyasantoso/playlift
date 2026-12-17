import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../domain/workout.dart';
import '../motion/trip_motion.dart';
import '../motion/trip_stage.dart';
import 'page_swipe.dart';

/// Now playing's route, for [workout], whose cover on the Library's drum is [cover]. It draws no
/// transition of its own: its animation is the value the [TripStage] moves everything by, the
/// Library sinking back, the cover flying onto the plate, Moko hopping across and the page rising.
///
/// A finger drags it back by hand ([HandSwipe]): a swipe from the screen's left edge, or on a
/// phone that keeps that edge for its own back gesture, as Android's gesture navigation does, that
/// gesture ([BackGesture]). The trip plays back as far as the finger goes.
class PlayRoute extends PageRoute<void> with HandSwipe<void> {
  final Workout workout;
  final int cover;
  final TripStage trip;

  /// Builds the page itself, Now playing with what it needs.
  final WidgetBuilder builder;

  PlayRoute({
    required this.workout,
    required this.cover,
    required this.trip,
    required this.builder,
  }) : super(settings: RouteSettings(name: '/play/${workout.id}'));

  @override
  bool get opaque => true;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration =>
      Duration(milliseconds: (trip.reduced ? tripCalmMs : tripOpenMs).round());

  @override
  Duration get reverseTransitionDuration =>
      Duration(milliseconds: (trip.reduced ? tripCalmMs : tripCloseMs).round());

  @override
  void install() {
    super.install();
    animation!
      ..addListener(_moved)
      ..addStatusListener(_status);
  }

  // While offstage, the navigator lays the new page out with the animation at 1 for a frame: not
  // where the page is, so the trip keeps the last real value.
  void _moved() {
    if (offstage) return;
    final p = animation!.value;
    trip.routeTo(p);
    // A drag back by hand, or a close, starts the trip back from the plate.
    if (p < 1 && p > 0) trip.begin(cover, workout);
  }

  void _status(AnimationStatus status) {
    if (status == AnimationStatus.completed ||
        status == AnimationStatus.dismissed) {
      trip.end();
    }
  }

  @override
  void dispose() {
    animation
      ?..removeListener(_moved)
      ..removeStatusListener(_status);
    super.dispose();
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => BackGesture(
    route: this,
    child: Stack(
      children: [
        Positioned.fill(child: builder(context)),
        EdgeSwipe(route: this, stripKey: const ValueKey<String>('edge swipe')),
      ],
    ),
  );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => Moved(node: trip.node('player page'), child: child);
}
