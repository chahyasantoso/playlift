import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../domain/session.dart';
import '../../look/look.dart';
import '../../state/library_controller.dart';
import '../../state/player_controller.dart';
import '../../state/playing.dart';
import 'rolling_number.dart';

/// The workout in progress, along the bottom of the Library, as a music app's mini player: a disc
/// in the workout's colour, the workout and the exercise playing, and where it is ("Set 2 of 3 ·
/// 0:42", "Rest 0:18" or "Ready"). Its button is Play or Done, as on Now playing; the workout's
/// very last Done opens Now playing instead, so Done plays there. A tap anywhere else opens Now
/// playing. Nothing shows while no workout is in progress.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final player = context.watch<Playing>().live;
    // Only while the Library is on top: it stays away while Now playing opens over it, and grows
    // in (the shelf above gliding up) as Now playing goes back.
    final shown = player != null && (ModalRoute.of(context)?.isCurrent ?? true);
    return ClipRect(
      child: AnimatedSize(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: shown
            ? ListenableBuilder(
                listenable: player,
                builder: (context, _) => _Bar(player: player),
              )
            : const SizedBox(width: double.infinity),
      ),
    );
  }
}

class _Bar extends StatefulWidget {
  final PlayerController player;

  const _Bar({required this.player});

  @override
  State<_Bar> createState() => _BarState();
}

class _BarState extends State<_Bar> {
  /// Ticks once a second while a set or a rest runs, for its clock.
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _ticking();
  }

  @override
  void didUpdateWidget(_Bar old) {
    super.didUpdateWidget(old);
    _ticking();
  }

  void _ticking() {
    final runs =
        widget.player.session.phase == Phase.working ||
        widget.player.session.phase == Phase.resting;
    if (runs && _tick == null) {
      _tick = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else if (!runs) {
      _tick?.cancel();
      _tick = null;
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _open() {
    final library = context.read<LibraryController>();
    library.onOpen?.call(widget.player.session.workout);
  }

  @override
  Widget build(BuildContext context) {
    _ticking();
    final look = Look.of(context);
    final player = widget.player;
    final session = player.session;
    final exercise = session.current;
    if (exercise == null) return const SizedBox.shrink();
    final progress = session.progressOf(exercise.id);
    final set =
        'Set ${math.min(progress.sets + 1, exercise.sets)} of ${exercise.sets}';
    final status = switch (session.phase) {
      Phase.working => '$set · ${clockText((player.setMs ?? 0) ~/ 1000)}',
      Phase.resting =>
        'Rest ${clockText(((player.restLeftMs ?? 0) + 999) ~/ 1000)}',
      _ => '$set · Ready',
    };
    final action = switch (session.phase) {
      Phase.ready => (
        key: 'mini play',
        icon: Icons.play_arrow_rounded,
        tip: 'Play',
        tap: player.play,
      ),
      Phase.working when player.lastSet => (
        key: 'mini done',
        icon: Icons.check_rounded,
        tip: 'Done, on Now playing',
        tap: _open,
      ),
      Phase.working => (
        key: 'mini done',
        icon: Icons.check_rounded,
        tip: 'Done ${session.repsFor(exercise.id)}',
        tap: player.done,
      ),
      _ => null,
    };
    return Semantics(
      container: true,
      label: '${session.workout.title} in progress',
      child: GestureDetector(
        key: const ValueKey<String>('mini player'),
        behavior: HitTestBehavior.opaque,
        onTap: _open,
        child: Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          decoration: BoxDecoration(
            color: look.surface,
            borderRadius: BorderRadius.circular(look.radius),
          ),
          child: Row(
            children: [
              _Disc(color: Color(session.workout.cover), look: look),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      look.loud('${session.workout.title} · ${exercise.name}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: look.body.copyWith(
                        color: look.ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      look.loud(status),
                      key: const ValueKey<String>('mini status'),
                      maxLines: 1,
                      style: look.note,
                    ),
                  ],
                ),
              ),
              SizedBox.square(
                dimension: 48,
                child: action == null
                    ? Icon(Icons.timer_outlined, color: look.dim, size: 22)
                    : IconButton(
                        key: ValueKey<String>(action.key),
                        tooltip: action.tip,
                        onPressed: action.tap,
                        style: IconButton.styleFrom(
                          backgroundColor: look.accent,
                          foregroundColor: look.onAccent,
                        ),
                        icon: Icon(action.icon, size: 26),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A small disc in the workout's cover colour, with the plate's hole.
class _Disc extends StatelessWidget {
  final Color color;
  final Look look;

  const _Disc({required this.color, required this.look});

  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    alignment: Alignment.center,
    child: Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(shape: BoxShape.circle, color: look.surface),
    ),
  );
}
