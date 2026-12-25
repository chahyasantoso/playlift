import 'package:gerak/moves.dart';

import 'actor.dart';
import 'cast.dart';
import 'scene.dart';

const _floor = 196.0;
const _beam = 66.0;
const _sag = 30.0;
const _plateRadius = 104.0;
const _plateY = _beam + _sag - _plateRadius;
const _posts = [-158.0, 158.0];
const _postWidth = 46.0;
const _tremble = 'tremble';
const _landMs = 720.0;

/// A hold: the line is a beam between two posts, bending under the plate and trembling with it for
/// as long as it is held.
final class HoldScene<N> implements SetScene {
  final Cast<N> _cast;
  final SceneLayer<N> _layer;
  late final List<Pending> _held;

  HoldScene(this._cast, {required Ground ground, required int set})
    : _layer = _cast.open(ground) {
    final now = _cast.now;
    showNumber(
      _layer,
      set,
      place: const {'x': 0, 'y': -70},
      from: const {'x': 0, 'y': -900},
      at: now + 420,
    );
    _layer
        .make('floor', FloorActor(ground), 5, const {'y': 1000, 'sag': 0})
        .run(
          springTo,
          const SpringToParams(to: {'y': _floor}, stiffness: 90, damping: 18),
          at: now + 320,
        );
    for (final (i, x) in _posts.indexed) {
      const height = _floor - _beam + 40;
      _layer
          .make('post $i', SlabActor(i + 1), 4, {
            'x': x,
            'y': 900,
            'w': _postWidth,
            'h': height,
            'rotate': 0,
          })
          .run(
            springTo,
            const SpringToParams(
              to: {'y': _beam + height / 2},
              stiffness: 150,
              damping: 17,
            ),
            at: now + 200 + i * 90,
          );
    }
    _cast.plate
      ..turn(on: true)
      ..run(
        arc,
        const ArcParams(
          to: {'x': 0, 'y': _plateY, 'r': _plateRadius},
          ms: _landMs,
          height: 110,
        ),
      )
      ..run(springTo, const SpringToParams(to: {'lean': 0, 'squash': 0}));
    _cast.line.run(
      springTo,
      const SpringToParams(
        to: {
          'x': 900,
          'y': _beam,
          'rotate': 180,
          'length': 1800,
          'span': 1800,
          'width': 13,
          'curl': 0,
          'drain': 0,
          'sag': _sag,
          'wave': 0,
        },
        wrap: {'rotate': 360},
        stiffness: 80,
        damping: 12,
      ),
    );
    const shake = 170.0;
    _held = [
      _cast.plate.run(
        oscillate,
        const OscillateParams(by: {'y': 1.8}, ms: shake),
        lane: _tremble,
        at: now + _landMs + 500,
      ),
      Pending([
        _cast.line.run(
          oscillate,
          const OscillateParams(by: {'sag': 1.8}, ms: shake),
          lane: _tremble,
          at: now + _landMs + 500,
        ),
      ]),
    ];
  }

  /// A hold has no reps.
  @override
  void rep() {}

  @override
  void leave() {
    for (final pending in _held) {
      pending.cancel();
    }
    _cast.plate.release(_tremble, ms: 160);
    _cast.line.release(_tremble, ms: 160);
    _layer.close();
  }
}
