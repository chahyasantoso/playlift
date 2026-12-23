import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

import '../features/moko/motion/moko_motion.dart';

/// How long the trip from the Library into Now playing takes, and back; and both ways with
/// reduced motion, a plain cross-fade.
const tripOpenMs = 950.0;
const tripCloseMs = 820.0;
const tripCalmMs = 260.0;

/// The flying cover's own box, in px: its pose scales it to the size it is drawn at.
const flyerBase = 100.0;

/// A box on screen, in px from the top left.
typedef Box = ({double left, double top, double width, double height});

/// Where the trip starts and lands, read again each frame: the front cover and Moko on the
/// Library, the plate and Moko on Now playing. A side that is not laid out yet gives null, and the
/// flight holds to the side it has.
final class TripEnds {
  final Box? Function() cover;
  final Box? Function() plate;
  final Box? Function() mokoFrom;
  final Box? Function() mokoTo;

  const TripEnds({
    required this.cover,
    required this.plate,
    required this.mokoFrom,
    required this.mokoTo,
  });
}

double _lerp(double a, double b, double t) => a + (b - a) * t;

/// 0 before [a], 1 after [b], and a smooth step between.
double _step(double a, double b, double x) {
  final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

/// Where in the trip the Library's page is gone into the pages' own colour, and the other page
/// starts to come out of it. Only one of the two is ever seen, so their words never lie over each
/// other, and the phone never fades two whole pages at once.
const _pagesMeet = 0.2;

/// How far into the trip the page it opens is drawn too faintly to see. The page is not drawn at
/// all in the very first frame, which only lays it out, so this reaches over the next one or two.
const _firstLook = 0.02;

/// The Library page as the trip goes, from 0 (the Library) to 1 (Now playing): it goes under its
/// `veil`, the pages' own colour drawn over it, and is not drawn at all once it is wholly under.
/// Calm, it only fades.
///
/// It keeps its size. A phone draws each letter once for every size it is seen at, so a page that
/// shrinks a little on each frame has all its letters drawn again each time, and now and then the
/// place they are kept in is full and has to grow, which held a flight up for 0.1 s.
///
/// At 1 it is drawn under the other page, which hides it: the way back starts there, and nothing
/// moves yet, so that is the moment for the phone to draw it again.
Pose libraryPageAt(double p, {bool calm = false}) {
  if (calm) return {'opacity': 1 - p, 'veil': 0};
  return {
    'opacity': p < _pagesMeet || p >= 1 ? 1 : 0,
    'veil': _step(0, _pagesMeet, p),
  };
}

/// Now playing's page as the trip goes: it comes out of its `veil` and rises the last bit into
/// place in the first half, while the cover is still on its way. Calm, it only fades.
///
/// It is there from the start, too faint to see, for as long as the cover has hardly set off
/// ([_firstLook]): that is the moment for the phone to draw the page for the first time, and not
/// halfway through the flight.
Pose playerPageAt(double p, {bool calm = false}) {
  if (calm) return {'y': 0, 'opacity': p.clamp(0.0, 1.0), 'veil': 0};
  final f = _step(0.08, 0.5, p);
  return {
    'y': 36 * (1 - f),
    'opacity': p < _firstLook
        ? 0.004
        : p < _pagesMeet
        ? 0
        : 1,
    'veil': 1 - _step(_pagesMeet, 0.5, p),
  };
}

/// The cover's way from the Library's front cover to the plate: it swings out to the right and
/// comes round onto the plate.
MotionPath coverWay(Box from, Box to) {
  final ax = from.left + from.width / 2, ay = from.top + from.height / 2;
  final bx = to.left + to.width / 2, by = to.top + to.height / 2;
  final reach = math.max(
    110.0,
    math.sqrt(math.pow(bx - ax, 2) + math.pow(by - ay, 2)) * 0.6,
  );
  return pathOf([
    Cubic(
      ax,
      ay,
      ax + reach,
      ay - reach * 0.15,
      bx + reach,
      by + reach * 0.55,
      bx,
      by,
    ),
  ]);
}

/// The flying cover at [p] along [way], from [from] (the cover, square) to [to] (the plate,
/// round). Its own keys: `round` (0 square corners, 1 a disc) and `plate` (how far the plate's
/// face has come over the cover's picture). It spins one turn as it goes, lifts toward you in the
/// middle, and lands leaning back by the plate's own [tilt].
Pose coverAt(
  double p,
  Box from,
  Box to,
  MotionPath way, {
  required double tilt,
}) {
  final e = Eases.cubicInOut(p.clamp(0.0, 1.0));
  final here = way.sample(e);
  final lift = math.sin(math.pi * e);
  final width = _lerp(from.width, to.width, e);
  return {
    'x': here.x - flyerBase / 2,
    'y': here.y - flyerBase / 2,
    'scale': width / flyerBase * (1 + 0.1 * lift),
    'rotate': 360 * e,
    'rotateX': tilt * e + 20 * lift,
    'perspective': 900,
    'round': _step(0.08, 0.62, e),
    'plate': _step(0.38, 0.82, e),
    'opacity': 1,
  };
}

/// Moko's way down from its stage on the Library to its spot in front of the plate: out to the
/// left in a few hops. Both ends are the bottom middle of Moko's box.
MotionPath mokoWay(Box from, Box to) {
  final ax = from.left + from.width / 2, ay = from.top + from.height;
  final bx = to.left + to.width / 2, by = to.top + to.height;
  return pathOf([Cubic(ax, ay, ax - 120, ay + 40, bx - 140, by - 50, bx, by)]);
}

/// Moko walking at [p] along [way] from [from] to [to]: a little after the cover sets off, it
/// hops three times, waddling, and grows to its size on Now playing. Drawn about the bottom middle
/// of its box.
Pose mokoAt(double p, Box from, Box to, MotionPath way) {
  final q = Eases.sineInOut(((p - 0.06) / 0.94).clamp(0.0, 1.0));
  final here = way.sample(q);
  final scale = _lerp(from.width, to.width, q) / mokoWidth;
  final hop = (math.sin(3 * math.pi * q)).abs() * 26 * scale;
  return {
    'x': here.x - mokoWidth / 2,
    'y': here.y - mokoHeight - hop,
    'scale': scale,
    'rotate': 7 * math.sin(6 * math.pi * q),
    'opacity': 1,
  };
}

/// A pose that follows the trip's [route] (0 the Library, 1 Now playing) and reads [ends] each
/// frame, as [coverAt] does, building the way again only when an end moves.
Pose Function(double p) coverFollow(TripEnds ends, {required double tilt}) {
  Box? from, to;
  MotionPath? way;
  return (p) {
    final cover = ends.cover() ?? from;
    final plate = ends.plate() ?? to ?? cover;
    if (cover == null || plate == null) return const {'opacity': 0};
    if (cover != from || plate != to || way == null) {
      from = cover;
      to = plate;
      way = coverWay(cover, plate);
    }
    return coverAt(p, cover, plate, way!, tilt: tilt);
  };
}

/// As [coverFollow], for Moko's walk ([mokoAt]).
Pose Function(double p) mokoFollow(TripEnds ends) {
  Box? from, to;
  MotionPath? way;
  return (p) {
    final start = ends.mokoFrom() ?? from;
    final end = ends.mokoTo() ?? to ?? start;
    if (start == null || end == null) return const {'opacity': 0};
    if (start != from || end != to || way == null) {
      from = start;
      to = end;
      way = mokoWay(start, end);
    }
    return mokoAt(p, start, end, way!);
  };
}

/// The trip, for `dart run gerak_flutter:check`: a phone's ends, and `go(p)` moving the trip to
/// [p] as a route would, on a spring so a burst plays it out. The app moves the same poses by its
/// route's own animation ([TripStage]).
MotionInputs trip<N>(MotionScene<N> scene) {
  final engine = scene.engine;
  final route = engine.value(0);
  final going = engine.smooth(route, stiffness: 60, damping: 15.5);
  const ends = TripEnds(
    cover: _cover,
    plate: _plate,
    mokoFrom: _mokoFrom,
    mokoTo: _mokoTo,
  );
  engine
      .element(scene.node('library page'), libraryPageAt(0))
      .run(onValue, (double p) => libraryPageAt(p), time: going);
  engine
      .element(scene.node('player page'), playerPageAt(0))
      .run(onValue, (double p) => playerPageAt(p), time: going);
  final cover = coverFollow(ends, tilt: 16);
  engine
      .element(scene.node('trip cover'), cover(0))
      .run(onValue, cover, time: going);
  final moko = mokoFollow(ends);
  engine
      .element(scene.node('trip moko'), moko(0))
      .run(onValue, moko, time: going);
  return {'go': (double p) => route.set(p)};
}

Box? _cover() => (left: 78, top: 323, width: 234, height: 234);
Box? _plate() => (left: 45, top: 96, width: 300, height: 300);
Box? _mokoFrom() => (left: 130, top: 93, width: 130, height: 109);
Box? _mokoTo() => (left: 105, top: 300, width: 180, height: 151);

/// How long the flight from the Library into the editor takes, and back.
const editOpenMs = 820.0;
const editCloseMs = 760.0;

/// The editor's page as its trip goes, from 0 (the Library) to 1 (the editor): it rises in under
/// the cover, as Now playing does. Calm, it only fades.
Pose editorPageAt(double p, {bool calm = false}) => playerPageAt(p, calm: calm);

/// The cover's way from the Library's drum to the editor's cover, up and to the left: a short arc
/// that lifts over the page.
MotionPath editWay(Box from, Box to) {
  final ax = from.left + from.width / 2, ay = from.top + from.height / 2;
  final bx = to.left + to.width / 2, by = to.top + to.height / 2;
  return pathOf([Cubic(ax, ay, ax + 40, ay - 120, bx + 120, by + 30, bx, by)]);
}

/// The flying cover at [p] along [way], from the drum's [from] to the editor's [to]. It flips over
/// once on its upright axis as it goes, lifting toward you in the middle, and stays square. Its
/// own key `face` is how far the editor's own cover has come over the drum's picture: for a new
/// workout, the blank sleeve turns into the new album's colour as it lands.
Pose editCoverAt(double p, Box from, Box to, MotionPath way) {
  final e = Eases.cubicInOut(p.clamp(0.0, 1.0));
  final here = way.sample(e);
  final lift = math.sin(math.pi * e);
  final width = _lerp(from.width, to.width, e);
  return {
    'x': here.x - flyerBase / 2,
    'y': here.y - flyerBase / 2,
    'scale': width / flyerBase * (1 + 0.12 * lift),
    'rotateY': 360 * e,
    'rotateX': 10 * lift,
    'perspective': 900,
    'round': 0,
    'plate': 0,
    'face': _step(0.45, 0.85, e),
    'opacity': 1,
  };
}

/// As [coverFollow], for the flight into the editor: from the [cover] on the drum to the
/// editor's [to].
Pose Function(double p) editFollow(
  Box? Function() cover,
  Box? Function() editor,
) {
  Box? from, to;
  MotionPath? way;
  return (p) {
    final start = cover() ?? from;
    final end = editor() ?? to ?? start;
    if (start == null || end == null) return const {'opacity': 0};
    if (start != from || end != to || way == null) {
      from = start;
      to = end;
      way = editWay(start, end);
    }
    return editCoverAt(p, start, end, way!);
  };
}

/// The flight into the editor, for `dart run gerak_flutter:check`: a phone's ends, and `go(p)`
/// as in [trip].
MotionInputs edit<N>(MotionScene<N> scene) {
  final engine = scene.engine;
  final route = engine.value(0);
  final going = engine.smooth(route, stiffness: 60, damping: 15.5);
  engine
      .element(scene.node('library page'), libraryPageAt(0))
      .run(onValue, (double p) => libraryPageAt(p), time: going);
  engine
      .element(scene.node('editor page'), editorPageAt(0))
      .run(onValue, (double p) => editorPageAt(p), time: going);
  final cover = editFollow(_cover, _editor);
  engine
      .element(scene.node('trip cover'), cover(0))
      .run(onValue, cover, time: going);
  return {'go': (double p) => route.set(p)};
}

Box? _editor() => (left: 20, top: 104, width: 120, height: 120);
