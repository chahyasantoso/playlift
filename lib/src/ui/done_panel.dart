import 'dart:math' as math;

import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../domain/history.dart';
import '../look/look.dart';
import '../motion/done_motion.dart';
import '../motion/player_stage.dart';
import '../state/history_store.dart';
import '../features/moko/ui/moko_level.dart';
import '../state/player_controller.dart';
import 'parts/accent_button.dart';
import 'parts/rolling_number.dart';
import 'parts/set_controls.dart' show SmallAction;
import 'recent_sheet.dart';

/// The Done screen's panel, where the player's controls were: the workout's time, sets, reps, time
/// held and exercises, each count rolling up from 0 as it lands; when Moko is on, Moko's level badge and
/// its bar filling with the workout's points; and Back to Library.
class DonePanel extends StatelessWidget {
  const DonePanel({super.key});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final stage = context.read<PlayerStage>();
    final player = context.read<PlayerController>();
    final totals = player.session.totals;
    // As they are kept, once they are: a set may be put right in the details.
    final past = context.select<HistoryStore, PastSession?>(
      (history) => switch (player.kept) {
        final kept? => history.session(kept),
        null => null,
      },
    );
    final reps = past?.reps ?? totals.reps;
    final held = past?.held ?? totals.held;
    final seconds = (player.workoutMs / 1000).round();
    final count = look.display.copyWith(fontSize: 30, color: look.ink);
    return Moved(
      node: stage.node('done panel'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _Undo(),
            Row(
              children: [
                for (final (i, (label, value)) in [
                  ('Time', (double at) => _clock(seconds, at, count)),
                  ('Sets', (double at) => _number(totals.sets, at, count)),
                  // Reps and the time held, each only when there are any.
                  if (reps > 0 || held == 0)
                    ('Reps', (double at) => _number(reps, at, count)),
                  if (held > 0)
                    ('Held', (double at) => _clock(held, at, count)),
                  (
                    'Done',
                    (double at) => Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _number(player.session.ticked, at, count),
                        Text(
                          '/${player.session.queue.length}',
                          style: count.copyWith(color: look.dim, fontSize: 20),
                        ),
                      ],
                    ),
                  ),
                ].indexed)
                  _Stat(index: i, label: label, value: value(statCountAt(i))),
              ],
            ),
            const SizedBox(height: 16),
            // Moko's level, when Moko is on (a dormant feature).
            if (player.gain != null) ...[
              const MokoLevelRow(),
              const SizedBox(height: 16),
            ],
            const _KeepExtras(),
            Moved(
              node: stage.node('done back'),
              child: Row(
                children: [
                  if (totals.sets > 0) ...[
                    const Expanded(flex: 2, child: _DetailsButton()),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    flex: 3,
                    child: _BackButton(
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _number(int n, double after, TextStyle style) =>
    RollingNumber(n, after: after, style: style);

Widget _clock(int seconds, double after, TextStyle style) =>
    RollingClock(seconds, after: after, style: style);

/// Undo for the Done that ended the workout, for a few seconds: the last set plays on. It keeps its
/// place once it has gone, so nothing moves.
class _Undo extends StatelessWidget {
  const _Undo();

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final player = context.read<PlayerController>();
    final shown = context.select<PlayerController, bool>((p) => p.canUndoEnd);
    return Moved(
      node: context.read<PlayerStage>().node('done undo'),
      child: IgnorePointer(
        ignoring: !shown,
        child: ExcludeSemantics(
          excluding: !shown,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SmallAction(
              id: 'undo end',
              label: 'Undo the last set',
              icon: Icons.undo,
              text: look.loud('Undo last set'),
              onTap: player.undoEnd,
            ),
          ),
        ),
      ),
    );
  }
}

/// See details: the finished workout's sheet, as Recently played opens it. It is kept first, so Undo
/// goes.
class _DetailsButton extends StatelessWidget {
  const _DetailsButton();

  void _open(BuildContext context) {
    final player = context.read<PlayerController>()..keep();
    final past = switch (player.kept) {
      final kept? => context.read<HistoryStore>().session(kept),
      null => null,
    };
    if (past == null) return;
    showRecentSheet(context, past, stage: context.read<PlayerStage>());
  }

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return TextButton(
      key: const ValueKey<String>('done details'),
      onPressed: () => _open(context),
      style: TextButton.styleFrom(
        backgroundColor: look.surface,
        foregroundColor: look.ink,
        padding: EdgeInsets.zero,
        minimumSize: const Size(double.infinity, 52),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(look.radius),
        ),
      ),
      child: Text(
        look.loud('See details'),
        maxLines: 1,
        style: look.body.copyWith(
          color: look.ink,
          fontSize: 15,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// After a workout with an extra set: whether to keep it in the workout, asked once and with
/// nothing changed if it is left alone; then that it was.
class _KeepExtras extends StatelessWidget {
  const _KeepExtras();

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final player = context.watch<PlayerController>();
    final sets = player.extras.values.fold(0, (a, b) => a + b);
    if (sets == 0 && !player.extrasSaved) return const SizedBox.shrink();
    final title = player.session.workout.title;
    final style = look.body.copyWith(
      color: look.ink,
      fontSize: 14,
      fontWeight: FontWeight.w700,
    );
    return Container(
      key: const ValueKey<String>('extra sets'),
      height: 48,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.only(left: 16, right: 6),
      decoration: BoxDecoration(
        color: look.surface,
        borderRadius: BorderRadius.circular(look.radius),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              sets == 0
                  ? 'Saved in $title'
                  : 'Keep the ${sets == 1 ? 'extra set' : '$sets extra sets'} in $title?',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
          if (sets == 0)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Icon(Icons.check, size: 20, color: look.accentMark),
            )
          else
            TextButton(
              key: const ValueKey<String>('keep extras'),
              onPressed: player.keepExtras,
              child: Text(
                look.loud('Keep'),
                style: style.copyWith(
                  color: look.accentMark,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One stat: its count over its label, rising in on its turn.
class _Stat extends StatelessWidget {
  final int index;
  final String label;
  final Widget value;

  const _Stat({required this.index, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Expanded(
      child: Moved(
        node: context.read<PlayerStage>().node('done stat $index'),
        child: Column(
          children: [
            SizedBox(
              height: 38,
              // Five of them are narrow: a long time shrinks to fit.
              child: Center(
                child: FittedBox(fit: BoxFit.scaleDown, child: value),
              ),
            ),
            const SizedBox(height: 2),
            Text(look.loud(label), style: look.label),
          ],
        ),
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  final VoidCallback onTap;

  const _BackButton({required this.onTap});

  @override
  Widget build(BuildContext context) => AccentButton.wide(
    context,
    key: const ValueKey<String>('done back'),
    text: 'Back to Library',
    semanticsLabel: 'Back to Library',
    onPressed: onTap,
  );
}

/// Confetti bursting up from the plate as the workout ends, falling and fading as `burst` runs
/// from 0 to 1. Nothing is drawn at 0 or 1.
class Confetti extends StatelessWidget {
  const Confetti({super.key});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final player = context.read<PlayerController>();
    final colors = [
      look.accent,
      Color(player.session.workout.cover),
      look.mokoBody,
      look.ink,
      look.tick,
    ];
    return IgnorePointer(
      child: Moved(
        node: context.read<PlayerStage>().node('confetti'),
        builder: (context, pose, _) => CustomPaint(
          size: Size.infinite,
          painter: _ConfettiPainter(pose['burst'] ?? 0, colors),
        ),
      ),
    );
  }
}

class _Piece {
  final double angle, speed, spin, flutter, size;
  final int color;

  const _Piece(
    this.angle,
    this.speed,
    this.spin,
    this.flutter,
    this.size,
    this.color,
  );
}

final List<_Piece> _pieces = () {
  final random = math.Random(7);
  return [
    for (var i = 0; i < 80; i++)
      _Piece(
        -math.pi / 2 + (random.nextDouble() - 0.5) * 2.2,
        520 + random.nextDouble() * 520,
        (random.nextDouble() - 0.5) * 14,
        4 + random.nextDouble() * 8,
        5 + random.nextDouble() * 5,
        i,
      ),
  ];
}();

class _ConfettiPainter extends CustomPainter {
  final double burst;
  final List<Color> colors;

  _ConfettiPainter(this.burst, this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    if (burst <= 0 || burst >= 1) return;
    final t = burst * confettiMs / 1000;
    final origin = Offset(size.width / 2, size.height * 0.3);
    final fade = 1 - ((burst - 0.65) / 0.35).clamp(0.0, 1.0);
    final paint = Paint();
    for (final piece in _pieces) {
      // Thrown out fast, slowed by the air, pulled down.
      final drag = (1 - math.exp(-2.2 * t)) / 2.2;
      final x = origin.dx + math.cos(piece.angle) * piece.speed * drag;
      final y =
          origin.dy + math.sin(piece.angle) * piece.speed * drag + 420 * t * t;
      paint.color = colors[piece.color % colors.length].withValues(alpha: fade);
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(piece.spin * t)
        ..scale(math.cos(piece.flutter * t), 1)
        ..drawRect(
          Rect.fromCenter(
            center: Offset.zero,
            width: piece.size,
            height: piece.size * 1.6,
          ),
          paint,
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) =>
      old.burst != burst || old.colors != colors;
}
