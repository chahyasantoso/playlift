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

/// A weight plate, seen flat: a rim that carries the workout's name and the exercise's sets and
/// reps, three grips to carry it by, and a pale collar round the hole for the bar. The grips and
/// the hole are cut right through, so what is behind the plate shows in them.
///
/// It is drawn flat on purpose. A lit spot and a shaded side make a ball of a round shape, and a
/// ball with a dark middle is an eye.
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
    final face = plateFaceOf(look, workout.cover);
    canvas
      ..save()
      ..translate(c.dx, c.dy);
    paintPlateBody(canvas, r, face);
    final ink = plateInkOn(face);
    _onRim(canvas, look.loud(workout.title), r, r * 0.17, ink, top: true);
    _onRim(
      canvas,
      '${exercise.sets} × ${countText(exercise.goal, timed: exercise.timed)}',
      r,
      r * 0.17,
      ink,
      top: false,
    );
    canvas.restore();
  }

  /// Sets [text] along the middle of the rim, over the top or, still the right way up, under the
  /// bottom.
  void _onRim(
    Canvas canvas,
    String text,
    double r,
    double size,
    Color ink, {
    required bool top,
  }) {
    final style = look.display.copyWith(
      fontSize: size,
      color: ink,
      letterSpacing: 0,
    );
    final letters = [
      for (final letter in text.characters)
        TextPainter(
          text: TextSpan(text: letter, style: style),
          textDirection: TextDirection.ltr,
        )..layout(),
    ];
    final along = r * (1 + _rimInner) / 2;
    final gap = size * 0.07;
    final length = letters.fold(
      -gap,
      (sum, letter) => sum + letter.width + gap,
    );
    // A long name closes up rather than run round to the other one.
    final squeeze = math.min(1.0, along * _longest / length);
    var at = -length / 2;
    for (final letter in letters) {
      final angle = (at + letter.width / 2) * squeeze / along;
      canvas
        ..save()
        ..rotate(top ? angle : -angle)
        ..translate(0, top ? -along : along)
        ..scale(squeeze, 1);
      letter.paint(canvas, Offset(-letter.width / 2, -letter.height / 2));
      canvas.restore();
      at += letter.width + gap;
      letter.dispose();
    }
  }

  @override
  bool shouldRepaint(PlatePainter old) =>
      old.look != look || old.workout != workout || old.exercise != exercise;
}

/// Where the rim ends, the grips run and the collar and the hole are, in shares of the radius.
const _rimInner = 0.7;
const _gripRadius = 0.485;
const _gripWide = 0.17;
const _collar = 0.25;
const _hole = 0.115;

/// How far round the rim one text may run, in radians.
const _longest = 2.5;

/// Draws a plate of radius [r] in [face], without its lettering, round the canvas's origin.
void paintPlateBody(Canvas canvas, double r, Color face) {
  final fill = Paint()..isAntiAlias = true;
  void ring(double share, Path cuts, Color color) => canvas.drawPath(
    Path()
      // What lies inside two outlines is left out: the cuts.
      ..fillType = PathFillType.evenOdd
      ..addOval(Rect.fromCircle(center: Offset.zero, radius: r * share))
      ..addPath(cuts, Offset.zero),
    fill..color = color,
  );
  Path hole(double share) =>
      Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: r * share));
  final shade = plateShadeOf(face);
  ring(1, hole(_rimInner), shade);
  ring(0.965, hole(_rimInner), face);
  // A hair wider than its place, so no gap shows at the seams.
  ring(_rimInner + 0.005, _grips(r)..addPath(hole(_hole), Offset.zero), shade);
  ring(_collar, hole(_hole), _collarColor);
}

/// The three grips.
Path _grips(double r) {
  const half = 0.5;
  final arc = Rect.fromCircle(center: Offset.zero, radius: r * _gripRadius);
  final outer = arc.inflate(r * _gripWide / 2);
  final inner = arc.deflate(r * _gripWide / 2);
  final end = Radius.circular(r * _gripWide / 2);
  Offset on(Rect ring, double angle) =>
      Offset(math.cos(angle), math.sin(angle)) * (ring.width / 2);
  final grips = Path();
  for (var i = 0; i < 3; i++) {
    final from = math.pi / 2 + i * 2 * math.pi / 3 - half;
    final to = from + half * 2;
    final start = on(outer, from);
    grips
      ..moveTo(start.dx, start.dy)
      ..arcTo(outer, from, half * 2, false)
      ..arcToPoint(on(inner, to), radius: end)
      ..arcTo(inner, to, -half * 2, false)
      ..arcToPoint(start, radius: end)
      ..close();
  }
  return grips;
}

const _collarColor = Color(0xFFFFF4DF);

/// The darker tone of a plate in [face]: its edge, and the web inside its rim.
Color plateShadeOf(Color face) =>
    Color.lerp(face, const Color(0xFF3A0A29), 0.34)!;

/// The lettering on a plate in [face].
Color plateInkOn(Color face) => face.computeLuminance() > 0.22
    ? const Color(0xFF2B0A1F)
    : const Color(0xFFFFF4DF);

/// The colour of a plate's face in [look], for a workout whose cover is [cover].
Color plateFaceOf(Look look, int cover) =>
    look.plateTinted ? Color(cover) : look.plateFace;

/// The plate in small, [size] across, as the queue shows it beside the exercise playing: the same
/// plate without its lettering. It mirrors [spin], the big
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
    canvas
      ..save()
      ..translate(c.dx, c.dy);
    paintPlateBody(canvas, size.shortestSide / 2, face);
    canvas.restore();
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
