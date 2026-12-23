import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../domain/workout.dart';
import '../look/look.dart';
import '../features/moko/motion/moko_motion.dart';
import '../motion/trip_motion.dart';
import '../motion/trip_stage.dart';
import '../perf/flight_log.dart';
import '../features/moko/ui/moko_view.dart';
import 'parts/plate.dart';

/// The layer over every page where the trip's flyers go: the workout's cover on its way to the
/// plate, and Moko hopping across, over both pages while they change. Nothing here takes a touch.
class TripLayer extends StatefulWidget {
  final TripStage trip;

  /// The pages: the app's navigator.
  final Widget child;

  const TripLayer({super.key, required this.trip, required this.child});

  @override
  State<TripLayer> createState() => _TripLayerState();
}

class _TripLayerState extends State<TripLayer> {
  final _PlateFace _face = _PlateFace();

  TripStage get trip => widget.trip;

  @override
  void initState() {
    super.initState();
    trip.trip.addListener(_tripChanged);
  }

  // The plate's picture is only for the trip that is on.
  void _tripChanged() {
    if (trip.trip.value == null) _face.dispose();
  }

  @override
  void didUpdateWidget(TripLayer old) {
    super.didUpdateWidget(old);
    if (old.trip == trip) return;
    old.trip.trip.removeListener(_tripChanged);
    trip.trip.addListener(_tripChanged);
  }

  @override
  void dispose() {
    trip.trip.removeListener(_tripChanged);
    _face.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      widget.child,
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
                        plateFace: _face,
                        ratio: MediaQuery.devicePixelRatioOf(context),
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

/// The plate's face over a cover in flight, as one picture taken when the trip starts: on the way
/// it only fades in, so its words, grooves and shine are not drawn again on every frame, each time
/// at another size.
class _PlateFace {
  /// Pixels to each of the screen's own, at the flyer's [flyerBase]: enough for the largest plate.
  static const _sharp = 3.6;

  (Look, Workout, Exercise, Size, double)? _taken;
  ui.Image? _image;

  /// The face at [size], for a screen of [ratio] pixels to each logical one.
  ui.Image of(
    Look look,
    Workout workout,
    Exercise exercise,
    Size size,
    double ratio,
  ) {
    final wanted = (look, workout, exercise, size, ratio);
    final kept = _image;
    if (kept != null && _taken == wanted) return kept;
    FlightLog.mark('plate picture');
    kept?.dispose();
    final scale = _sharp * ratio;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(scale);
    PlatePainter(
      look: look,
      workout: workout,
      exercise: exercise,
    ).paint(canvas, size);
    PlateSheen(look).paint(canvas, size);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(
      (size.width * scale).ceil(),
      (size.height * scale).ceil(),
    );
    picture.dispose();
    _taken = wanted;
    return _image = image;
  }

  void dispose() {
    _image?.dispose();
    _image = null;
    _taken = null;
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
  final _PlateFace plateFace;

  /// The screen's pixels to each logical one.
  final double ratio;

  _FlyingCover({
    required this.picture,
    required this.round,
    required this.plate,
    this.face = 0,
    required this.look,
    required this.workout,
    required this.exercise,
    required this.plateFace,
    required this.ratio,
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
    if (exercise != null) {
      // Taken from the first frame on, while the cover has hardly set off.
      final image = plateFace.of(look, workout, exercise, size, ratio);
      if (plate > 0) {
        canvas.drawImageRect(
          image,
          Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
          box,
          Paint()
            ..filterQuality = FilterQuality.medium
            ..color = Color.fromRGBO(0, 0, 0, plate.clamp(0.0, 1.0)),
        );
      }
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
