import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:gerak_flutter/gerak_flutter.dart' show Pose;

import '../../../domain/workout.dart';
import '../../../look/look.dart';
import '../../../ui/parts/plate.dart' show PlatePainter;
import '../motion/actor.dart';
import 'grain.dart';
import 'line_shape.dart';
import 'palette.dart';

/// Draws each actor at its pose. The canvas writer has already moved, turned and scaled the canvas
/// to the pose's `x`, `y`, `rotate` and `scale`.
final class ActorPainter {
  final Grain _grain;

  /// The colours of each ground.
  final GroundLook Function(Ground ground) _lookOf;

  final Map<(int, Ground), TextPainter> _numbers = {};
  final Paint _fill = Paint()..isAntiAlias = true;

  _PlateFace? _face;

  /// Where the plate was drawn last, and the colour of the ground there, which shows in its grips.
  Offset _plateAt = Offset.zero;
  Color? _behindPlate;

  /// Whether the plate is drawn: not while the workout's cover flies in its place.
  bool showsPlate = true;

  ActorPainter(this._grain, {this._lookOf = lookOf});

  /// Puts [exercise] of [workout] on the plate, as [look] draws it.
  void wear(Look look, Workout workout, Exercise exercise) {
    final face = _face;
    if (face != null && face.shows(look, workout, exercise)) return;
    face?.dispose();
    _face = _PlateFace(look, workout, exercise);
  }

  void dispose() {
    for (final number in _numbers.values) {
      number.dispose();
    }
    _numbers.clear();
    _face?.dispose();
    _face = null;
  }

  void draw(Canvas canvas, Actor actor, Pose pose) {
    switch (actor) {
      case PlateActor():
        if (showsPlate) _plate(canvas, pose);
      case EchoActor(:final order):
        if (showsPlate) _echo(canvas, pose, order);
      case LineActor():
        _line(canvas, pose);
      case BandActor(:final index):
        _band(canvas, pose, bandTone(index));
      case WashActor(:final ground):
        _wash(canvas, pose, _lookOf(ground));
      case SlabActor(:final index):
        _slab(canvas, pose, slabTone(index));
      case FloorActor(:final ground):
        _floor(canvas, pose, _lookOf(ground).floor);
      case RippleActor(:final index, :final ground):
        _fill.color = rippleFill(index, _lookOf(ground));
        canvas.drawCircle(Offset.zero, _size(pose, 'r'), _fill);
        _spreads(pose, _fill.color);
      case NumberActor():
        _number(canvas, actor, pose);
    }
  }

  void _wash(Canvas canvas, Pose pose, GroundLook look) {
    final radius = _size(pose, 'r');
    if (radius == 0) return;
    _fill.color = look.rim;
    canvas.drawCircle(Offset.zero, radius + _size(pose, 'rim'), _fill);
    _fill.color = look.base;
    canvas.drawCircle(Offset.zero, radius, _fill);
    _spreads(pose, look.base);
  }

  /// Notes that a disc of [color] at [pose] lies behind the plate, when it reaches it.
  void _spreads(Pose pose, Color color) {
    final at = Offset(pose['x'] ?? 0, pose['y'] ?? 0);
    if ((at - _plateAt).distance < _size(pose, 'r')) _behindPlate = color;
  }

  /// Squashes the canvas along `lean`, keeping the area.
  void _squash(Canvas canvas, Pose pose) {
    final squash = (pose['squash'] ?? 0).clamp(-.4, .4);
    if (squash == 0) return;
    // Upright the plate flattens from above; leaning, it stretches along the lean.
    final lean = (pose['lean'] ?? 0) * math.pi / 180;
    final across = 1 - squash;
    canvas.rotate(lean);
    if (lean == 0) {
      canvas.scale(1 / across, across);
    } else {
      canvas.scale(across, 1 / across);
    }
    canvas.rotate(-lean);
  }

  void _echo(Canvas canvas, Pose pose, int order) {
    final face = _face;
    if (face == null) return;
    _squash(canvas, pose);
    _fill.color = face.color.withValues(alpha: .42 - order * .1);
    canvas.drawCircle(Offset.zero, _size(pose, 'r'), _fill);
  }

  void _plate(Canvas canvas, Pose pose) {
    _plateAt = Offset(pose['x'] ?? 0, pose['y'] ?? 0);
    final face = _face;
    if (face == null) return;
    final radius = _size(pose, 'r');
    final turn = (pose['rotate'] ?? 0) * math.pi / 180;
    // The face turns; the way it is squashed does not.
    canvas.rotate(-turn);
    _squash(canvas, pose);
    canvas.save();
    canvas.rotate(turn);
    canvas.scale(radius / _PlateFace.radius);
    // Only the ground shows in the grips: the bands and the echoes under them would clutter it.
    if (_behindPlate case final behind?) {
      _fill.color = behind;
      canvas.drawCircle(Offset.zero, _PlateFace.radius * .8, _fill);
    }
    canvas.drawPicture(face.picture);
    canvas.restore();
  }

