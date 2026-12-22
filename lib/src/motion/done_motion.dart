import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

import 'moves.dart' show jumpTo;

/// How long the big button shows its ✓ once the workout ends, before the Done screen starts: the
/// face swap (`faceMs`) and a beat more.
const doneHoldMs = 750.0;

/// The Done screen's timing, in ms from the moment it starts, [doneHoldMs] after the workout
/// ends.
///
/// The player's controls sink away first, then the panel rises in, its stats one after
/// another (each count rolls up from 0 as it lands), then Moko's bar fills with the workout's
/// points. On a new level the bar fills to its end, the badge pops, a glow rings it and Moko, and
/// the bar starts again from empty; Back to Library comes last.
const doneOutMs = 280.0;
const panelAt = 160.0;
const panelMs = 460.0;
const statAt = 300.0;
const statGap = 90.0;

/// The most stats there are: time, sets, reps, time held and exercises done.
const maxStats = 5;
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

/// When the new level is a new form, Moko evolves after the level pops: a flash swells over it,
/// the new form is swapped in at its peak and turns round once into place as the flash clears,
/// and the form's name drops in above it. Back to Library waits for it.
const evolveAt = levelAt + 260;
const flashUpMs = 240.0;
const flashDownMs = 560.0;
const evolveTurnMs = 1100.0;

/// The moment the new form takes the old one's place, under the flash.
const swapAt = evolveAt + flashUpMs;

/// When the form's name drops in, and when Back to Library comes after an evolution.
const evolveNameAt = swapAt + 200;

/// When the line under Done's subtitle rises with a new best, when Moko didn't evolve.
const bestNameAt = barAt + 200;
const evolveBackAt = swapAt + evolveTurnMs + 200;

/// When Undo (of the last Done) comes in above the stats.
const undoAt = 420.0;

/// The Done screen's moves on [scene]'s engine. One input, `show`, plays it all: Moko's bar
/// filling from `from` to `to`, in levels (0.7 to 1.02 crosses into the next level), with
/// `evolve` 1 Moko evolving into its next form, and with `undo` 1 Undo over the stats, which
/// `undo gone` fades out. `hide` takes it all back: the panel sinks and the controls return.
MotionInputs doneWith<N>(MotionScene<N> scene) {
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
    for (var i = 0; i < maxStats; i++)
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
  const undoRest = <String, double>{'y': 12, 'opacity': 0};
  final undo = engine.element(scene.node('done undo'), undoRest);
  final evolve = engine.element(scene.node('moko evolve'), _evolveRest);
  final layers = [
    for (final (name, rest) in _layers)
      engine.element(scene.node(name), {'opacity': rest}),
  ];
  final name = engine.element(scene.node('evolve name'), const {
    'y': -24,
    'opacity': 0,
  });

  return {
    'hide': () {
      final ms = scene.calm ? calmMs : doneOutMs;
      void go(GerakElement<N> element, Pose to) =>
          element.run(_fade, (to: {...to}, at: 0.0, ms: ms));
      go(parts, const {'y': 0, 'opacity': 1});
      go(panel, const {'y': 30, 'opacity': 0});
      for (final stat in stats) {
        go(stat, const {'y': 22, 'opacity': 0, 'rotateX': -70});
      }
      go(back, const {'y': 16, 'opacity': 0});
      go(undo, undoRest);
      go(name, const {'y': -24, 'opacity': 0});
      // Confetti still in the air goes with the screen that drew it.
      confetti
        ..cut()
        ..run(jumpTo, const <String, double>{'burst': 0});
    },
    'undo gone': () => undo.run(_fade, (
      to: const <String, double>{'opacity': 0},
      at: 0.0,
      ms: scene.calm ? calmMs : doneOutMs,
    )),
    'show': (num from, num to, [num evolves = 0, num best = 0, num undoes = 0]) {
      if (undoes > 0) {
        undo.run(scene.calm ? _fade : _rise, (
          to: const <String, double>{'y': 0, 'opacity': 1},
          at: scene.calm ? 0.0 : undoAt,
          ms: scene.calm ? calmMs : statMs,
        ));
      }
      final start = from.toDouble();
      final end = to.toDouble();
      final evolving = evolves > 0;
      final beaten = best > 0;
      if (scene.calm) {
        if (evolving) {
          evolve.run(_fade, (
            to: const <String, double>{'form': 1, 'turn': 1},
            at: 0.0,
            ms: 1.0,
          ));
        }
        if (evolving || beaten) {
          name.run(_fade, (
            to: const <String, double>{'y': 0, 'opacity': 1},
            at: 0.0,
            ms: calmMs,
          ));
        }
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
          KickParams(speed: const {'scale': 9}, spring: _popSpring),
          lane: 'pop',
          at: engine.time().current + levelAt,
        );
        for (final glow in glows) {
          glow.run(keyframes, _glowAt(levelAt));
        }
      }
      if (evolving) {
        evolve.run(keyframes, _evolving);
        for (final (i, layer) in layers.indexed) {
          layer.run(keyframes, _layerStops[i]);
        }
        name.run(_rise, (
          to: const <String, double>{'y': 0, 'opacity': 1},
          at: evolveNameAt,
          ms: 520.0,
        ));
      } else if (beaten) {
        // A best beaten (with no new form) rises once the stats have landed.
        name.run(_rise, (
          to: const <String, double>{'y': 0, 'opacity': 1},
          at: bestNameAt,
          ms: 520.0,
        ));
      }
      back.run(_rise, (
        to: const <String, double>{'y': 0, 'opacity': 1},
        at: evolving
            ? evolveBackAt
            : up
            ? levelAt + barRestMs
            : backAt,
        ms: 360.0,
      ));
    },
  };
}

