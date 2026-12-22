import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../domain/workout.dart';
import '../look/look.dart';
import '../features/moko/motion/moko_motion.dart';
import '../motion/trip_motion.dart';
import '../motion/trip_stage.dart';
import '../features/moko/ui/moko_view.dart';
import 'parts/plate.dart';

/// The layer over every page where the trip's flyers go: the workout's cover on its way to the
/// plate, and Moko hopping across, over both pages while they change. Nothing here takes a touch.
class TripLayer extends StatelessWidget {
  final TripStage trip;

  /// The pages: the app's navigator.
  final Widget child;

  const TripLayer({super.key, required this.trip, required this.child});

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      child,
      IgnorePointer(
        child: ValueListenableBuilder<Trip?>(
          valueListenable: trip.trip,
          builder: (context, on, _) {
            if (on == null) return const SizedBox.shrink();
            return Stack(
              children: [
                Positioned(
                  left: 0,
                  top: 0,
                  width: flyerBase,
                  height: flyerBase,
                  child: Moved(
                    node: on.coverNode,
                    builder: (context, pose, _) => CustomPaint(
                      painter: _FlyingCover(
                        picture: trip.covers?.pictureOf(on.cover),
                        round: pose['round'] ?? 0,
                        plate: pose['plate'] ?? 0,
                        face: on.fresh ? pose['face'] ?? 0 : 0,
                        look: Look.of(context),
                        workout: on.workout,
                        exercise: on.kind == TripKind.play
                            ? _plateFace(on.workout)
                            : null,
                      ),
                    ),
                  ),
                ),
                if (on.kind == TripKind.play && trip.moko)
                  Positioned(
                    left: 0,
                    top: 0,
                    width: mokoWidth,
                    height: mokoHeight,
                    child: Moved(
                      node: on.mokoNode,
                      alignment: Alignment.bottomCenter,
                      child: const MokoView(),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    ],
  );

  /// The exercise the plate shows, or the workout's first while Now playing is not up yet.
  Exercise _plateFace(Workout workout) {
    final shown = trip.plateShows?.call();
    // The last workout's plate may still say, until the new one's is up.
    return shown != null && workout.exercises.any((e) => e.id == shown.id)
        ? shown
        : workout.exercises.first;
  }
}

/// The cover in flight: its picture, its corners rounding into a disc, and the plate's face
/// coming up over it as it nears the plate.
class _FlyingCover extends CustomPainter {
  final CoverPicture? picture;
  final double round;
  final double plate;
  final double face;
  final Look look;
  final Workout workout;
  final Exercise? exercise;

  _FlyingCover({
    required this.picture,
    required this.round,
    required this.plate,
    this.face = 0,
    required this.look,
    required this.workout,
    required this.exercise,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    final corner = Radius.circular(
      math.max(10.0, round * size.shortestSide / 2),
    );
    canvas
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(box, corner));
    if (picture case final picture?) {
      final r = picture.ratio;
      final from = Rect.fromLTWH(
        picture.bleed * r,
        picture.bleed * r,
        picture.size * r,
        picture.size * r,
      );
      canvas.drawImageRect(
        picture.image,
        from,
        box,
        Paint()..filterQuality = FilterQuality.medium,
      );
    } else {
      canvas.drawRect(box, Paint()..color = Color(workout.cover));
    }
    if (face > 0) {
      canvas.drawRect(
        box,
        Paint()
          ..color = Color(workout.cover)
              .withValues(alpha: face.clamp(0.0, 1.0)),
      );
    }
    final exercise = this.exercise;
    if (plate > 0 && exercise != null) {
      canvas.saveLayer(
        box,
        Paint()..color = Color.fromRGBO(0, 0, 0, plate.clamp(0.0, 1.0)),
      );
      PlatePainter(
        look: look,
        workout: workout,
        exercise: exercise,
      ).paint(canvas, size);
      PlateSheen(look).paint(canvas, size);
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FlyingCover old) => true;
}

/// Hides [child] while a trip is on, keeping its place, so the trip's flyer stands in for it;
/// [boxKey] marks its box, where the flyer leaves from or lands.
class TripHidden extends StatelessWidget {
  final TripStage trip;
  final GlobalKey boxKey;
  final Widget child;

  const TripHidden({
    super.key,
    required this.trip,
    required this.boxKey,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Trip?>(
    valueListenable: trip.trip,
    child: KeyedSubtree(key: boxKey, child: child),
    builder: (context, on, child) => Visibility(
      visible: on == null,
      maintainSize: true,
      maintainState: true,
      maintainAnimation: true,
      child: child!,
    ),
  );
}