  void _floor(Canvas canvas, Pose pose, Tone tone) {
    final sag = pose['sag'] ?? 0;
    final shape = Path()..moveTo(-_floorHalf, _floorDeep);
    for (var x = -_floorHalf; x <= _floorHalf; x += 24) {
      shape.lineTo(x, dipAt(x, sag));
    }
    shape
      ..lineTo(_floorHalf, _floorDeep)
      ..close();
    _fill.color = tone.fill;
    canvas.drawPath(shape, _fill);
    for (var x = -_floorHalf; x < _floorHalf; x += _floorDeep) {
      final tile = Rect.fromLTWH(x, 0, _floorDeep, _floorDeep);
      _grain.tint(canvas, _grain.below, tile, tone.shade);
    }
  }

  void _slab(Canvas canvas, Pose pose, Tone tone) {
    final box = Rect.fromCenter(
      center: Offset.zero,
      width: _size(pose, 'w'),
      height: _size(pose, 'h'),
    );
    final shape = RRect.fromRectAndRadius(
      box,
      Radius.circular(box.shortestSide / 2),
    );
    _fill.color = tone.fill;
    canvas.drawRRect(shape, _fill);
    canvas.clipRRect(shape);
    _grain.tint(canvas, _grain.below, box, tone.shade);
  }

  void _line(Canvas canvas, Pose pose) {
    final shape = LineShape.of(pose);
    final width = _size(pose, 'width');
    final drain = (pose['drain'] ?? 0).clamp(0.0, 1.0);
    if (drain > 0) {
      canvas.drawPath(
        shape.after(0),
        _stroke(cream.withValues(alpha: .2), width),
      );
    }
    if (drain >= 1) return;
    canvas.drawPath(shape.after(drain), _stroke(cream, width));
    if (drain == 0) return;
    // A bead marks how far the time has run, and is what a finger drags.
    _fill.color = cream;
    final grown = (drain * 40).clamp(0.0, 1.0);
    canvas.drawCircle(shape.at(drain), width * (.5 + .7 * grown), _fill);
  }

  void _band(Canvas canvas, Pose pose, Tone tone) {
    final path = LineShape.of(pose).after(0);
    final width = _size(pose, 'width');
    canvas.drawPath(path, _stroke(tone.shade, width));
    // The lit part sits a little above, so the band has a dark lower edge.
    canvas.rotate(-(pose['rotate'] ?? 0) * math.pi / 180);
    canvas.translate(0, -width * .11);
    canvas.rotate((pose['rotate'] ?? 0) * math.pi / 180);
    canvas.drawPath(path, _stroke(tone.fill, width * .78));
  }

  Paint _stroke(Color color, double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = width
    ..color = color;

  void _number(Canvas canvas, NumberActor actor, Pose pose) {
    final text = _numbers.putIfAbsent((actor.value, actor.ground), () {
      return TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: '${actor.value}',
          style: TextStyle(
            fontFamily: 'Anton',
            fontSize: _numberSize,
            height: 1,
            color: _lookOf(actor.ground).tint,
          ),
        ),
      )..layout();
    });
    text.paint(canvas, Offset(-text.width / 2, -text.height / 2));
  }
}

/// The plate's face as Playlift draws it, recorded once: only its size and turn change.
final class _PlateFace {
  static const radius = 100.0;

  final Look _look;
  final Workout _workout;
  final Exercise _exercise;
  final ui.Picture picture;

  _PlateFace(this._look, this._workout, this._exercise)
    : picture = _record(_look, _workout, _exercise);

  Color get color => Color(_workout.cover);

  bool shows(Look look, Workout workout, Exercise exercise) =>
      identical(look, _look) && workout == _workout && exercise == _exercise;

  static ui.Picture _record(Look look, Workout workout, Exercise exercise) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..translate(-radius, -radius);
    PlatePainter(
      look: look,
      workout: workout,
      exercise: exercise,
    ).paint(canvas, const Size.square(radius * 2));
    return recorder.endRecording();
  }

  void dispose() => picture.dispose();
}

/// How far the floor reaches to each side and down.
const _floorHalf = 1200.0;
const _floorDeep = 600.0;

const _numberSize = 430.0;

/// The pose's [key] as a size: a spring past 0 draws nothing rather than a shape inside out.
double _size(Pose pose, String key) => math.max(0, pose[key] ?? 0);
