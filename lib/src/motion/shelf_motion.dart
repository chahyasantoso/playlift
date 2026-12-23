import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

import 'moves.dart';

/// The drum the Library's covers stand round: its radius in px, how far round each next cover
/// stands, in degrees, and how many places from the front a cover still shows.
const drumRadius = 300.0;
const drumStep = 36.0;
const drumReach = 2.6;

/// How far apart the covers stand in a row with reduced motion, in px.
const rowStep = 210.0;

/// Where a cover stands at place [s]: 0 is the front, 1 the next one round to the right, -1 the
/// one before it to the left. The covers stand on the outside of an upright drum, each facing out
/// from its axis, so the ones beside the front turn away and sink back; `depth` orders them for
/// painting, the front on top. With [calm] they stand flat in a row instead.
Pose coverPose(double s, {bool calm = false}) {
  final fade = (1 - (s.abs() - (drumReach - 0.8)) / 0.8).clamp(0.0, 1.0);
  final near = math.min(s.abs(), 1.0);
  if (calm) {
    return {
      'x': s * rowStep,
      'y': 0,
      'rotateY': 0,
      'scale': 1 - 0.14 * near,
      'depth': -s.abs(),
      'opacity': fade,
    };
  }
  final turn = s * drumStep * math.pi / 180;
  return {
    'x': drumRadius * math.sin(turn),
    'y': 14 * near,
    'rotateY': s * drumStep,
    'scale': 1 - 0.06 * near,
    'depth': drumRadius * math.cos(turn) - drumRadius,
    'opacity': fade,
  };
}

/// What being lifted off the drum by [t] adds to a cover: 0 on the drum, 1 up to be moved.
Pose coverLifted(double t, {bool calm = false}) => calm
    ? {'y': 0, 'scale': 1 + 0.04 * t, 'depth': 40 * t}
    : {'y': -22 * t, 'scale': 1 + 0.07 * t, 'depth': 40 * t};

/// What falling off the drum by [t] adds to a cover: 0 on the drum, 1 gone. Scale and opacity
/// multiply in an added lane, so 1 leaves the cover as it is.
Pose coverGone(double t, {bool calm = false}) => calm
    ? {'y': 0, 'scale': 1, 'opacity': (1 - t).clamp(0.0, 1.0)}
    : {
        'y': 120 * t,
        'scale': 1 - 0.18 * t,
        'opacity': (1 - 1.2 * t).clamp(0.0, 1.0),
      };

/// The shelf, for `dart run gerak_flutter:check`: five covers; see [shelfWith].
MotionInputs shelf<N>(MotionScene<N> scene) => shelfWith(scene, covers: 5);

/// Where a cover posed as [pose] stands on the drum: [coverPose] the other way round, but for how
/// far the cover leans.
double placeOfPose(Pose pose, {bool calm = false}) =>
    calm ? (pose['x'] ?? 0) / rowStep : (pose['rotateY'] ?? 0) / drumStep;

/// The Library's cover flow: `cover 0` and on, starting with [covers] of them. An input for one
/// that isn't there yet makes it, and every one before it.
///
/// The inputs:
/// - `place(cover, s)`: cover [cover]'s place on the drum (see [coverPose]); it springs there.
///   Turning the drum sets every cover's place; moving a held cover changes only the covers that
///   swap, so they glide past each other.
/// - `lift(cover, share)`: cover [cover] lifted off the drum to be moved, 1, or set back, 0.
/// - `gone(cover, share)`: cover [cover] falls off the drum and fades, 1, or rises back, 0;
///   `gone now(cover, share)` sets it at once, unseen.
/// - `lean(degrees)`: every cover leans round by that many degrees, as a swipe's speed pulls them;
///   it springs there, and back when set to 0.
///
/// With reduced motion (the engine's policy) the covers stand in a flat row and never lean.
MotionInputs shelfWith<N>(MotionScene<N> scene, {required int covers}) {
  final engine = scene.engine;
  final places = <Value>[];
  final lifts = <Value>[];
  final gones = <Value>[];
  final lean = engine.value(0);
  final leaned = engine.smooth(lean, spring: springs.spatial.slow);
  void make() {
    final i = places.length;
    places.add(engine.value(i.toDouble()));
    lifts.add(engine.value(0));
    gones.add(engine.value(0));
    engine.element(
        scene.node('cover $i'),
        coverPose(i.toDouble(), calm: scene.calm),
      )
      ..lane('lift', mode: LaneMode.add, order: 1)
      ..lane('lean', mode: LaneMode.add, order: 2)
      ..lane('gone', mode: LaneMode.add, order: 3)
      ..run(
        posed,
        coverPose,
        time: engine.smooth(places[i], spring: springs.spatial.slow),
      )
      ..run(
        posed,
        coverLifted,
        lane: 'lift',
        time: engine.smooth(lifts[i], spring: springs.spatial.normal),
      )
      ..run(
        posed,
        coverGone,
        lane: 'gone',
        time: engine.smooth(gones[i], spring: springs.spatial.slow),
      )
      ..run(
        posed,
        (double t, {bool calm = false}) => {'rotateY': calm ? 0.0 : t},
        lane: 'lean',
        time: leaned,
      );
  }

  int made(double cover) {
    while (places.length <= cover.round()) {
      make();
    }
    return cover.round();
  }

  if (covers > 0) made(covers - 1.0);

  return {
    'place': (double cover, double s) => places[made(cover)].set(s),
    // Puts a cover at its place at once, unseen: under the editor, as a new workout is saved.
    'put': (double cover, double s) => places[made(cover)].set(s, jump: true),
    'lift': (double cover, double share) => lifts[made(cover)].set(share),
    'gone': (double cover, double share) => gones[made(cover)].set(share),
    'gone now': (double cover, double share) =>
        gones[made(cover)].set(share, jump: true),
    'lean': (double degrees) => lean.set(degrees.clamp(-16, 16)),
  };
}
