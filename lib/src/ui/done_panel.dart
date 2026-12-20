import 'dart:async';
import 'dart:math' as math;

import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../look/look.dart';
import '../motion/done_motion.dart';
import '../motion/player_stage.dart';
import '../features/moko/ui/moko_level.dart';
import '../state/player_controller.dart';
import 'parts/rolling_number.dart';

/// The Done screen's panel, where the player's controls were: the workout's time, sets, reps and
/// exercises, each count rolling up from 0 as it lands; when Moko is on, Moko's level badge and
/// its bar filling with the workout's points; and Back to Library.
class DonePanel extends StatelessWidget {
  const DonePanel({super.key});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final stage = context.read<PlayerStage>();
    final player = context.read<PlayerController>();
    final totals = player.session.totals;
    final seconds = (player.workoutMs / 1000).round();
    final count = look.display.copyWith(fontSize: 30, color: look.ink);
    return Moved(
      node: stage.node('done panel'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                _Stat(
                  index: 0,
                  label: 'Time',
                  value: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _CountUp(seconds ~/ 60, at: statCountAt(0), style: count),
                      Text(':', style: count),
                      _CountUp(
                        seconds % 60,
                        at: statCountAt(0),
                        style: count,
                        digits: 2,
                        pad: true,
                      ),
                    ],
                  ),
                ),
                _Stat(
                  index: 1,
                  label: 'Sets',
                  value: _CountUp(
                    totals.sets,
                    at: statCountAt(1),
                    style: count,
                  ),
                ),
                _Stat(
                  index: 2,
                  label: 'Reps',
                  value: _CountUp(
                    totals.reps,
                    at: statCountAt(2),
                    style: count,
                  ),
                ),
                _Stat(
                  index: 3,
                  label: 'Done',
                  value: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _CountUp(
                        player.session.ticked,
                        at: statCountAt(3),
                        style: count,
                      ),
                      Text(
                        '/${player.session.queue.length}',
                        style: count.copyWith(color: look.dim, fontSize: 20),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Moko's level, when Moko is on (a dormant feature).
            if (player.gain != null) ...[
              const MokoLevelRow(),
              const SizedBox(height: 16),
            ],
            Moved(
              node: stage.node('done back'),
              child: _BackButton(onTap: () => Navigator.of(context).maybePop()),
            ),
          ],
        ),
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
            SizedBox(height: 38, child: Center(child: value)),
            const SizedBox(height: 2),
            Text(
              look.loud(label),
              style: look.body.copyWith(
                color: look.dim,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A count that shows 0 until [at] ms after it is built, then rolls up to [count]. With reduced
/// motion it shows [count] from the start.
class _CountUp extends StatefulWidget {
  final int count;
  final double at;
  final TextStyle style;
  final int digits;
  final bool pad;

  const _CountUp(
    this.count, {
    required this.at,
    required this.style,
    this.digits = 1,
    this.pad = false,
  });

  @override
  State<_CountUp> createState() => _CountUpState();
}

class _CountUpState extends State<_CountUp> {
  late int _shown;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    final calm = context.read<PlayerStage>().reduced;
    _shown = calm ? widget.count : 0;
    if (!calm) {
      _timer = Timer(Duration(milliseconds: widget.at.round()), () {
        if (mounted) setState(() => _shown = widget.count);
      });
    }
  }

  @override
  void didUpdateWidget(_CountUp old) {
    super.didUpdateWidget(old);
    if (_timer?.isActive != true) _shown = widget.count;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RollingNumber(
    _shown,
    style: widget.style,
    digits: widget.digits,
    pad: widget.pad,
  );
}

class _BackButton extends StatelessWidget {
  final VoidCallback onTap;

  const _BackButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Semantics(
      button: true,
      label: 'Back to Library',
      excludeSemantics: true,
      child: Material(
        color: look.accent,
        borderRadius: BorderRadius.circular(look.radius),
        child: InkWell(
          key: const ValueKey<String>('done back'),
          borderRadius: BorderRadius.circular(look.radius),
          onTap: onTap,
          child: SizedBox(
            height: 52,
            width: double.infinity,
            child: Center(
              child: Text(
                look.loud('Back to Library'),
                style: look.body.copyWith(
                  color: look.onAccent,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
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
