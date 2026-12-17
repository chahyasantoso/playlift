import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

import 'moves.dart';

/// A Recently played card's width and the gap after it, in px: a card at place `p` sits
/// `p * recentStep` from the shelf's start.
const recentCardWidth = 164.0;
const recentGap = 10.0;
const recentStep = recentCardWidth + recentGap;

/// How long the shelf takes to make room and the newest card takes to slide on, in ms.
const recentSlideMs = 520.0;

/// The Recently played shelf, for `dart run gerak_flutter:check`: four cards; see [recentWith].
MotionInputs recent<N>(MotionScene<N> scene) => recentWith(scene, cards: 4);

/// The Library's Recently played shelf and the sheet with one session's details.
///
/// Each card has two nodes: `recent card i` is its place along the shelf (`x`), and
/// `recent card i in` is how far it has come in (`opacity`, `scale`, and a short `x` from the
/// left). A card keeps its node while it is on the shelf, so a session that slides on moves the
/// others along rather than taking their places. `recent scrim` darkens the Library behind the
/// details, and `recent sheet` is the details sheet (`down` is its share below the screen).
///
/// The inputs:
/// - `put(card, place)`: card [card] stands at [place], all the way in, at once. Only for a card
///   that isn't seen yet (the shelf's first build).
/// - `move(card, place, after)`: card [card] glides to [place], starting [after] ms from now.
/// - `enter(card, place, after)`: card [card] is put at [place], out of sight, and slides on
///   [after] ms from now.
/// - `open(share)`: the details sheet's share of the way up, 0 (hidden) to 1; it springs there.
///
/// With [calm] (reduced motion) cards fade out and back in at their new place, and the sheet comes up firm.
MotionInputs recentWith<N>(
  MotionScene<N> scene, {
  required int cards,
  bool calm = false,
}) {
  final engine = scene.engine;
  final places = [
    for (var i = 0; i < cards; i++)
      engine.element(scene.node('recent card $i'), {
        'x': i * recentStep,
        'opacity': 1,
      }),
  ];
  final ins = [
    for (var i = 0; i < cards; i++)
      engine.element(scene.node('recent card $i in'), _inPose),
  ];

  final open = engine.value(0);
  final opened = engine.smooth(
    open,
    stiffness: calm ? 420 : 210,
    damping: calm ? 42 : 26,
  );
  engine
      .element(scene.node('recent scrim'), const {'opacity': 0})
      .run(onValue, (double t) => {'opacity': t.clamp(0.0, 1.0)}, time: opened);
  engine
      .element(scene.node('recent sheet'), const {'down': 1})
      .run(onValue, (double t) => {'down': 1 - t}, time: opened);

  return {
    'put': (num card, num place) {
      places[card.round()].run(jumpTo, {'x': place * recentStep});
      ins[card.round()].run(jumpTo, _inPose);
    },
    'move': (num card, num place, num after) {
      final at = after.toDouble();
      if (!calm) {
        places[card.round()].run(_glide, (
          from: null,
          to: {'x': place * recentStep},
          at: at,
          ms: recentSlideMs.toDouble(),
        ));
        return;
      }
      // Reduced motion: the card fades out, moves while unseen, and fades back in.
      places[card.round()].run(_blink, at, lane: 'fade');
      ins[card.round()].run(_blink, at, lane: 'fade');
      places[card.round()].run(_glide, (
        from: null,
        to: {'x': place * recentStep},
        at: at + _blinkOutMs + 10,
        ms: 1.0,
      ));
    },
    'enter': (num card, num place, num after) {
      places[card.round()].run(jumpTo, {'x': place * recentStep});
      ins[card.round()].run(_glide, (
        from: _outPose,
        to: _inPose,
        at: after.toDouble() + (calm ? 0 : 120),
        ms: calm ? 160.0 : recentSlideMs,
      ));
    },
    'open': (num share) => open.set(share.toDouble()),
  };
}

/// A card all the way on the shelf, and one about to slide on.
const _inPose = <String, double>{'x': 0, 'opacity': 1, 'scale': 1};
const _outPose = <String, double>{'x': -28, 'opacity': 0, 'scale': 0.88};

const _blinkOutMs = 120.0;
const _blinkInMs = 160.0;

/// Fades a card out from [at], holds it unseen a moment, then fades it back in.
final _blink = Move<double>((t, start, at, _) {
  final u = t - at;
  if (u > _blinkOutMs + 20 + _blinkInMs + 40) return null;
  final double opacity;
  if (u < _blinkOutMs) {
    opacity = 1 - (u / _blinkOutMs).clamp(0.0, 1.0);
  } else if (u < _blinkOutMs + 20) {
    opacity = 0;
  } else {
    opacity = ((u - _blinkOutMs - 20) / _blinkInMs).clamp(0.0, 1.0);
  }
  return {'opacity': opacity};
}, name: 'blink');

typedef _To = ({Pose? from, Map<String, double> to, double at, double ms});

/// Holds at `from` (or wherever it was) until `at`, then eases out to `to` over `ms`.
final _glide = Move<_To>((t, start, go, _) {
  if (t > go.at + go.ms + 40) return null;
  final from = go.from ?? start.pose;
  final u = ((t - go.at) / go.ms).clamp(0.0, 1.0);
  final e = Eases.cubicOut(u);
  return {
    for (final MapEntry(:key, :value) in go.to.entries)
      key: (from[key] ?? value) + (value - (from[key] ?? value)) * e,
  };
}, name: 'glide');
