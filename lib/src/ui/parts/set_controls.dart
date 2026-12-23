import 'dart:math' as math;

import 'package:gerak/moves.dart' show Eases;
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../domain/session.dart';
import '../../look/look.dart';
import '../../motion/player_stage.dart';
import '../../state/player_controller.dart';
import 'rolling_number.dart';

/// How long the big button takes to change face (Play, Done, the rest ring), in ms.
const faceMs = 400;

/// How big the Done button is, the rest ring round it, and the − and + buttons, in px.
const doneButtonSize = 104.0;
const restRingSize = 150.0;
const nudgeSize = 52.0;

/// How tall the row under the ring is, where Undo shows during a rest, in px: it keeps its
/// height when Undo is hidden, so nothing below moves.
const undoRowHeight = 40.0;

/// How wide the set's clock is, and Undo beside it during a set, in px.
const clockWidth = 64.0;
const heldWidth = 84.0;
const undoWidth = 84.0;

/// The set's controls: − and + round the big button, and under it a row that changes with the
/// set.
///
/// The big button is ▶ Play before an exercise's first set, Done (with the reps it will log)
/// while a set plays, and the rest ring after a set. Before and during a set − and + change its
/// reps; during a rest they change the rest by ten seconds. The row under the button is Log 12
/// before Play (a set done already), the set's clock and Undo (taking Play back) during a set, and
/// Undo (taking the set back) during a rest.
///
/// For a timed exercise Play first counts down the time to get in place, then Done counts the hold
/// down inside a ring of its own, and − and + change it by five seconds.
class SetControls extends StatelessWidget {
  const SetControls({super.key});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final player = context.watch<PlayerController>();
    final session = player.session;
    final phase = session.phase;
    final resting = phase == Phase.resting;
    final finished = phase == Phase.finished;
    final playing = session.playing;
    // Once it is over, as they were for its last exercise, while they sink away.
    final timed = session.exercise(playing ?? player.faces.last).timed;
    final goal = playing == null ? 0 : session.goalFor(playing);
    final goalText = countText(goal, timed: timed);
    // During a rest or for a hold, by how much; otherwise what they change.
    String caption(String sign) => resting
        ? '$sign${restStep}s'
        : timed
        ? '$sign${holdStep}s'
        : look.loud('reps');
    String label(String more, String one) => resting
        ? '$restStep seconds $more rest'
        : timed
        ? '$holdStep seconds $more'
        : one;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _Nudge(
              by: -1,
              enabled: !finished,
              caption: caption('−'),
              label: label('less', 'One rep fewer'),
            ),
            const SizedBox(width: 14),
            // Keyed outside the button, so the guide finds its centre without a key that moves
            // between the button's faces.
            KeyedSubtree(
              key: context.read<PlayerStage>().buttonKey,
              child: const _BigButton(),
            ),
            const SizedBox(width: 14),
            _Nudge(
              by: 1,
              enabled: !finished,
              caption: caption('+'),
              label: label('more', 'One rep more'),
            ),
          ],
        ),
        SizedBox(
          height: undoRowHeight,
          child: Center(
            child: switch (phase) {
              Phase.ready => SmallAction(
                id: 'log',
                label: 'Log a set of $goalText done already',
                icon: Icons.playlist_add_check,
                text: look.loud('Log $goalText'),
                onTap: player.log,
              ),
              Phase.working => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!player.gettingReady) ...[
                    _SetClock(held: timed),
                    const SizedBox(width: 8),
                  ],
                  // A set width, so the clock beside it stays put when a look's letters differ.
                  SizedBox(
                    width: undoWidth,
                    child: SmallAction(
                      id: 'undo',
                      label: 'Undo Play',
                      icon: Icons.undo,
                      text: look.loud('Undo'),
                      onTap: player.undo,
                    ),
                  ),
                ],
              ),
              Phase.resting => SmallAction(
                id: 'undo',
                label: 'Undo the set',
                icon: Icons.undo,
                text: look.loud('Undo'),
                onTap: player.undo,
              ),
              Phase.finished => const SizedBox.shrink(),
            },
          ),
        ),
      ],
    );
  }
}

