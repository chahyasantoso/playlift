import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart' show Eases;
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

import 'moves.dart';
import 'trip_motion.dart';

/// How long the mini player takes to grow into Now playing, and to shrink back.
const growOpenMs = 560.0;
const growCloseMs = 480.0;

/// Where the bar's own words are gone, and the page starts to grow out of it. Until then the page
/// is a panel exactly over the bar, in the bar's colour, so nobody sees the one become the other.
const _barGone = 0.1;

/// The size of the screen the page fills.
typedef ScreenSize = ({double width, double height});

double _lerp(double a, double b, double t) => a + (b - a) * t;

/// 0 before [a], 1 after [b], and a smooth step between.
double _step(double a, double b, double x) {
  final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

/// How far the panel has grown at [p] of the way, from 0 (the bar) to 1 (the whole screen).
double grownAt(double p) =>
    Eases.cubicInOut(((p - _barGone) / (1 - _barGone)).clamp(0.0, 1.0));

/// The bar's own words, under a veil in the bar's colour that closes before the panel grows.
Pose barWordsAt(double p) => {'veil': _step(0, _barGone, p)};

/// The panel the page is seen through, at [p]: the [bar]'s box with corners of [radius] at first,
/// the whole [screen] at last. `width`, `height` and `radius` are a [MorphBox]'s keys; the box
/// stands at the page's top middle, and [grownPageAt] carries the page.
Pose growBoxAt(double p, Box bar, ScreenSize screen, double radius) {
  final e = grownAt(p);
  return {
    'width': _lerp(bar.width, screen.width, e),
    'height': _lerp(bar.height, screen.height, e),
    'radius': radius * (1 - e),
  };
}

/// Now playing's page behind the panel, at [p]: its top goes up with the panel's top, at the
/// page's own size, and it comes out of a `veil` in the bar's colour. For the first moment it is
/// there too faintly to see, for the phone to draw it once while nothing has moved.
Pose grownPageAt(double p, Box bar, ScreenSize screen) {
  final e = grownAt(p);
  return {
    'x': (bar.left + bar.width / 2 - screen.width / 2) * (1 - e),
    'y': bar.top * (1 - e),
    'opacity': p < firstLook
        ? 0.004
        : p < _barGone
        ? 0
        : 1,
    'veil': 1 - _step(0.04, 0.6, e),
  };
}

/// The Library while the panel grows over it: it stays where it is and dims.
Pose libraryUnderAt(double p) => {
  'opacity': 1,
  'veil': 0.6 * _step(0, 0.7, grownAt(p)),
};

/// The bar's small disc on its way to the plate, at [p]: from [from], the disc's box, to [to], the
/// plate's, which goes up with its page. It leans back as the plate does by [tilt], and turns with
/// it, [turn] degrees round. Its own keys are the flying cover's: always `round`, and `plate`, how
/// far the plate's face has come over the plain disc.
Pose growDiscAt(
  double p,
  Box from,
  Box to, {
  required double tilt,
  double turn = 0,
}) {
  final e = grownAt(p);
  return {
    'x':
        _lerp(from.left + from.width / 2, to.left + to.width / 2, e) -
        flyerBase / 2,
    'y':
        _lerp(from.top + from.height / 2, to.top + to.height / 2, e) -
        flyerBase / 2,
    'scale':
        _lerp(from.width, to.width, e) /
        flyerBase *
        (1 + 0.06 * math.sin(math.pi * e)),
    'rotate': turn,
    'rotateX': tilt * e,
    'perspective': 900,
    'round': 1,
    'plate': _step(0.1, 0.5, e),
    'opacity': 1,
  };
}

/// A pose that follows the route and reads the disc's and the plate's boxes each frame, holding
/// to the last one it had while a side is not laid out.
Pose Function(double p) growDiscFollow(
  Box? Function() disc,
  Box? Function() plate, {
  required double tilt,
  required double Function() turn,
}) {
  Box? from, to;
  return (p) {
    final start = from = disc() ?? from;
    final end = to = plate() ?? to ?? start;
    if (start == null || end == null) return const {'opacity': 0};
    return growDiscAt(p, start, end, tilt: tilt, turn: turn());
  };
}

/// The mini player growing, for `dart run gerak_flutter:check`: a phone's ends, and `go(p)` as in
/// [trip].
MotionInputs grow<N>(MotionScene<N> scene) {
  final engine = scene.engine;
  final route = engine.value(0);
  final going = engine.smooth(route, stiffness: 90, damping: 19);
  const ScreenSize screen = (width: 390, height: 844);
  const Box bar = (left: 16, top: 734, width: 358, height: 64);
  const Box disc = (left: 28, top: 746, width: 40, height: 40);
  void follow(String name, Pose Function(double p) at) =>
      engine.element(scene.node(name), at(0)).run(onValue, at, time: going);
  follow('library page', libraryUnderAt);
  follow('mini words', barWordsAt);
  follow('player box', (p) => growBoxAt(p, bar, screen, 18));
  follow('player page', (p) => grownPageAt(p, bar, screen));
  follow(
    'trip cover',
    growDiscFollow(
      () => disc,
      () {
        final page = grownPageAt(going.current, bar, screen);
        return (left: 45, top: 96 + page['y']!, width: 300, height: 300);
      },
      tilt: 16,
      turn: () => 0,
    ),
  );
  return {'go': (double p) => route.set(p)};
}
