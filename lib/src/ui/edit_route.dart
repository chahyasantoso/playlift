import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../domain/workout.dart';
import '../motion/trip_motion.dart';
import '../motion/trip_stage.dart';
import 'page_swipe.dart';

/// The editor's route. Like Now playing's, it draws no transition of its own: its animation moves
/// the [TripStage], the Library sinking back and the cover flying from the drum onto the editor's
/// cover, flipping over on the way.
///
/// [cover] and [workout] are the drum's cover the flight leaves from and the workout it shows. A
/// new workout leaves from the blank sleeve ([fresh]); once it is saved, it flies home as its own
/// new cover, so the route takes the new one ([landOn]) before it closes.
class EditRoute extends PageRoute<void> with HandSwipe<void> {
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
  }) : super(settings: RouteSettings(name: '/edit/${workout.id}'));

  /// The saved [workout] flies home as cover [cover].
  void landOn(int cover, Workout workout) {
    this.cover = cover;
    this.workout = workout;
    fresh = false;
  }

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
      Duration(milliseconds: (trip.reduced ? tripCalmMs : editOpenMs).round());

  @override
  Duration get reverseTransitionDuration =>
      Duration(milliseconds: (trip.reduced ? tripCalmMs : editCloseMs).round());

  @override
  void install() {
    super.install();
    animation!
      ..addListener(_moved)
      ..addStatusListener(_status);
  }

  void _moved() {
    if (offstage) return;
    final p = animation!.value;
    trip.routeTo(p);
    if (p < 1 && p > 0) trip.beginEdit(cover, workout, fresh: fresh);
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
  ) => builder(context);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => Moved(node: trip.node('editor page'), child: child);
}