/// A small text button: Log 12 or Undo in the row under the big button, and Undo on Done.
class SmallAction extends StatelessWidget {
  final String id;
  final String label;
  final IconData icon;
  final String text;
  final VoidCallback onTap;

  const SmallAction({
    super.key,
    required this.id,
    required this.label,
    required this.icon,
    required this.text,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey<String>(id),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: look.dim),
              const SizedBox(width: 6),
              Text(
                text,
                style: look.body.copyWith(
                  color: look.dim,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// How long the set playing now has run, as minutes and seconds, the seconds rolling; with [held],
/// how long it has been held.
class _SetClock extends StatelessWidget {
  final bool held;

  const _SetClock({required this.held});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final stage = context.read<PlayerStage>();
    final style = look.body.copyWith(
      color: look.ink,
      fontSize: 13,
      fontWeight: FontWeight.w700,
    );
    // A set size, so the clock stays put when a look's letters differ.
    return SizedBox(
      width: held ? heldWidth : clockWidth,
      height: 20,
      child: Moved(
        node: stage.node('set time'),
        builder: (context, pose, _) {
          final secs = math.max(0, ((pose['ms'] ?? 0) / 1000).floor());
          return Opacity(
            opacity: (pose['opacity'] ?? 1).clamp(0.0, 1.0),
            child: Semantics(
              label: 'Set time ${secs ~/ 60} minutes ${secs % 60} seconds',
              excludeSemantics: true,
              child: Row(
                key: const ValueKey<String>('set clock'),
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (!held) ...[
                    Icon(Icons.timer_outlined, size: 15, color: look.dim),
                    const SizedBox(width: 4),
                  ],
                  RollingClock(secs, style: style),
                  if (held)
                    Text(
                      look.loud(' held'),
                      style: style.copyWith(color: look.dim),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// − or +, with what it changes under it.
class _Nudge extends StatelessWidget {
  final int by;
  final bool enabled;
  final String caption;
  final String label;

  const _Nudge({
    required this.by,
    required this.enabled,
    required this.caption,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final player = context.read<PlayerController>();
    final stage = context.read<PlayerStage>();
    // It dims on the engine, on a node of its own, as the rest of the controls move.
    return EasedValue<double>(
      engine: stage.engine,
      value: enabled ? 1 : 0.35,
      lerp: (a, b, t) => a + (b - a) * t,
      ms: faceMs.toDouble(),
      reduced: stage.reduced,
      name: 'nudge $by',
      builder: (context, opacity, child) =>
          Opacity(opacity: opacity, child: child),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            button: true,
            enabled: enabled,
            label: label,
            excludeSemantics: true,
            child: GestureDetector(
              key: ValueKey<String>(by < 0 ? 'minus' : 'plus'),
              behavior: HitTestBehavior.opaque,
              onTap: enabled ? () => player.nudge(by) : null,
              child: Container(
                width: nudgeSize,
                height: nudgeSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: look.surface,
                ),
                child: Icon(
                  by < 0 ? Icons.remove : Icons.add,
                  color: look.ink,
                  size: 24,
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(caption, style: look.caption),
        ],
      ),
    );
  }
}

/// The big button: ▶ Play before a set, Done during it, and the rest ring round it while you
/// rest: the ring drains as the rest runs out, and dragging round it skips ahead. A hold has a ring
/// too, draining as it is held, which can't be dragged. Its face changes with a quick fade and grow.
///
/// What wraps the fill and face stays the same in every phase, so they keep their state and ease
/// from one face to the next rather than start afresh: the tap target's key changes on a leaf
/// over the face, and the rest ring's drag handle is always there, live only while resting.
class _BigButton extends StatelessWidget {
  const _BigButton();

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final player = context.watch<PlayerController>();
    final stage = context.read<PlayerStage>();
    final session = player.session;
    final playing = session.playing;
    final phase = session.phase;
    final ready = phase == Phase.ready;
    final resting = phase == Phase.resting;
    final finished = phase == Phase.finished;
    final timed = session.current?.timed ?? false;
    final goal = playing == null ? 0 : session.goalFor(playing);
    final gettingReady = player.gettingReady;
    final holding = phase == Phase.working && timed && !gettingReady;
    final rest = session.restSeconds.toDouble();

    final shape = switch (look.button) {
      ButtonShape.round => const CircleBorder(),
      ButtonShape.squircle => RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(doneButtonSize * 0.36),
      ),
    };

    final label = look.body.copyWith(
      color: look.onAccent,
      fontSize: 11,
      fontWeight: FontWeight.w700,
    );

    final Widget face = switch (phase) {
      Phase.ready => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.play_arrow_rounded, size: 48, color: look.onAccent),
          Text(look.loud('Play'), style: label),
        ],
      ),
      Phase.working when timed => Moved(
        node: stage.node('hold time'),
        builder: (context, pose, _) {
          final ms = pose['ms'] ?? 0;
          return gettingReady
              ? _Countdown(
                  over: 'Get ready',
                  seconds: math.max(1, (-ms / 1000).ceil()),
                  size: 40,
                  under: 'Tap to start',
                  style: label,
                )
              : _Countdown(
                  over: 'Done',
                  seconds: (goal - ms / 1000).ceil().clamp(0, goal),
                  size: 32,
                  under: 'left',
                  style: label,
                );
        },
      ),
      Phase.working => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(look.loud('Done'), style: label),
          RollingNumber(
            goal,
            digits: 2,
            style: look.display.copyWith(fontSize: 40, color: look.onAccent),
          ),
        ],
      ),
      Phase.resting => Moved(
        node: stage.ring,
        builder: (context, pose, _) =>
            _RestLeft(seconds: ((pose['left'] ?? 1) * rest).ceil(), look: look),
      ),
      Phase.finished => Icon(Icons.check, size: 44, color: look.dim),
    };

    final button = Moved(
      node: stage.node('done button'),
      child: Semantics(
        button: true,
        enabled: !resting && !finished,
        label: switch (phase) {
          Phase.ready when timed => 'Play: get ready, then hold',
          Phase.ready => 'Play: start the set',
          Phase.working when gettingReady => 'Start the hold now',
          Phase.working when timed => 'Done: stop, and log the time held',
          Phase.working => 'Done: log a set of $goal reps',
          Phase.resting => 'Resting',
          Phase.finished => 'Workout done',
        },
        excludeSemantics: true,
        child: GestureDetector(
          key: const ValueKey<String>('big button'),
          behavior: HitTestBehavior.opaque,
          onTap: switch (phase) {
            Phase.ready => player.play,
            Phase.working when gettingReady => player.play,
            Phase.working => player.done,
            _ => null,
          },
          child: Stack(
            alignment: Alignment.center,
            children: [
              // The fill and the face change on the engine, as the rest of the button moves.
              EasedValue.color(
                engine: stage.engine,
                value: resting || finished ? look.surface : look.accent,
                ms: faceMs.toDouble(),
                ease: Eases.cubicOut,
                reduced: stage.reduced,
                name: 'done fill',
                builder: (context, fill, child) => Container(
                  width: doneButtonSize,
                  height: doneButtonSize,
                  decoration: ShapeDecoration(shape: shape, color: fill),
                  alignment: Alignment.center,
                  child: child,
                ),
                child: GerakSwitcher(
                  engine: stage.engine,
                  ms: faceMs.toDouble(),
                  ease: Eases.cubicOut,
                  enter: const {'opacity': 0, 'scale': 0.6},
                  out: const {'opacity': 0, 'scale': 0.6},
                  reduced: stage.reduced,
                  name: 'done face',
                  child: KeyedSubtree(
                    key: ValueKey<Object>((phase, gettingReady)),
                    child: face,
                  ),
                ),
              ),
              // What a tap finds: play, start (a hold, at once) or done. A leaf, so changing its key leaves the fill
              // and face as they are.
              Positioned.fill(
                child: ColoredBox(
                  key: ValueKey<String>(
                    ready
                        ? 'play'
                        : gettingReady
                        ? 'start'
                        : 'done',
                  ),
                  color: const Color(0x00000000),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final ring = SizedBox.square(
      dimension: restRingSize,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (resting || holding)
            Positioned.fill(
              child: Moved(
                node: stage.ring,
                builder: (context, pose, _) => CustomPaint(
                  painter: RestRingPainter(
                    left: pose['left'] ?? 1,
                    look: look,
                    held: holding,
                  ),
                ),
              ),
            ),
          KeyedSubtree(
            key: const ValueKey<String>('button in ring'),
            child: button,
          ),
        ],
      ),
    );
    // While resting the whole ring, centre included, is the handle: dragging round it sets how
    // much rest is gone, clockwise from the top, and only ever forward. It is always there, so
    // the button inside keeps its state from one phase to the next.
    return GestureDetector(
      key: const ValueKey<String>('rest ring'),
      behavior: resting ? HitTestBehavior.opaque : HitTestBehavior.deferToChild,
      onPanUpdate: !resting
          ? null
          : (details) {
              const c = Offset(restRingSize / 2, restRingSize / 2);
              final d = details.localPosition - c;
              if (d.distance < 12) return;
              var gone = math.atan2(d.dx, -d.dy) / (2 * math.pi);
              if (gone < 0) gone += 1;
              context.read<PlayerController>().skipRest(1 - gone);
            },
      child: ring,
    );
  }
}

/// A hold's countdown, or the one to get in place for it, on the big button: the [seconds] left
/// between what a tap does and what they are.
class _Countdown extends StatelessWidget {
  final String over;
  final int seconds;
  final double size;
  final String under;
  final TextStyle style;

  const _Countdown({
    required this.over,
    required this.seconds,
    required this.size,
    required this.under,
    required this.style,
  });

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(look.loud(over), style: style),
        Text(
          seconds < 60 ? '$seconds' : clockText(seconds),
          style: look.display.copyWith(
            fontSize: size,
            color: look.onAccent,
            height: 1.1,
          ),
        ),
        // Low in the round button, where there is less room.
        Text(look.loud(under), style: style.copyWith(fontSize: 9.5)),
      ],
    );
  }
}

class _RestLeft extends StatelessWidget {
  final int seconds;
  final Look look;

  const _RestLeft({required this.seconds, required this.look});

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        '$seconds',
        style: look.display.copyWith(fontSize: 32, color: look.ink),
      ),
      Text(look.loud('Rest'), style: look.caption),
    ],
  );
}

/// The rest ring: the track, the arc of rest [left], clockwise from the top, and a knob at its end to
/// drag. A hold's ([held]) has no knob.
class RestRingPainter extends CustomPainter {
  final double left;
  final Look look;
  final bool held;

  RestRingPainter({required this.left, required this.look, this.held = false});

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 8.0;
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 10;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = look.line
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    final gone = 1 - left;
    final start = -math.pi / 2 + gone * 2 * math.pi;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      start,
      left * 2 * math.pi,
      false,
      Paint()
        ..color = held ? look.accentMark : look.accent
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = stroke,
    );
    if (held) return;
    final knob = c + Offset(math.cos(start), math.sin(start)) * r;
    canvas.drawCircle(knob, 9, Paint()..color = look.ink);
    canvas.drawCircle(knob, 4, Paint()..color = look.accent);
  }

  @override
  bool shouldRepaint(RestRingPainter old) =>
      old.left != left || old.look != look || old.held != held;
}
