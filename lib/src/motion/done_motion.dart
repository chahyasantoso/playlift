import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

/// The Done screen's timing, in ms from the moment the workout ends.
///
/// The player's controls sink away first, then the panel rises in, its four stats one after
/// another (each count rolls up from 0 as it lands), then Moko's bar fills with the workout's
/// points. On a new level the bar fills to its end, the badge pops, a glow rings it and Moko, and
/// the bar starts again from empty; Back to Library comes last.
const doneOutMs = 280.0;
const panelAt = 160.0;
const panelMs = 460.0;
const statAt = 300.0;
const statGap = 90.0;
const statMs = 420.0;
const barAt = 1000.0;
const barFillMs = 900.0;
const barRestMs = 700.0;
const backAt = 2300.0;
const confettiMs = 2800.0;
const calmMs = 220.0;

/// When stat [i]'s count rolls up from 0.
double statCountAt(int i) => statAt + i * statGap + 140;

/// When a new level is reached: the moment the bar fills.
const levelAt = barAt + barFillMs;

/// The Done screen's moves on [scene]'s engine. One input, `show`, plays it all: Moko's bar
/// filling from [from] to [to], in levels (0.7 to 1.02 crosses into the next level).
MotionInputs doneWith<N>(MotionScene<N> scene, {bool calm = false}) {
  final engine = scene.engine;
  final parts = engine.element(scene.node('play parts'), const {
    'y': 0,
    'opacity': 1,
  });
  final panel = engine.element(scene.node('done panel'), const {
    'y': 30,
    'opacity': 0,
  });
  final stats = [
    for (var i = 0; i < 4; i++)
      engine.element(scene.node('done stat $i'), const {
        'y': 22,
        'opacity': 0,
        'rotateX': -70,
      }),
  ];
  final bar = engine.element(scene.node('level bar'), const {'fill': 0});
  final badge = engine.element(scene.node('level badge'), const {'scale': 1})
    ..lane('pop', mode: LaneMode.add, order: 1);
  final glows = [
    engine.element(scene.node('level glow'), _glowRest),
    engine.element(scene.node('moko glow'), _glowRest),
  ];
  final confetti = engine.element(scene.node('confetti'), const {'burst': 0});
  final back = engine.element(scene.node('done back'), const {
    'y': 16,
    'opacity': 0,
  });

  return {
    'show': (num from, num to) {
      final start = from.toDouble();
      final end = to.toDouble();
      if (calm) {
        parts.run(_fade, (
          to: const <String, double>{'opacity': 0},
          at: 0.0,
          ms: calmMs,
        ));
        panel.run(_fade, (
          to: const <String, double>{'y': 0, 'opacity': 1},
          at: 0.0,
          ms: calmMs,
        ));
        for (final stat in stats) {
          stat.run(_fade, (
            to: const <String, double>{'y': 0, 'opacity': 1, 'rotateX': 0},
            at: 0.0,
            ms: calmMs,
          ));
        }
        bar
          ..cut()
          ..run(_fade, (to: {'fill': end}, at: 0.0, ms: 1.0));
        back.run(_fade, (
          to: const <String, double>{'y': 0, 'opacity': 1},
          at: 0.0,
          ms: calmMs,
        ));
        return;
      }
      parts.run(_fade, (
        to: const <String, double>{'y': 40, 'opacity': 0},
        at: 0.0,
        ms: doneOutMs,
      ));
      panel.run(_rise, (
        to: const <String, double>{'y': 0, 'opacity': 1},
        at: panelAt,
        ms: panelMs,
      ));
      for (final (i, stat) in stats.indexed) {
        stat.run(_rise, (
          to: const <String, double>{'y': 0, 'opacity': 1, 'rotateX': 0},
          at: statAt + i * statGap,
          ms: statMs,
        ));
      }
      confetti.run(_burst, confettiMs);
      final up = end.floor() > start.floor();
      // The bar is out of sight until now: it starts where Moko's points stand, a jump on purpose.
      bar
        ..cut()
        ..run(
          keyframes,
          KeyframesParams(
            stops: [
              Keyframe(at: 0, to: {'fill': start}),
              Keyframe(at: barAt, to: {'fill': start}),
              if (up) ...[
                Keyframe(
                  at: levelAt,
                  to: {'fill': start.floor() + 1.0},
                  ease: Eases.cubicIn,
                ),
                Keyframe(
                  at: levelAt + barRestMs,
                  to: {'fill': end},
                  ease: Eases.cubicOut,
                ),
              ] else
                Keyframe(
                  at: barAt + barFillMs,
                  to: {'fill': end},
                  ease: Eases.cubicInOut,
                ),
            ],
          ),
        );
      if (up) {
        badge.run(
          kick,
          const KickParams(speed: {'scale': 9}, stiffness: 420, damping: 11),
          lane: 'pop',
          at: engine.time().current + levelAt,
        );
        for (final glow in glows) {
          glow.run(keyframes, _glowAt(levelAt));
        }
      }
      back.run(_rise, (
        to: const <String, double>{'y': 0, 'opacity': 1},
        at: up ? levelAt + barRestMs : backAt,
        ms: 360.0,
      ));
    },
  };
}

const _glowRest = <String, double>{'opacity': 0, 'scale': 0.6};

/// A glow ring at [at]: it swells out and fades.
KeyframesParams _glowAt(double at) => KeyframesParams(
  stops: [
    const Keyframe(at: 0, to: _glowRest),
    Keyframe(at: at, to: _glowRest),
    Keyframe(
      at: at + 160,
      to: const <String, double>{'opacity': 1, 'scale': 1},
      ease: Eases.cubicOut,
    ),
    Keyframe(
      at: at + 1100,
      to: const <String, double>{'opacity': 0, 'scale': 1.5},
      ease: Eases.sineOut,
    ),
  ],
);

/// Where a part goes, when it starts and for how long.
typedef _To = ({Map<String, double> to, double at, double ms});

/// From where it is to [_To.to], waiting until [_To.at] and then easing out over [_To.ms].
final _rise = Move<_To>((t, start, go, _) {
  if (t > go.at + go.ms + _hold) return null;
  final from = start.pose;
  final u = ((t - go.at) / go.ms).clamp(0.0, 1.0);
  final e = Eases.cubicOut(u);
  return {
    for (final MapEntry(:key, :value) in go.to.entries)
      key: _lerp(from[key] ?? value, value, e),
  };
}, name: 'rise');

/// The same, eased in and out: for what leaves.
final _fade = Move<_To>((t, start, go, _) {
  if (t > go.at + go.ms + _hold) return null;
  final from = start.pose;
  final u = ((t - go.at) / go.ms).clamp(0.0, 1.0);
  final e = Eases.cubicInOut(u);
  return {
    for (final MapEntry(:key, :value) in go.to.entries)
      key: _lerp(from[key] ?? value, value, e),
  };
}, name: 'fade');

/// The confetti's burst, `burst` running from 0 to 1 over [ms]; at 1 nothing is drawn.
final _burst = Move<double>((t, _, ms, _) {
  if (t > ms + _hold) return null;
  return {'burst': (t / ms).clamp(0.0, 1.0)};
}, name: 'burst');

/// How long a move keeps its end pose after it gets there, so the last frame lands on it.
const _hold = 40.0;

double _lerp(double a, double b, double t) => a + (b - a) * t;

/// The check's entry: the Done screen playing a workout that crosses into a new level, and one
/// that does not.
MotionInputs done<N>(MotionScene<N> scene) => doneWith(scene);
