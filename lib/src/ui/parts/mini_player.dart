import 'dart:async';
import 'dart:math' as math;

import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../domain/session.dart';
import '../../look/look.dart';
import '../../motion/library_stage.dart';
import '../../motion/trip_stage.dart';
import '../../perf/flight_log.dart';
import '../../state/library_controller.dart';
import '../../state/player_controller.dart';
import '../../state/playing.dart';
import '../trip_layer.dart';
import 'rolling_number.dart';

/// The workout in progress, along the bottom of the Library, as a music app's mini player: a disc
/// in the workout's colour, the workout and the exercise playing, and where it is ("Set 2 of 3 ·
/// 0:42", "Rest 0:18" or "Ready"; a hold counts down, "0:32 left"). Its button is Play or Done, as on Now playing; the workout's
/// very last Done opens Now playing instead, so Done plays there. A tap anywhere else opens Now
/// playing. Nothing shows while no workout is in progress.
///
/// The Library makes room for it by shifting ([LibraryStage.mini]), never by laying out again, and
/// does so unseen while Now playing covers it: the flight home finds it in place.
class MiniPlayer extends StatefulWidget {
  const MiniPlayer({super.key});

  @override
  State<MiniPlayer> createState() => _MiniPlayerState();
}

class _MiniPlayerState extends State<MiniPlayer> {
  late final LibraryStage _stage = context.read<LibraryStage>();

  /// How far a page over the Library covers it.
  Animation<double>? _over;

  Playing? _playing;

  /// Whether the bar is up, or null before the Library is first shown.
  bool? _up;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final over = ModalRoute.of(context)?.secondaryAnimation;
    if (over != _over) {
      _over?.removeStatusListener(_covered);
      _over = over?..addStatusListener(_covered);
    }
    final playing = context.read<Playing>();
    if (playing != _playing) {
      _playing?.removeListener(_heard);
      _playing = playing..addListener(_heard);
    }
    context.watch<Playing>();
    _update();
  }

  @override
  void dispose() {
    _playing?.removeListener(_heard);
    _over?.removeStatusListener(_covered);
    super.dispose();
  }

  /// While the Library is covered a change is heard at once, not with the next frame: a workout
  /// dropped on Now playing takes the bar away before the page over it starts to go.
  void _heard() {
    if (_over?.isCompleted ?? false) _update();
  }

  void _covered(AnimationStatus status) {
    if (status.isCompleted) _update();
  }

  /// Brings the bar up, or takes it away: at once while the Library is covered (or first shown),
  /// moving while it is on top. While a page opens or closes over it, it waits.
  void _update() {
    final up = context.read<Playing>().live != null;
    if (up == _up) return;
    final unseen = _up == null || (_over?.isCompleted ?? false);
    if (!unseen && !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    _up = up;
    _stage.mini(up, now: unseen);
  }

  @override
  Widget build(BuildContext context) {
    final player = context.watch<Playing>().live;
    flights.note('built the mini player');
    return Moved(
      node: _stage.node('mini bar'),
      // Its clock ticks on a layer of its own, so a second going by repaints only the bar.
      repaintBoundary: true,
      child: player == null
          ? const SizedBox(width: double.infinity)
          : ListenableBuilder(
              listenable: player,
              builder: (context, _) => _Bar(player: player),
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
    library.onResume?.call(widget.player.session.workout);
  }

  @override
  Widget build(BuildContext context) {
    _ticking();
    final look = Look.of(context);
    final trip = context.read<TripStage>()..miniRadius = look.radius;
    final player = widget.player;
    final session = player.session;
    final exercise = session.current;
    if (exercise == null) return const SizedBox.shrink();
    final progress = session.progressOf(exercise.id);
    final set =
        'Set ${math.min(progress.sets + 1, exercise.sets)} of ${exercise.sets}';
    final ready = player.gettingReady;
    final status = switch (session.phase) {
      Phase.working when ready => '$set · Get ready',
      Phase.working when exercise.timed =>
        '$set · ${clockText(((player.holdLeftMs ?? 0) + 999) ~/ 1000)} left',
      Phase.working => '$set · ${clockText((player.setMs ?? 0) ~/ 1000)}',
      Phase.resting =>
        'Rest ${clockText(((player.restLeftMs ?? 0) + 999) ~/ 1000)}',
      _ => '$set · Ready',
    };
    final action = switch (session.phase) {
      Phase.working when ready => (
        key: 'mini play',
        icon: Icons.play_arrow_rounded,
        tip: 'Start now',
        tap: player.play,
      ),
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
        tip: exercise.timed ? 'Done' : 'Done ${session.goalFor(exercise.id)}',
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
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, miniBarGap),
          child: Container(
            key: trip.miniBar,
            height: miniBarHeight,
            padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
            decoration: BoxDecoration(
              color: look.surface,
              borderRadius: BorderRadius.circular(look.radius),
            ),
            // The words and the button go under a veil in the bar's colour before it grows.
            child: PageVeil(
              node: trip.node('mini words'),
              color: look.surface,
              child: Row(
                children: [
                  // Now playing grows out of the bar, and its disc goes onto the plate.
                  TripHidden(
                    trip: trip,
                    boxKey: trip.miniDisc,
                    only: TripKind.grow,
                    child: _Disc(
                      color: Color(session.workout.cover),
                      look: look,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    // The room the Library makes is fixed, so the text only grows as far as it fits.
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.25,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            look.loud(
                              '${session.workout.title} · ${exercise.name}',
                            ),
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
        ),
      ),
    );
  }
}

/// How wide the small disc's hole is, as a share of the disc.
const miniDiscHole = 0.25;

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
      width: 40 * miniDiscHole,
      height: 40 * miniDiscHole,
      decoration: BoxDecoration(shape: BoxShape.circle, color: look.surface),
    ),
  );
}
