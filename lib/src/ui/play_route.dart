import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../domain/workout.dart';
import '../motion/trip_motion.dart';
import '../motion/trip_stage.dart';
import 'page_veil.dart';
import 'steady_route.dart';

/// Now playing's route, for [workout], whose cover on the Library's drum is [cover]. It draws no
/// transition of its own: its animation is the value the [TripStage] moves everything by, the
/// Library sinking back, the cover flying onto the plate, Moko hopping across and the page rising.
///
/// A finger drags it back by hand ([HandSwipe]): a swipe from the screen's left edge, or on a
/// phone that keeps that edge for its own back gesture, as Android's gesture navigation does, that
/// gesture ([BackGesture]). The trip plays back as far as the finger goes.
class PlayRoute extends GerakPageRoute<void>
    with HandSwipe<void>, SteadyRoute<void> {
  /// The workout as the Library's cover shows it, which the trip flies.
  Workout workout;
  final int cover;
  final TripStage trip;

  /// Builds the page itself, Now playing with what it needs.
  final WidgetBuilder builder;

  PlayRoute({
    required this.workout,
    required this.cover,
    required this.trip,
    required this.builder,
  }) : super(
         settings: RouteSettings(name: '/play/${workout.id}'),
         opaque: true,
       );

  // Reduced motion only cross-fades, as short as the phone asks for.
  @override
  bool get steady => !trip.reduced;

  @override
  Duration get transitionDuration =>
      Duration(milliseconds: (trip.reduced ? tripCalmMs : tripOpenMs).round());

  @override
  Duration get reverseTransitionDuration =>
      Duration(milliseconds: (trip.reduced ? tripCalmMs : tripCloseMs).round());

  // The navigator never calls this while it lays the page out offstage: the trip keeps the last
  // real value.
  @override
  void onRoute(double t) {
    trip.routeTo(t);
    // A drag back by hand, or a close, starts the trip back from the plate.
    if (t < 1 && t > 0) trip.begin(cover, workout);
  }

  // The page has landed (opened, or sprung back from a short drag): the flyers go.
  @override
  void onShown() => trip.end();

  @override
  void onGone() => trip.end();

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
  ) => PageVeil(node: trip.node('player page'), child: child);
}
