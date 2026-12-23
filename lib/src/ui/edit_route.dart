import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../domain/workout.dart';
import '../motion/trip_motion.dart';
import '../motion/trip_stage.dart';
import 'page_veil.dart';
import 'steady_route.dart';

/// The editor's route. Like Now playing's, it draws no transition of its own: its animation moves
/// the [TripStage], the Library sinking back and the cover flying from the drum onto the editor's
/// cover, flipping over on the way.
///
/// [cover] and [workout] are the drum's cover the flight leaves from and the workout it shows. A
/// new workout leaves from the blank sleeve ([fresh]); once it is saved, it flies home as its own
/// new cover, so the route takes the new one ([landOn]) before it closes.
class EditRoute extends GerakPageRoute<void>
    with HandSwipe<void>, SteadyRoute<void> {
  final TripStage trip;
  int cover;
  Workout workout;
  bool fresh;

  /// Builds the page itself, the editor with what it needs.
  final WidgetBuilder builder;

  EditRoute({
    required this.cover,
    required this.workout,
    required this.trip,
    required this.builder,
    this.fresh = false,
  }) : super(
         settings: RouteSettings(name: '/edit/${workout.id}'),
         opaque: true,
       );

  /// The saved [workout] flies home as cover [cover].
  void landOn(int cover, Workout workout) {
    this.cover = cover;
    this.workout = workout;
    fresh = false;
  }

  // Reduced motion only cross-fades, as short as the phone asks for.
  @override
  bool get steady => !trip.reduced;

  @override
  Duration get transitionDuration =>
      Duration(milliseconds: (trip.reduced ? tripCalmMs : editOpenMs).round());

  @override
  Duration get reverseTransitionDuration =>
      Duration(milliseconds: (trip.reduced ? tripCalmMs : editCloseMs).round());

  @override
  void onRoute(double t) {
    trip.routeTo(t);
    if (t < 1 && t > 0) trip.beginEdit(cover, workout, fresh: fresh);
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
  ) => builder(context);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => PageVeil(node: trip.node('editor page'), child: child);
}
