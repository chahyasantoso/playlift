import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../domain/workout.dart';
import '../look/look.dart';
import '../motion/grow_motion.dart';
import '../motion/trip_motion.dart';
import '../motion/trip_stage.dart';

/// Now playing's route, for [workout], whose cover on the Library's drum is [cover]. It draws no
/// transition of its own: its animation is the value the [TripStage] moves everything by, the
/// Library fading, the cover flying onto the plate, Moko hopping across and the page rising.
///
/// A finger drags it back by hand ([HandSwipe]): a swipe from the screen's left edge, or on a
/// phone that keeps that edge for its own back gesture, as Android's gesture navigation does, that
/// gesture ([BackGesture]). The trip plays back as far as the finger goes.
class PlayRoute extends GerakPageRoute<void> with HandSwipe<void> {
  /// The workout as the Library's cover shows it, which the trip flies.
  Workout workout;
  final int cover;
  final TripStage trip;

  /// Whether the page grows out of the mini player, or now shrinks back into it, in place of the
  /// cover flying: it was opened from there, and the workout is still in progress.
  final bool Function() fromMini;

  /// Builds the page itself, Now playing with what it needs.
  final WidgetBuilder builder;

  PlayRoute({
    required this.workout,
    required this.cover,
    required this.trip,
    this.fromMini = _never,
    required this.builder,
  }) : super(
         settings: RouteSettings(name: '/play/${workout.id}'),
         opaque: true,
       );

  static bool _never() => false;

  /// The trip starts, there or back: growing from the mini player, or the cover's flight.
  void setOff() {
    if (fromMini() && trip.beginGrow(cover, workout)) return;
    trip.begin(cover, workout);
  }

  bool get _grows => !trip.reduced && fromMini();

  // Reduced motion only cross-fades, as short as the phone asks for.
  @override
  bool get waitsForPage => !trip.reduced;

  @override
  Duration get transitionDuration =>
      Duration(milliseconds: _ms(growOpenMs, tripOpenMs));

  @override
  Duration get reverseTransitionDuration =>
      Duration(milliseconds: _ms(growCloseMs, tripCloseMs));

  int _ms(double grow, double fly) =>
      (trip.reduced
              ? tripCalmMs
              : _grows
              ? grow
              : fly)
          .round();

  // The navigator never calls this while it lays the page out offstage: the trip keeps the last
  // real value.
  @override
  void onRoute(double t) {
    // A drag back by hand, or a close, starts the trip back from the plate.
    if (t < 1 && t > 0) setOff();
    trip.routeTo(t);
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
  ) {
    final Size(:width, :height) = MediaQuery.sizeOf(context);
    trip.screen = (width: width, height: height);
    final look = Look.of(context);
    return Moved(
      node: trip.node('player page'),
      // The clip and the veil's colour are all that differ between the two ways: the page under
      // them stays the same, and keeps its state.
      child: ValueListenableBuilder<Trip?>(
        valueListenable: trip.trip,
        child: child,
        builder: (context, on, child) {
          final growing = on?.kind == TripKind.grow;
          return MorphBox(
            node: trip.node('player box'),
            alignment: Alignment.topCenter,
            clipBehavior: growing ? Clip.antiAlias : Clip.none,
            child: PageVeil(
              node: trip.node('player veil'),
              color: growing ? look.surface : look.page,
              child: child!,
            ),
          );
        },
      ),
    );
  }
}
