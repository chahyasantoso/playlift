import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

import 'moves.dart';

/// The helix the queue's cards sit on: how far round each next card turns, in degrees, the
/// helix's radius and how far down each next card sits, in px.
const helixTurn = 34.0;
const helixRadius = 92.0;
const helixRise = 66.0;

/// Where a card sits on the helix at place [q]: 0 is the front, where the playing exercise is;
/// the ones after it wind down and round behind, the done ones before it up and round. `depth`
/// orders them for a `DepthStack`. With [calm] the cards stand in a straight column instead.
Pose helixPose(double q, {bool calm = false}) {
  final fade = (1 - (q.abs() - 2.8) / 0.9).clamp(0.0, 1.0);
  if (calm) {
    return {
      'x': 0,
      'y': q * helixRise,
      'rotateY': 0,
      'scale': 1,
      'depth': -q.abs(),
      'opacity': fade,
    };
  }
  final angle = q * helixTurn * math.pi / 180;
  final facing = math.cos(angle);
  return {
    'x': helixRadius * math.sin(angle),
    'y': q * helixRise,
    'rotateY': -q * helixTurn * 0.85,
    'scale': 0.8 + 0.2 * facing.clamp(0.0, 1.0),
    'depth': facing - q.abs() * 0.01,
    'opacity': fade,
  };
}

/// The queue, for `dart run gerak_flutter:check`: four cards; see [queueWith].
MotionInputs queue<N>(MotionScene<N> scene) => queueWith(scene, cards: 4);

/// The queue that pulls up from the bottom of Now playing. `queue scrim` darkens the player
/// behind it, `queue sheet` is the sheet itself, and `queue card 0` and on are the workout's
/// exercises, in the workout's own order, each on the helix at its place.
///
/// The inputs:
/// - `open(share)`: the sheet's share of the way up, from 0 (hidden) to 1 (open); it springs there.
/// - `place(card, q)`: card [card]'s place on the helix (see [helixPose]); it glides there.
/// - `drag(card, dx)`: card [card] is dragged sideways by dx px; it follows, and springs back to
///   its place at 0.
///
/// With [calm] (reduced motion) the cards stand in a column and every move is short and firm.
MotionInputs queueWith<N>(
  MotionScene<N> scene, {
  required int cards,
  bool calm = false,
}) {
  final engine = scene.engine;
  double? stiff(double soft) => calm ? 420 : soft;
  double? firm(double soft) => calm ? 42 : soft;

  final open = engine.value(0);
  final opened = engine.smooth(open, stiffness: stiff(210), damping: firm(26));
  engine
      .element(scene.node('queue scrim'), const {'opacity': 0})
      .run(onValue, (double t) => {'opacity': t.clamp(0.0, 1.0)}, time: opened);
  engine
      .element(scene.node('queue sheet'), const {'down': 1})
      .run(onValue, (double t) => {'down': 1 - t}, time: opened);

  final places = [for (var i = 0; i < cards; i++) engine.value(i.toDouble())];
  final drags = [for (var i = 0; i < cards; i++) engine.value(0)];
  for (var i = 0; i < cards; i++) {
    engine.element(
        scene.node('queue card $i'),
        helixPose(i.toDouble(), calm: calm),
      )
      ..lane('swipe', mode: LaneMode.add, order: 1)
      ..run(
        onValue,
        (double t) => helixPose(t, calm: calm),
        time: engine.smooth(
          places[i],
          stiffness: stiff(150),
          damping: firm(21),
        ),
      )
      ..run(
        onValue,
        (double t) => {'x': t},
        lane: 'swipe',
        time: engine.smooth(drags[i], stiffness: stiff(520), damping: firm(30)),
      );
  }

  return {
    'open': (double share) => open.set(share),
    'place': (double card, double q) => places[card.round()].set(q),
    'drag': (double card, double dx) => drags[card.round()].set(dx),
  };
}
