import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../../domain/amount.dart';
import '../../domain/workout.dart';
import '../../look/look.dart';
import '../../motion/player_stage.dart';
import '../../motion/trip_stage.dart';
import '../../state/player_controller.dart';
import '../trip_layer.dart';

/// The weight plate that stands for the playing exercise: it leans back in depth, its face turns
/// while you work, and it turns over to the next exercise. Each side shows the exercise the plate
/// turned to there.
class Plate extends StatelessWidget {
  final double size;

  const Plate({super.key, required this.size});

  @override
  Widget build(BuildContext context) {
    final stage = context.read<PlayerStage>();
    final player = context.read<PlayerController>();
    final look = Look.of(context);
    // Watched: an exercise given one more set says so on the plate.
    final workout = context.select<PlayerController, Workout>(
      (player) => player.session.workout,
    );
    final trip = context.read<TripStage>();
    // The cover flying in lands showing the plate's face, and flies back from it.
    trip.plateShows = () {
      final side = ((stage.node('plate').pose['rotateY'] ?? 0) / 180).round();
      return player.session.exercise(
        player.faces[side.clamp(0, player.faces.length - 1)],
      );
    };
    trip.plateTurn = () => stage.node('plate spin').pose['rotate'] ?? 0;
    return TripHidden(
      trip: trip,
      boxKey: trip.playerPlate,
      child: SizedBox.square(
        dimension: size,
        child: Perspective(
          distance: 900,
          child: Moved(
            node: stage.node('plate'),
            builder: (context, pose, _) {
              final side = ((pose['rotateY'] ?? 0) / 180).round();
              final faces = player.faces;
              final id = faces[side.clamp(0, faces.length - 1)];
              final face = Stack(
                fit: StackFit.expand,
                children: [
                  Moved(
                    node: stage.node('plate spin'),
                    child: CustomPaint(
                      painter: PlatePainter(
                        look: look,
                        workout: workout,
                        exercise: workout.exercise(id),
                      ),
                    ),
                  ),
                  // The light falls on the plate from above, whichever way its face has turned.
                  IgnorePointer(child: CustomPaint(painter: PlateSheen(look))),
                ],
              );
              // Seen from behind, a side would read mirrored: turn it back.
              return side.isOdd
                  ? Transform.flip(flipX: true, child: face)
                  : face;
            },
          ),
        ),
      ),
    );
  }
}

/// A plate's face: its rim, its face in the workout's colour, the grooves, the hub, and the
/// workout's name and the exercise's sets and reps round the hub.
class PlatePainter extends CustomPainter {
  final Look look;
  final Workout workout;
  final Exercise exercise;

  PlatePainter({
    required this.look,
    required this.workout,
    required this.exercise,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(c, r, Paint()..color = look.plateRim);
    canvas.drawCircle(
      c,
      r * 0.9,
      Paint()..color = plateFaceOf(look, workout.cover),
    );
    final grooves = Paint()
      ..color = look.plateGrooves
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, r * 0.012);
    for (final share in [0.82, 0.76, 0.42, 0.37]) {
      canvas.drawCircle(c, r * share, grooves);
    }
    // The hub: a raised collar round the hole the bar goes through.
    canvas.drawCircle(c, r * 0.24, Paint()..color = look.plateRim);
    canvas.drawCircle(c, r * 0.1, Paint()..color = look.page);

    final ink = look.plateTinted ? look.onAccent : look.plateLabel;
    _label(
      canvas,
      look.loud(workout.title),
      c.translate(0, -r * 0.59),
      r * 0.15,
      ink,
    );
    _label(
      canvas,
      '${exercise.sets} × ${countText(exercise.goal, timed: exercise.timed)}',
      c.translate(0, r * 0.59),
      r * 0.13,
      ink,
    );
    // A notch at the top, so the turn can be seen even on a plain face.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: c.translate(0, -r * 0.95),
          width: r * 0.05,
          height: r * 0.08,
        ),
        Radius.circular(r * 0.02),
      ),
      Paint()..color = look.accent,
    );
  }

  void _label(Canvas canvas, String text, Offset at, double size, Color ink) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: look.display.copyWith(fontSize: size, color: ink),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    painter.paint(canvas, at - Offset(painter.width / 2, painter.height / 2));
  }

  @override
  bool shouldRepaint(PlatePainter old) =>
      old.look != look || old.workout != workout || old.exercise != exercise;
}

/// The colour of a plate's face in [look], for a workout whose cover is [cover].
Color plateFaceOf(Look look, int cover) =>
    look.plateTinted ? Color(cover) : look.plateFace;

/// The plate in small, [size] across, as the queue shows it beside the exercise playing: the
/// rim, the face, the hub, and a mark near the edge so its turn shows. It mirrors [spin], the big
/// plate's face, so it turns just as that one does without a node of its own.
class MiniPlate extends StatelessWidget {
  final Look look;
  final int cover;
  final GerakNode spin;
  final double size;

  const MiniPlate({
    super.key,
    required this.look,
    required this.cover,
    required this.spin,
    this.size = 40,
  });

  @override
  Widget build(BuildContext context) => Moved.mirror(
    node: spin,
    child: CustomPaint(
      size: Size.square(size),
      painter: _MiniPlatePainter(look, plateFaceOf(look, cover)),
    ),
  );
}

class _MiniPlatePainter extends CustomPainter {
  final Look look;
  final Color face;

  _MiniPlatePainter(this.look, this.face);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    // The rim, a tenth of the plate wide, round the face.
    final rim = r * 0.2;
    canvas.drawCircle(c, r, Paint()..color = look.plateRim);
    canvas.drawCircle(c, r - rim, Paint()..color = face);
    canvas.drawCircle(c, r * 0.25, Paint()..color = look.plateRim);
    canvas.drawCircle(
      c.translate(0, -(r - rim - r * 0.1) * 0.72),
      r * 0.1,
      Paint()..color = look.accent,
    );
  }

  @override
  bool shouldRepaint(_MiniPlatePainter old) =>
      old.look != look || old.face != face;
}

class PlateSheen extends CustomPainter {
  final Look look;

  PlateSheen(this.look);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.6),
          radius: 0.9,
          colors: const [Color(0x2EFFFFFF), Color(0x00FFFFFF)],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
  }

  @override
  bool shouldRepaint(PlateSheen old) => old.look != look;
}
