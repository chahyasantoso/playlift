import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';

import 'actor.dart';
import 'cast.dart';
import 'scene.dart';

const _floor = 196.0;
const _plateRadius = 84.0;
const _slabs = 3;

/// The numbers of the stack, standing and at the bottom of the rep.
typedef _Stack = ({
  double height,
  double gap,
  double widen,
  double sag,
  double squash,
});

const _Stack _standing = (height: 44, gap: 26, widen: 1, sag: 0, squash: 0);
const _Stack _deep = (height: 30, gap: 3, widen: 1.16, sag: 22, squash: .12);

const _downMs = 820.0;
const _down = SpringOptions(stiffness: 62, damping: 15);
const _drive = SpringOptions(stiffness: 230, damping: 20);
const _plateDrive = SpringOptions(stiffness: 230, damping: 13);
const _flightMs = 780.0;

double _plateY(_Stack stack) =>
    _floor +
    stack.sag -
    _slabs * (stack.height + stack.gap) -
    _plateRadius * (1 - stack.squash);

Pose _slabPose(int i, _Stack stack) => {
  'x': 0,
  'y':
      _floor +
      stack.sag -
      (i + 1) * stack.gap -
      i * stack.height -
      stack.height / 2,
  'w': (292 - i * 56) * stack.widen,
  'h': stack.height,
  'rotate': 0,
};

/// A press: the plate weighs on a stack of slabs, which sinks under it and drives it up. The line
/// is the floor.
final class PressScene<N> implements SetScene {
  final Cast<N> _cast;
  final SceneLayer<N> _layer;
  final List<Element<N>> _stack = [];
  late final Element<N> _ground;
  List<Pending> _ahead = const [];

  PressScene(this._cast, {required Ground ground, required int set})
    : _layer = _cast.open(ground) {
    final now = _cast.now;
    showNumber(
      _layer,
      set,
      place: const {'x': 0, 'y': -96},
      from: const {'x': 0, 'y': 720},
      at: now + 480,
    );
    _ground =
        _layer.make('floor', FloorActor(ground), 5, const {'y': 1000, 'sag': 0})
          ..run(
            springTo,
            const SpringToParams(to: {'y': _floor}, stiffness: 90, damping: 18),
            at: now + 380,
          );
    for (var i = 0; i < _slabs; i++) {
      final standing = _slabPose(i, _standing);
      _stack.add(
        _layer.make('slab $i', SlabActor(i), 10.0 + i, {
          ...standing,
          'y': 860,
          'rotate': i.isEven ? 14 : -14,
        })..run(
          springTo,
          SpringToParams(to: standing, stiffness: 190, damping: 21),
          at: now + 130 + i * 70,
        ),
      );
    }
    _cast.plate
      ..turn(on: true)
      ..run(
        arc,
        ArcParams(
          to: {'x': 0, 'y': _plateY(_standing), 'r': _plateRadius},
          ms: _flightMs,
          height: 120,
        ),
      )
      ..run(springTo, const SpringToParams(to: {'lean': 0}));
    _cast.line.run(
      springTo,
      const SpringToParams(
        to: {
          'x': 900,
          'y': _floor,
          'rotate': 180,
          'length': 1800,
          'span': 1800,
          'width': 10,
          'curl': 0,
          'drain': 0,
          'sag': 0,
          'wave': 0,
        },
        wrap: {'rotate': 360},
        stiffness: 80,
        damping: 17,
      ),
    );
    _land(now + _flightMs);
  }

  /// The plate's weight arrives on the stack at clock time [at].
  void _land(double at) {
    KickParams knock(Pose speed, Pose rest) =>
        KickParams(speed: speed, rest: rest, stiffness: 260, damping: 17);
    _ahead = [
      _cast.plate.run(
        kick,
        knock(
          const {'y': 330, 'squash': 2.2},
          {'y': _plateY(_standing), 'squash': 0},
        ),
        at: at,
      ),
      Pending([
        for (final (i, slab) in _stack.indexed)
          slab.run(
            kick,
            knock(const {'y': 330}, {'y': _slabPose(i, _standing)['y']!}),
            at: at,
          ),
        for (final floor in [_cast.line, _ground])
          floor.run(kick, knock(const {'sag': 260}, const {'sag': 0}), at: at),
      ]),
    ];
  }

  @override
  void rep() {
    for (final pending in _ahead) {
      pending.cancel();
    }
    final now = _cast.now;
    _pose(_deep, _down, plate: _down, at: now);
    _ahead = _pose(_standing, _drive, plate: _plateDrive, at: now + _downMs);
  }

  /// Springs the plate, the stack and the floor to [stack], from clock time [at].
  List<Pending> _pose(
    _Stack stack,
    SpringOptions spring, {
    required SpringOptions plate,
    required double at,
  }) => [
    _cast.plate.run(
      springTo,
      SpringToParams(
        to: {
          'x': 0,
          'y': _plateY(stack),
          'r': _plateRadius,
          'squash': stack.squash,
        },
        spring: plate,
      ),
      at: at,
    ),
    Pending([
      for (final (i, slab) in _stack.indexed)
        slab.run(
          springTo,
          SpringToParams(to: _slabPose(i, stack), spring: spring),
          at: at,
        ),
      for (final floor in [_cast.line, _ground])
        floor.run(
          springTo,
          SpringToParams(to: {'sag': stack.sag}, spring: spring),
          at: at,
        ),
    ]),
  ];

  @override
  void leave() {
    final now = _cast.now;
    for (final pending in _ahead) {
      pending.cancel();
    }
    // The plate pushes off, and the slabs topple under it.
    for (final (i, slab) in _stack.indexed) {
      slab.removeWith(
        throwOut,
        ThrowOutParams(
          vx: i.isEven ? 150 : -170,
          vy: 160,
          ms: 1300,
          gravity: 2300,
          spin: i.isEven ? 60 : -75,
          fade: false,
        ),
        at: now + (_slabs - 1 - i) * 50,
      );
    }
    _ground.removeWith(
      easeTo,
      const EaseToParams(to: {'y': 1000}, ms: 560, ease: Eases.cubicIn),
      at: now + 120,
    );
    _layer.close();
  }
}
