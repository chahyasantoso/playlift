import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:gerak/moves.dart';

/// Pictures of scattered dots, made once at the start and tinted as they are drawn. They give flat
/// shapes a printed, lit look for the price of one image each.
final class Grain {
  static const _shadeSize = 320;
  static const _filmSize = 192;

  /// Dots that thicken toward the bottom, for a slab lit from above.
  final ui.Image below;

  /// Dots that thicken away from the upper left, for a ball lit from there.
  final ui.Image round;

  /// Dots gathered at the upper left, for the lit spot on a ball.
  final ui.Image glow;

  /// Even, faint dots to lay over everything; it tiles.
  final ui.Image film;

  final ui.Paint _dots = ui.Paint()..filterQuality = ui.FilterQuality.low;

  Grain._({
    required this.below,
    required this.round,
    required this.glow,
    required this.film,
  });

  static Future<Grain> make() async {
    final below = _scatter(
      _shadeSize,
      seed: 3,
      density: (x, y) => _ramp(.30, 1.25, y),
    );
    final round = _scatter(
      _shadeSize,
      seed: 5,
      density: (x, y) => _ramp(.34, .98, _fromLight(x, y)),
    );
    final glow = _scatter(
      _shadeSize,
      seed: 11,
      density: (x, y) => 1 - _ramp(.02, .3, _fromLight(x, y)),
    );
    final film = _scatter(
      _filmSize,
      seed: 7,
      density: (_, _) => .5,
      strength: 16,
    );
    return Grain._(
      below: await below,
      round: await round,
      glow: await glow,
      film: await film,
    );
  }

  /// Lights a plate of [color] that fills [box] from the upper left, in dots.
  void lightPlate(ui.Canvas canvas, ui.Rect box, ui.Color color) {
    canvas
      ..save()
      ..clipPath(ui.Path()..addOval(box));
    tint(canvas, glow, box, const ui.Color(0x8CFFFFFF));
    tint(
      canvas,
      round,
      box,
      ui.Color.lerp(color, const ui.Color(0xFF2A0620), .72)!,
    );
    canvas.restore();
  }

  /// Draws [dots] over [box] in [color].
  void tint(ui.Canvas canvas, ui.Image dots, ui.Rect box, ui.Color color) {
    _dots.colorFilter = ui.ColorFilter.mode(color, ui.BlendMode.srcIn);
    final size = dots.width.toDouble();
    canvas.drawImageRect(dots, ui.Rect.fromLTWH(0, 0, size, size), box, _dots);
  }

  void dispose() {
    below.dispose();
    round.dispose();
    glow.dispose();
    film.dispose();
  }
}

/// How far a place on the ball is from where the light falls, in shares of the ball's width.
double _fromLight(double x, double y) =>
    math.sqrt(math.pow(x - .33, 2) + math.pow(y - .27, 2));

/// 0 below [from], 1 above [to], and a soft curve between.
double _ramp(double from, double to, double value) {
  final share = clamp((value - from) / (to - from), 0, 1);
  return share * share * (3 - 2 * share);
}

/// A square white picture whose dots show where a random number falls under [density], given the
/// place as shares of the size. [strength] is how solid a dot is, up to 255.
Future<ui.Image> _scatter(
  int size, {
  required double seed,
  required double Function(double x, double y) density,
  int strength = 255,
}) {
  final random = seeded(seed);
  final pixels = Uint8List(size * size * 4);
  for (var i = 0; i < size * size; i++) {
    if (random() >= density((i % size) / size, (i ~/ size) / size)) continue;
    // Premultiplied white.
    pixels.fillRange(i * 4, i * 4 + 4, strength);
  }
  final made = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    pixels,
    size,
    size,
    ui.PixelFormat.rgba8888,
    made.complete,
  );
  return made.future;
}
