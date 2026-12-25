import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart';

import '../../../motion/moves.dart' show SpinParams, spin;
import 'actor.dart';

/// The key an actor is handed under when the scene is asked for its node.
const actorProp = 'actor';

/// Where the plate waits before a set, and how big it is there: where the workout's cover lands.
const coverPlate = {'x': 0.0, 'y': 0.0, 'r': 158.0};

/// The place of the shared actors in the paint order, above every scene.
const _frontZ = 1e6;

const _echoes = 3;
const _echoDelay = 38.0;

/// How fast the plate's face turns while a set plays, in degrees a second.
const _turning = 54.0;

/// What passes from one scene to the next: the plate, its echoes and the line. They are never made
/// again, so each scene moves them on from where the last one left them, at the speed they had.
final class Cast<N> {
  final MotionScene<N> _scene;
  late final PlateTroupe<N> plate;
  late final Element<N> line;
  int _scenes = 0;

  Cast(this._scene) {
    line = make('line', const LineActor(), const {
      'z': _frontZ,
      'x': 900,
      'y': 210,
      'rotate': 180,
      'length': 0,
      'width': 10,
      'curl': 0,
      'drain': 0,
      'sag': 0,
      'wave': 0,
      'span': 1,
    });
    const rest = {...coverPlate, 'rotate': 0.0, 'squash': 0.0, 'lean': 0.0};
    plate = PlateTroupe._(engine, [
      make('plate', const PlateActor(), {...rest, 'z': _frontZ + 20}),
      for (var i = 1; i <= _echoes; i++)
        make('echo $i', EchoActor(i), {...rest, 'z': _frontZ + 10 - i}),
    ]);
  }

  Engine<N> get engine => _scene.engine;
  bool get calm => _scene.calm;
  double get now => engine.time().current;

  /// Makes the element that moves [actor].
  Element<N> make(String name, Actor actor, Pose rest) =>
      engine.element(_scene.node(name, {actorProp: actor}), rest);

  /// Starts a new scene over the last one: [ground] spreads from the plate a moment from now. The
  /// first scene of all, and every one with reduced motion, has its ground there at once.
  /// The scene's own actors go on the layer it returns.
  SceneLayer<N> open(Ground ground) {
    final first = _scenes == 0;
    final layer = SceneLayer<N>._(this, ground, _scenes++);
    final wash = layer.make('wash', WashActor(ground), 0, {
      'x': 0,
      'y': 0,
      'r': first || calm ? _washRadius : 0,
      'rim': 0,
    });
    if (first || calm) return layer;
    final at = now + groundDelay;
    wash
      ..run(follow, FollowParams(target: plate.element, ms: 0))
      ..run(
        easeTo,
        const EaseToParams(
          to: {'r': _washRadius},
          ms: washCovers,
          ease: Eases.cubicIn,
        ),
        at: at,
      )
      ..run(
        keyframes,
        const KeyframesParams(
          stops: [
            Keyframe(at: 0, to: {'rim': 0}),
            Keyframe(at: washCovers * 0.5, to: {'rim': 70}),
            Keyframe(at: washCovers, to: {'rim': 0}),
          ],
        ),
        at: at,
      );
    return layer;
  }
}

/// Far enough to cover any window from anywhere in it.
const _washRadius = 2400.0;

/// Ms from the start of a scene to its ground spreading: the plate is on its way by then.
const groundDelay = 120.0;

/// How long a ground takes to cover the last one, in ms.
const washCovers = 1100.0;

/// How long after a scene starts its ground is behind the title and the buttons, so they can take
/// its colours.
const washReachesText = groundDelay + washCovers * .42;

/// The plate and its echoes. The echoes make every move of the plate a little later, so they show
/// only while it is quick.
final class PlateTroupe<N> {
  final Engine<N> _engine;
  final List<Element<N>> _all;
  PlateTroupe._(this._engine, this._all);

  /// The plate itself, for others to follow.
  Element<N> get element => _all.first;

  /// Starts [move] on the plate now, or at clock time [at], and on each echo after it.
  Pending run<P>(Move<P> move, P params, {double? at, String? lane}) {
    final from = at ?? _engine.time().current;
    return Pending([
      for (final (i, element) in _all.indexed)
        element.run(move, params, at: from + i * _echoDelay, lane: lane),
    ]);
  }

  /// Turns the plate's face, or slows it to a stop the right way up.
  void turn({required bool on}) {
    final SpinParams params = on
        ? (rate: _turning, rampMs: 700)
        : (rate: 0, rampMs: 1200);
    element.run(spin, params);
  }

  /// Fades [lane] out over [ms].
  void release(String lane, {required double ms}) {
    for (final element in _all) {
      element.release(lane, ms: ms);
    }
  }
}

/// Runs that belong together, so a newer rep can call off what an older one still had to do.
final class Pending {
  final List<Run<Object?>> _runs;
  const Pending(this._runs);

  /// Stops the runs. One that has not started yet never does.
  void cancel() {
    for (final run in _runs) {
      run.stop();
    }
  }
}

/// One scene's own actors, drawn over every earlier scene and under the plate and the line.
final class SceneLayer<N> {
  final Cast<N> _cast;
  final Ground ground;
  final int _order;
  final List<Element<N>> _made = [];
  SceneLayer._(this._cast, this.ground, this._order);

  /// Makes an actor of this scene; a higher [z] (below 100) is drawn later. It stays until
  /// [close] unless it is removed before.
  Element<N> make(String name, Actor actor, double z, Pose rest) {
    final element = _cast.make('$name of scene $_order', actor, {
      ...rest,
      'z': _order * 100.0 + z,
    });
    _made.add(element);
    return element;
  }

  /// Takes out everything still here, once the next scene has covered it.
  void close() {
    final at = _cast.now + (_cast.calm ? 0 : groundDelay + washCovers);
    for (final element in _made) {
      element.remove(at: at);
    }
  }
}