/// The badge's pop on a new level: quick, with plenty of ring.
final _popSpring = SpringOptions.feel(ms: 305, bounce: 0.73);

const _glowRest = <String, double>{'opacity': 0, 'scale': 0.6};

/// Moko before it evolves: the old form, facing front. `form` goes from 0 to 1 when the new form
/// takes its place, and `turn` runs from 0 to 1 as it turns once into place.
const _evolveRest = <String, double>{'form': 0, 'turn': 0};

/// The evolution: the form swaps at the flash's peak, then turns round once, slowing into place.
final _evolving = KeyframesParams(
  stops: [
    const Keyframe(at: 0, to: _evolveRest),
    const Keyframe(at: swapAt - 1, to: _evolveRest),
    const Keyframe(at: swapAt, to: <String, double>{'form': 1, 'turn': 0}),
    Keyframe(
      at: swapAt + evolveTurnMs,
      to: const <String, double>{'form': 1, 'turn': 1},
      ease: Eases.cubicOut,
    ),
  ],
);

/// How long the 2.5D Moko's turn frames and its rigged parts cross over, once it faces front.
const _crossMs = 160.0;

/// The evolution's three layers and their opacity at rest: the flash over Moko, Moko's rigged
/// parts (faded out under the flash, so the old form never jumps into the new one in sight), and
/// the 2.5D Moko's turn frames (shown while it turns, then crossing back to the rigged parts).
const _layers = [
  ('evolve flash', 0.0),
  ('evolve rig', 1.0),
  ('evolve turn', 0.0),
];

/// Each layer's opacity through the evolution, in [_layers]' order.
final _layerStops = [
  KeyframesParams(
    stops: [
      const Keyframe(at: 0, to: {'opacity': 0}),
      const Keyframe(at: evolveAt, to: {'opacity': 0}),
      Keyframe(at: swapAt, to: const {'opacity': 1}, ease: Eases.cubicIn),
      Keyframe(
        at: swapAt + flashDownMs,
        to: const {'opacity': 0},
        ease: Eases.sineOut,
      ),
    ],
  ),
  KeyframesParams(
    stops: [
      const Keyframe(at: 0, to: {'opacity': 1}),
      const Keyframe(at: evolveAt, to: {'opacity': 1}),
      Keyframe(at: swapAt, to: const {'opacity': 0}, ease: Eases.cubicIn),
      const Keyframe(at: swapAt + evolveTurnMs, to: {'opacity': 0}),
      Keyframe(
        at: swapAt + evolveTurnMs + _crossMs,
        to: const {'opacity': 1},
        ease: Eases.sineInOut,
      ),
    ],
  ),
  KeyframesParams(
    stops: [
      const Keyframe(at: 0, to: {'opacity': 0}),
      const Keyframe(at: swapAt - 1, to: {'opacity': 0}),
      const Keyframe(at: swapAt, to: {'opacity': 1}),
      const Keyframe(at: swapAt + evolveTurnMs, to: {'opacity': 1}),
      Keyframe(
        at: swapAt + evolveTurnMs + _crossMs,
        to: const {'opacity': 0},
        ease: Eases.sineInOut,
      ),
    ],
  ),
];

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
