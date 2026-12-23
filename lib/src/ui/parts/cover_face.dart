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
                        Flexible(
                          child: Text(
                            look.loud('Playlift'),
                            maxLines: 1,
                            overflow: TextOverflow.clip,
                            softWrap: false,
                            style: look.body.copyWith(
                              color: ink.withValues(alpha: 0.7),
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.4,
                            ),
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
                    // A long name keeps to two lines, breaking between words, and shrinks to fit.
                    Expanded(
                      child: Align(
                        alignment: Alignment.bottomLeft,
                        child: _Title(
                          look.loud(workout.title),
                          style: look.display.copyWith(
                            color: ink,
                            fontSize: size * 0.2,
                            height: 0.95,
                          ),
                        ),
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

/// A cover's title in at most two lines, each word whole: at its own size when it fits, or as
/// much smaller as it takes for its longest word to fit a line and the whole to fit the room.
class _Title extends StatelessWidget {
  final String text;
  final TextStyle style;

  const _Title(this.text, {required this.style});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scaler = MediaQuery.textScalerOf(context);
      final full = style.fontSize ?? 14;
      var size = full;
      for (var i = 0; i < 12; i++) {
        if (_fits(style.copyWith(fontSize: size), scaler, box)) break;
        size = full * (0.92 - i * 0.06).clamp(0.3, 1.0);
      }
      return Text(
        text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: style.copyWith(fontSize: size),
      );
    },
  );

  bool _fits(TextStyle style, TextScaler scaler, BoxConstraints box) {
    for (final word in text.split(' ')) {
      final one = TextPainter(
        text: TextSpan(text: word, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final wide = one.width > box.maxWidth;
      one.dispose();
      if (wide) return false;
    }
    final all = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 2,
    )..layout(maxWidth: box.maxWidth);
    final fits = !all.didExceedMaxLines && all.height <= box.maxHeight;
    all.dispose();
    return fits;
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

/// The blank album at the end of the drum: an empty sleeve with a big plus, which makes a new
/// workout.
class BlankFace extends StatelessWidget {
  final double size;

  const BlankFace({super.key, required this.size});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: SleevePainter(look.dim, look.surface, look.radius),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: size * 0.3,
              height: size * 0.3,
              decoration: BoxDecoration(
                color: look.accent,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(
                '+',
                style: look.display.copyWith(
                  color: look.onAccent,
                  fontSize: size * 0.2,
                  height: 1,
                ),
              ),
            ),
            SizedBox(height: size * 0.07),
            Text(
              look.loud('New workout'),
              style: look.display.copyWith(
                color: look.ink,
                fontSize: size * 0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// An empty sleeve: a box filled faintly, with a dashed edge, or a solid one once it is no longer
/// empty ([dashed] false). The Library's blank album and Add's blank track are both this.
class SleevePainter extends CustomPainter {
  final Color edge;
  final Color fill;
  final double radius;
  final bool dashed;

  const SleevePainter(this.edge, this.fill, this.radius, {this.dashed = true});

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(1),
      Radius.circular(radius),
    );
    canvas.drawRRect(box, Paint()..color = fill);
    final dash = Paint()
      ..color = edge
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    if (!dashed) {
      canvas.drawRRect(box, dash);
      return;
    }
    for (final metric in (Path()..addRRect(box)).computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 14) {
        canvas.drawPath(metric.extractPath(d, d + 8), dash);
      }
    }
  }

  @override
  bool shouldRepaint(SleevePainter old) =>
      old.edge != edge ||
      old.fill != fill ||
      old.radius != radius ||
      old.dashed != dashed;
}
