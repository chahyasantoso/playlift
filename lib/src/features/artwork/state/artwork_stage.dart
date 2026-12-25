import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:gerak/tools.dart' show motionScene;
import 'package:gerak_flutter/gerak_flutter.dart';

import '../domain/movement.dart';
import '../domain/shot.dart';
import '../motion/actor.dart';
import '../motion/artwork.dart';
import '../motion/cast.dart';
import '../motion/rest_scene.dart' show RingPlace;

/// Where the artwork is on the page: the middle of its stage, and the page's px to each of its own.
typedef StagePlace = ({Offset middle, double scale});

/// How long a set's scene is up before its first rep, in ms.
const _firstRepMs = 1500.0;

/// The artwork's own engine and canvas. It plays the shot it is told to, and keeps the reps going
/// while a set plays.
final class ArtworkStage {
  late final CanvasWriter<Actor> canvas;
  late final Engine<Actor> engine;
  late final Artwork<Actor> _artwork;
  Shot? _shot;

  /// The plate as it was last drawn.
  Pose _plate = coverPlate;
  void Function()? _callOffRep;

  /// Where the artwork is on the page, once the page has been laid out.
  StagePlace place = (middle: Offset.zero, scale: 1);

  ArtworkStage({
    required FrameClock clock,
    required MotionPolicy policy,
    required CanvasDraw<Actor> draw,
  }) {
    canvas = CanvasWriter(
      draw: (canvas, actor, pose) {
        if (actor is PlateActor) _plate = pose;
        draw(canvas, actor, pose);
      },
      selfFade: true,
    );
    engine = createEngine(clock: clock, writer: canvas, policy: policy);
    _artwork = Artwork(
      motionScene(engine, (_, props) => props![actorProp]! as Actor),
    );
  }

  Shot? get shot => _shot;

  /// Plays [shot] on [ground], unless it is on already. A rest's line goes round [button], a
  /// circle on the page.
  void show(Shot shot, {required Ground ground, required Rect button}) {
    if (shot == _shot) return;
    _shot = shot;
    _callOffRep?.call();
    _callOffRep = null;
    _artwork.show(shot, ground: ground, ring: _ringRound(button));
    if (shot case SetShot(:final movement) when movement.repMs.isFinite) {
      if (!engine.policy.isReduced) _planRep(_firstRepMs, movement);
    }
  }

  void _planRep(double ms, Movement movement) {
    _callOffRep = engine.after(ms, () {
      _artwork.rep();
      _planRep(movement.repMs, movement);
    });
  }

  /// The share of the rest used up, 0 to 1.
  void drain(double gone) => _artwork.gone.set(gone, jump: true);

  RingPlace _ringRound(Rect button) {
    final middle = (button.center - place.middle) / place.scale;
    return (
      x: middle.dx,
      y: middle.dy,
      r: button.shortestSide / 2 / place.scale,
      width: _ringWidth / place.scale,
    );
  }

  /// The plate's box on the page now.
  Rect get plateBox {
    final pose = _plate;
    return Rect.fromCircle(
      center:
          place.middle + Offset(pose['x'] ?? 0, pose['y'] ?? 0) * place.scale,
      radius: math.max(1, (pose['r'] ?? 0) * place.scale),
    );
  }

  /// How far round the plate is turned now, in degrees.
  double get plateTurn => _plate['rotate'] ?? 0;

  void dispose() {
    _callOffRep?.call();
    engine.dispose();
  }
}

/// How thick the rest ring is on the page.
const _ringWidth = 9.0;
