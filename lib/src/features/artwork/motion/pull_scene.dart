import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';

import 'actor.dart';
import 'cast.dart';
import 'scene.dart';
import 'tether.dart';

typedef Spot = ({double x, double y});

/// Where the bands are fixed and how far apart, and where the plate is before the pull and at the
/// end of it. The bands leave past the sides or the top, so none runs under the title.
enum Pull {
  up(
    anchor: (x: -330, y: 128),
    apart: (x: 0, y: 46),
    reach: (x: -28, y: 74),
    pulled: (x: 84, y: -70),
  ),
  side(
    anchor: (x: 330, y: -30),
    apart: (x: 0, y: 66),
    reach: (x: 42, y: 24),
    pulled: (x: -86, y: -8),
  ),
  down(
    anchor: (x: 20, y: -420),
    apart: (x: 84, y: 0),
    reach: (x: 14, y: -72),
    pulled: (x: -8, y: 78),
  );

  final Spot anchor;
  final Spot apart;
  final Spot reach;
  final Spot pulled;

  const Pull({
    required this.anchor,
    required this.apart,
    required this.reach,
    required this.pulled,
  });

  /// The way the pull goes, in degrees.
  double get angle =>
      math.atan2(pulled.y - reach.y, pulled.x - reach.x) * 180 / math.pi;
}

const _reachRadius = 82.0;
const _pulledRadius = 112.0;

/// How long the bands are at rest, near enough, for how thick they are.
const _slack = 350.0;

/// The bands beside the line, by their place from it.
const _sides = [-2, -1, 1, 2];

const _holdMs = 620.0;
const _tug = SpringOptions(stiffness: 210, damping: 19);
const _giveBack = SpringOptions(stiffness: 74, damping: 12);

/// A pull: the plate is pulled against a fan of bands, which twang when it lets go. The line is the
/// middle band.
final class PullScene<N> implements SetScene {
  final Cast<N> _cast;
  final SceneLayer<N> _layer;
  final Pull _pull;
  final Map<int, Element<N>> _bands = {};
  List<Pending> _ahead = const [];

  late final Pose _reach = {
    'x': _pull.reach.x,
    'y': _pull.reach.y,
    'r': _reachRadius,
    'squash': 0,
  };
  late final Pose _pulled = {
    'x': _pull.pulled.x,
    'y': _pull.pulled.y,
    'r': _pulledRadius,
    'squash': 0,
  };

  PullScene(this._cast, this._pull, {required Ground ground, required int set})
    : _layer = _cast.open(ground) {
    final now = _cast.now;
    showNumber(
      _layer,
      set,
      place: const {'x': 0, 'y': -8},
      from: {'x': _pull.anchor.x * 2.4, 'y': _pull.anchor.y * 2.4},
      at: now + 420,
    );
    _cast.plate
      ..turn(on: true)
      ..run(
        arc,
        ArcParams(
          to: {'x': _pull.reach.x, 'y': _pull.reach.y, 'r': _reachRadius},
          ms: 700,
          height: 90,
        ),
      )
      ..run(springTo, SpringToParams(to: {'lean': _pull.angle}));
    _cast.line
      ..run(tether, _tie(0, ms: 760))
      ..run(
        springTo,
        const SpringToParams(
          to: {'curl': 0, 'drain': 0, 'sag': 0},
          stiffness: 60,
          damping: 13,
        ),
      );
    for (final side in _sides) {
      final far = _anchorOf(side, reach: 3);
      _bands[side] = _layer.make(
        'band $side',
        BandActor(side),
        20.0 - side.abs(),
        {
          'x': far.x,
          'y': far.y,
          'rotate': _pull.angle + 180,
          'length': 3000,
          'width': 30,
          'span': 1,
          'wave': 0,
        },
      )..run(tether, _tie(side, ms: 620), at: now + 200 + side.abs() * 80);
    }
    _ahead = [_twang(now + 820)];
  }

  /// Where the band [side] places from the line is fixed, [reach] times as far out.
  Spot _anchorOf(int side, {double reach = 1}) => (
    x: _pull.anchor.x * reach + side * _pull.apart.x,
    y: _pull.anchor.y * reach + side * _pull.apart.y,
  );

  TetherParams _tie(int side, {required double ms}) {
    final anchor = _anchorOf(side);
    return TetherParams(
      target: _cast.plate.element,
      anchorX: anchor.x,
      anchorY: anchor.y,
      offset: _pull.apart.y == 0 ? 0 : side * 7,
      width: 40,
      slack: _slack,
      ms: ms,
    );
  }

  @override
  void rep() {
    for (final pending in _ahead) {
      pending.cancel();
    }
    final release = _cast.now + _holdMs;
    _cast.plate
      ..run(springTo, SpringToParams(to: _pulled, spring: _tug))
      ..run(kick, _stretch(-1.7));
    _ahead = [
      _cast.plate.run(
        springTo,
        SpringToParams(to: _reach, spring: _giveBack),
        at: release,
      ),
      _twang(release),
    ];
  }

  /// Stretches the plate along the pull for a moment.
  KickParams _stretch(double speed) => KickParams(
    speed: {'squash': speed},
    rest: const {'squash': 0},
    stiffness: 240,
    damping: 15,
  );

  /// Lets every band swing from clock time [at].
  Pending _twang(double at) => Pending([
    for (final (i, band) in [_cast.line, ..._bands.values].indexed)
      band.run(
        kick,
        KickParams(
          speed: {'wave': i.isEven ? 520 : -470},
          rest: const {'wave': 0},
          stiffness: 620,
          damping: 6.5,
        ),
        at: at,
      ),
  ]);

  @override
  void leave() {
    for (final pending in _ahead) {
      pending.cancel();
    }
    // The bands let go of the plate and snap back to where they are fixed.
    for (final MapEntry(key: side, value: band) in _bands.entries) {
      final far = _anchorOf(side, reach: 2.4);
      band.removeWith(
        easeTo,
        EaseToParams(
          to: {'x': far.x, 'y': far.y},
          ms: 520,
          ease: Eases.cubicIn,
        ),
        at: _cast.now + side.abs() * 45,
      );
    }
    _layer.close();
  }
}
