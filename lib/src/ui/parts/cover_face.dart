import 'package:flutter/widgets.dart';

import '../../domain/workout.dart';
import '../../look/look.dart';

/// A workout's album cover: its colour, the big title at the bottom, how many exercises and sets
/// it has, and the faint grooves of a plate across it. The look sets the type and the corners.
class CoverFace extends StatelessWidget {
  final Workout workout;
  final double size;

  const CoverFace({super.key, required this.workout, required this.size});

  /// Dark or light ink, whichever reads on [cover].
  static Color inkOn(Color cover) => cover.computeLuminance() > 0.45
      ? const Color(0xFF111111)
      : const Color(0xFFF7F4EE);

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final cover = Color(workout.cover);
    final ink = inkOn(cover);
    final sets = workout.exercises.fold(0, (sum, e) => sum + e.sets);
    final pad = size * 0.075;
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: cover,
          borderRadius: BorderRadius.circular(look.radius),
          boxShadow: const [
            BoxShadow(
              color: Color(0x55000000),
              blurRadius: 14,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(look.radius),
          child: Stack(
            children: [
              Positioned(
                right: -size * 0.32,
                top: -size * 0.32,
                child: CustomPaint(
                  size: Size.square(size * 0.95),
                  painter: _Grooves(ink.withValues(alpha: 0.13)),
                ),
              ),
              Padding(
                padding: EdgeInsets.all(pad),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          look.loud('Playlift'),
                          style: look.body.copyWith(
                            color: ink.withValues(alpha: 0.7),
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.4,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          workout.exercises.length.toString().padLeft(2, '0'),
                          style: look.display.copyWith(
                            color: ink,
                            fontSize: size * 0.09,
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Text(
                      look.loud(workout.title),
                      maxLines: 2,
                      style: look.display.copyWith(
                        color: ink,
                        fontSize: size * 0.2,
                        height: 0.95,
                      ),
                    ),
                    SizedBox(height: size * 0.03),
                    Text(
                      look.loud(
                        '${workout.exercises.length} exercises · $sets sets',
                      ),
                      style: look.body.copyWith(
                        color: ink.withValues(alpha: 0.75),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A plate's grooves: rings round its middle.
class _Grooves extends CustomPainter {
  final Color color;

  const _Grooves(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final middle = size.center(Offset.zero);
    for (
      var r = size.width * 0.12;
      r < size.width / 2;
      r += size.width * 0.05
    ) {
      canvas.drawCircle(middle, r, paint);
    }
    canvas.drawCircle(
      middle,
      size.width * 0.07,
      paint..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(_Grooves old) => old.color != color;
}
