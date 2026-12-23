import 'dart:math' as math;

import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../features/moko/domain/moko_stage.dart';
import '../domain/session.dart';
import '../domain/workout.dart';
import '../look/look.dart';
import '../features/moko/motion/moko_motion.dart';
import '../motion/player_stage.dart';
import '../state/feel.dart';
import '../features/moko/moko_feature.dart';
import '../features/moko/state/moko_growth.dart';
import '../features/moko/ui/moko_level.dart';
import '../state/player_controller.dart';
import '../motion/trip_stage.dart';
import '../perf/flight_log.dart';
import 'done_panel.dart';
import 'guide_layer.dart';
import '../features/moko/ui/moko_evolve.dart';
import 'parts/fix_sets.dart';
import 'parts/look_dialog.dart';
import 'parts/plate.dart';
import 'parts/rolling_number.dart';
import 'parts/set_controls.dart';
import '../motion/motion_stage.dart';
import 'parts/title_bar.dart';
import 'parts/undo_bar.dart';
import 'trip_layer.dart';
import 'queue_sheet.dart';

/// Now playing: the workout's plate (with Moko lifting in front of it, when Moko is on), the playing exercise with
/// its sets and the workout's count so far, the Done button with − and + and its rest ring, and
/// what's up next, which opens the queue. When the workout ends, Done plays here: confetti bursts
/// from the plate and the controls give way to the workout's stats (and Moko's level).
class NowPlayingScreen extends StatelessWidget {
  const NowPlayingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    FlightLog.mark('built Now playing');
    final look = Look.of(context);
    final finished = context.select<PlayerController, bool>(
      (player) => player.session.phase == Phase.finished,
    );
    final calm = context.read<PlayerStage>().reduced;
    // Material gives the text its look's default style (and no debug underline).
    return Material(
      color: look.page,
      child: Stack(
        children: [
          // Steps back while the queue's sheet is up.
          Moved(
            node: context.read<PlayerStage>().node('queue behind'),
            // And while the finished workout's details are.
            child: Moved(
              node: context.read<PlayerStage>().node('recent behind'),
              child: SafeArea(
                child: Column(
                  children: [
                    const _TopBar(),
                    Expanded(
                      child: _SwipeLater(
                        child: Column(
                          children: [
                            Expanded(
                              child: LayoutBuilder(
                                builder: (context, box) =>
                                    _Stage(size: box.biggest),
                              ),
                            ),
                            const _Exercise(),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _Bottom(finished: finished),
                  ],
                ),
              ),
            ),
          ),
          const _StillOn(),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(top: false, child: _SwitchedBar()),
          ),
          if (finished && !calm) const Positioned.fill(child: Confetti()),
          const Positioned.fill(child: GuideLayer()),
        ],
      ),
    );
  }
}

/// Asks "Still on set 2?" as the app, or this page, comes back to a set that has run for a long
/// time: it may have been done, or never started, with the phone put away. It shows nothing itself.
class _StillOn extends StatefulWidget {
  const _StillOn();

  @override
  State<_StillOn> createState() => _StillOnState();
}

class _StillOnState extends State<_StillOn> {
  late final AppLifecycleListener _back = AppLifecycleListener(onResume: _ask);
  Animation<double>? _opening;

  @override
  void initState() {
    super.initState();
    _back;
  }

  // Not over the page still flying in: once it has landed.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_opening != null) return;
    final opening = _opening = ModalRoute.of(context)?.animation;
    if (opening == null || opening.isCompleted) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _ask());
    } else {
      opening.addStatusListener(_landed);
    }
  }

  void _landed(AnimationStatus status) {
    if (!status.isCompleted) return;
    _opening?.removeStatusListener(_landed);
    _ask();
  }

  @override
  void dispose() {
    _opening?.removeStatusListener(_landed);
    _back.dispose();
    super.dispose();
  }

  Future<void> _ask() async {
    // Another question, or a sheet, is up already.
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    final player = context.read<PlayerController>();
    final exercise = player.session.current;
    if (exercise == null || !player.askStillOn()) return;
    final started = player.session.startedAt;
    final set = player.session.progressOf(exercise.id).sets + 1;
    final minutes = (player.setMs ?? 0) ~/ 60000;
    final answer = await askInLook<bool>(
      context,
      title: 'Still on set $set?',
      text:
          '${exercise.name} has been going for '
          '${minutes < 120 ? '$minutes minutes' : '${minutes ~/ 60} hours'}.',
      answers: [
        (
          key: 'set not started',
          text: 'Not started',
          value: false,
          strong: false,
        ),
        (
          key: 'set done',
          text: 'Done, log ${player.session.goalFor(exercise.id)}',
          value: true,
          strong: false,
        ),
        (key: 'set going', text: 'Still going', value: null, strong: true),
      ],
    );
    // Only the set it was asked about.
    if (answer == null || player.session.startedAt != started) return;
    answer ? player.logUntimed() : player.undo();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// The plate and title, which a swipe sideways sends aside: the exercise playing goes to the end of
/// the queue, to do later, and the next one comes up. "Later" shows on the side they move off.
class _SwipeLater extends StatefulWidget {
  final Widget child;

  const _SwipeLater({required this.child});

  @override
  State<_SwipeLater> createState() => _SwipeLaterState();
}

class _SwipeLaterState extends State<_SwipeLater> {
  double _swipe = 0;

  void _start() => _swipe = 0;

  void _move(double by) {
    _swipe += by;
    context.read<PlayerStage>().swipeAside(_swipe);
  }

  void _letGo(double speed) {
    final sent = swipedAside(_swipe, speed, distance: laterDrag, fling: 900);
    _swipe = 0;
    context.read<PlayerStage>().swipeAside(0);
    final player = context.read<PlayerController>();
    final playing = player.session.playing;
    if (sent && playing != null) player.send(SentToEnd(playing));
  }

  @override
  Widget build(BuildContext context) {
    // Only while there is another exercise to play instead.
    final waits = context.select<PlayerController, bool>(
      (player) => player.session.upNext != null,
    );
    return Stack(
      children: [
        const Positioned.fill(child: _Later('later left', x: -1)),
        const Positioned.fill(child: _Later('later right', x: 1)),
        Positioned.fill(
          child: SwipeAside(
            key: const ValueKey<String>('swipe later'),
            onStart: waits ? _start : null,
            onMove: waits ? _move : null,
            onLetGo: waits ? _letGo : null,
            child: Moved(
              node: context.read<PlayerStage>().node('later swipe'),
              child: widget.child,
            ),
          ),
        ),
        // The screen's left edge is for the swipe back alone (`EdgeSwipe`, as wide).
        const Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: 20,
          child: AbsorbPointer(),
        ),
      ],
    );
  }
}

/// "Later", at the left ([x] -1) or right (1) edge beside the plate, showing on [node].
class _Later extends StatelessWidget {
  final String node;
  final double x;

  const _Later(this.node, {required this.x});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Align(
      alignment: Alignment(x, -0.2),
      child: Moved(
        node: context.read<PlayerStage>().node(node),
        child: ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.update, color: look.accentMark, size: 22),
                const SizedBox(height: 2),
                Text(
                  look.loud('Later'),
                  style: look.body.copyWith(
                    color: look.accentMark,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// After another exercise took the playing one's place: which, and Undo, for a few seconds, over
/// what's up next.
class _SwitchedBar extends StatelessWidget {
  const _SwitchedBar();

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerController>();
    return UndoBar(
      node: context.read<PlayerStage>().node('switch bar'),
      text: switch (player.switchedTo) {
        final name? => 'Switched to $name',
        null => null,
      },
      undoKey: 'undo switch',
      low: true,
      onUndo: player.undoSwitch,
    );
  }
}

/// Asks before the workout ends early: what is left, or that there is nothing to keep, in which
/// case it is dropped and the Library comes back with no Done screen.
Future<void> _askToEnd(BuildContext context) async {
  final player = context.read<PlayerController>();
  if (player.finished) return;
  final session = player.session;
  final left = session.queue.length - session.ticked;
  final nothing = session.totals.sets == 0;
  final end = await askInLook<bool>(
    context,
    title: 'End workout?',
    text: nothing
        ? 'No set is logged yet, so there is nothing to keep.'
        : '$left ${left == 1 ? 'exercise' : 'exercises'} left. '
              'Sets you have logged are kept.',
    answers: [
      (key: 'keep going', text: 'Keep going', value: null, strong: false),
      (
        key: 'end workout',
        text: nothing ? 'Discard' : 'End workout',
        value: true,
        strong: true,
      ),
    ],
  );
  if (end != true || !context.mounted) return;
  if (!nothing) {
    player.send(const EndPressed());
    return;
  }
  player.discard();
  Navigator.of(context).pop();
}

/// The controls and what's up next; once the workout is over they sink away and the Done panel
/// rises in their place.
class _Bottom extends StatelessWidget {
  final bool finished;

  const _Bottom({required this.finished});

  @override
  Widget build(BuildContext context) {
    final stage = context.read<PlayerStage>();
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.bottomCenter,
      children: [
        IgnorePointer(
          ignoring: finished,
          child: Moved(
            node: stage.node('play parts'),
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [SetControls(), SizedBox(height: 2), _UpNext()],
            ),
          ),
        ),
        if (finished)
          const Positioned(left: 0, right: 0, bottom: 0, child: DonePanel()),
      ],
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final player = context.read<PlayerController>();
    // Watched, so the menu says On or Off as it is now each time it opens.
    final feel = context.watch<Feel>();
    return TitleBar(
      eyebrow: 'Playing from',
      title: player.session.workout.title,
      leading: Navigator.of(context).canPop()
          ? IconButton(
              key: const ValueKey<String>('back'),
              tooltip: 'Library',
              icon: Icon(Icons.arrow_back, color: look.ink),
              onPressed: () => Navigator.of(context).maybePop(),
            )
          : null,
      menu: MoreMenu(
        onSelected: (choice) => switch (choice) {
          'end' => _askToEnd(context),
          'autoplay' => feel.autoplay = !feel.autoplay,
          'sound' => feel.sound = !feel.sound,
          'guide' => player.showGuide(),
          _ => null,
        },
        items: [
          PopupMenuItem(
            key: const ValueKey<String>('menu sound'),
            value: 'sound',
            child: Text('Click sound: ${feel.sound ? 'On' : 'Off'}'),
          ),
          PopupMenuItem(
            key: const ValueKey<String>('menu autoplay'),
            value: 'autoplay',
            child: Text('Autoplay next set: ${feel.autoplay ? 'On' : 'Off'}'),
          ),
          const PopupMenuItem(
            key: ValueKey<String>('menu guide'),
            value: 'guide',
            child: Text('Show how it works'),
          ),
          const PopupMenuItem(
            key: ValueKey<String>('menu end'),
            value: 'end',
            child: Text('End workout'),
          ),
        ],
      ),
    );
  }
}

/// The plate, with Moko (when on) standing in front of its lower edge, breaking out of it.
class _Stage extends StatelessWidget {
  final Size size;

  const _Stage({required this.size});

  @override
  Widget build(BuildContext context) {
    final moko = MokoFeature.of(context);
    final mokoScale = (size.height / 330).clamp(0.72, 1.0);
    final plate = math.min(
      size.width - 72,
      moko ? size.height - mokoHeight * mokoScale * 0.5 : size.height - 12,
    );
    if (!moko) {
      return Stack(
        alignment: Alignment.topCenter,
        children: [Positioned(top: 6, child: Plate(size: plate))],
      );
    }
    final finished = context.select<PlayerController, bool>(
      (player) => player.session.phase == Phase.finished,
    );
    // A workout that takes Moko to a new form plays its evolution on Done.
    final gain = finished ? context.read<PlayerController>().gain : null;
    final evolves = gain != null && gain.evolves;
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Positioned(top: 6, child: Plate(size: plate)),
        if (finished)
          Positioned(
            bottom: -40 * mokoScale,
            child: MokoGlow(size: 240 * mokoScale),
          ),
        Positioned(
          bottom: 0,
          child: Transform.scale(
            scale: mokoScale,
            alignment: Alignment.bottomCenter,
            child: TripHidden(
              trip: context.read<TripStage>(),
              boxKey: context.read<TripStage>().playerMoko,
              child: evolves
                  ? EvolvingMoko(
                      from: MokoStage.at(gain.fromLevel),
                      to: MokoStage.at(gain.toLevel),
                    )
                  : const EvolvingMoko(),
            ),
          ),
        ),
      ],
    );
  }
}

class _Exercise extends StatelessWidget {
  const _Exercise();

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final session = context.watch<PlayerController>().session;
    final exercise = session.current;
    final finished = session.phase == Phase.finished || exercise == null;
    final progress = exercise == null ? null : session.progressOf(exercise.id);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          SizedBox(
            height: 46,
            child: SwapText(
              look.loud(finished ? 'Workout done' : exercise.name),
              engine: context.read<MotionStage>().engine,
              reduced: context.read<MotionStage>().reduced,
              name: 'title letter',
              style: look.display.copyWith(fontSize: 40, color: look.ink),
            ),
          ),
          const SizedBox(height: 6),
          if (!finished && progress != null)
            _Fixable(
              exercise: exercise,
              child: Column(
                children: [
                  // A long line (many sets, a best) shrinks to fit rather than run off.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      children: [
                        // As wide as the pencil, so the line stays in the middle.
                        const SizedBox(width: _pencil + 6),
                        Text(
                          look.loud(
                            'Set ${math.min(progress.sets + 1, exercise.sets)} of ${exercise.sets}'
                            '${switch (context.read<PlayerController>().bestOf(exercise.id)) {
                              final best? => ' · Best ${countText(best.count, timed: best.timed)}',
                              null => '',
                            }}',
                          ),
                          style: look.body.copyWith(color: look.dim),
                        ),
                        const SizedBox(width: 10),
                        for (var i = 0; i < exercise.sets; i++)
                          Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: i < progress.sets
                                  ? look.accent
                                  : look.line,
                            ),
                          ),
                        const SizedBox(width: 6),
                        // Always there, so the line keeps its place; seen once a set is logged.
                        Icon(
                          Icons.edit,
                          size: _pencil,
                          color: progress.sets > 0
                              ? look.dim
                              : const Color(0x00000000),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 2),
                  const _SoFar(),
                ],
              ),
            )
          else ...[
            // As tall as the two lines it replaces, so the plate and title above stay put.
            Text(
              look.loud('${session.workout.title} finished'),
              style: look.body.copyWith(color: look.dim),
            ),
            const SizedBox(height: 2),
            // Under the title, so the new form's name sits clear of the plate and Moko.
            if (_doneLine(context) case final line?)
              EvolveName(text: line, height: _lineHeight(context, look))
            else
              Text(' ', style: look.body.copyWith(fontSize: 12)),
          ],
        ],
      ),
    );
  }
}

/// How big the pencil by the set dots is, in px.
const _pencil = 13.0;

/// The lines under the title: once [exercise] has a set logged, a tap on them puts its sets' reps
/// right.
class _Fixable extends StatelessWidget {
  final Exercise exercise;
  final Widget child;

  const _Fixable({required this.exercise, required this.child});

  Future<void> _fix(BuildContext context) async {
    final player = context.read<PlayerController>();
    final id = exercise.id;
    final before = player.session.progressOf(id).logged;
    final logged = await askToFixSets(
      context,
      title: exercise.name,
      logged: before,
      timed: exercise.timed,
    );
    if (logged == null) return;
    for (final (i, reps) in logged.indexed) {
      if (reps != before[i]) player.send(SetFixed(id, i, reps));
    }
  }

  @override
  Widget build(BuildContext context) {
    final some = context.select<PlayerController, bool>(
      (player) => player.session.progressOf(exercise.id).sets > 0,
    );
    return Semantics(
      button: some,
      hint: some ? 'Fix a logged set' : null,
      child: GestureDetector(
        key: const ValueKey<String>('fix sets'),
        behavior: HitTestBehavior.opaque,
        onTap: some ? () => _fix(context) : null,
        child: SizedBox(width: double.infinity, child: child),
      ),
    );
  }
}

/// The line under Done's subtitle: the form Moko grew into, and any best set beaten; null when
/// there's neither.
String? _doneLine(BuildContext context) {
  final player = context.read<PlayerController>();
  final gain = player.gain;
  final beaten = player.beaten;
  final best = switch (beaten) {
    [] => null,
    [final one] =>
      'New best: ${one.name} '
          '${countText(one.best.count, timed: one.best.timed)}',
    _ => '${beaten.length} new bests',
  };
  if (gain != null && gain.evolves) {
    final evolved = 'Moko evolved: ${MokoStage.at(gain.toLevel).label}';
    return best == null
        ? evolved
        : '$evolved · ${beaten.length == 1 ? 'new best' : best}';
  }
  return best;
}

/// How tall the blank line under Done's subtitle is, so the name in its place moves nothing.
double _lineHeight(BuildContext context, Look look) {
  final painter = TextPainter(
    text: TextSpan(text: ' ', style: look.body.copyWith(fontSize: 12)),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  final h = painter.height;
  painter.dispose();
  return h;
}

/// The workout so far: its reps and the time held, rolling up as each set is logged, and how many
/// exercises are ticked. Reps and time each show once there are any, or while an exercise counted in
/// them plays.
class _SoFar extends StatelessWidget {
  const _SoFar();

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final session = context.watch<PlayerController>().session;
    final (:reps, :held, sets: _, exercises: _) = session.totals;
    final timed = session.current?.timed ?? false;
    final style = look.note;
    final strong = style.copyWith(color: look.ink, fontWeight: FontWeight.w700);
    final stage = context.read<PlayerStage>();
    final showReps = reps > 0 || !timed;
    final showHeld = held > 0 || timed;
    // The line changes over as a whole when one more kind joins it, as it all moves aside for it.
    return GerakSwitcher(
      engine: stage.engine,
      ms: 260,
      enter: const {'opacity': 0},
      out: const {'opacity': 0},
      reduced: stage.reduced,
      name: 'so far',
      child: Row(
        key: ValueKey<Object>((showReps, showHeld)),
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (showReps) ...[
            RollingNumber(reps, style: strong, digits: 3),
            Text(look.loud(' reps  ·  '), style: style),
          ],
          if (showHeld) ...[
            RollingClock(held, style: strong),
            Text(look.loud(' held  ·  '), style: style),
          ],
          Text('${session.ticked}/${session.queue.length}', style: strong),
          Text(look.loud(' done'), style: style),
        ],
      ),
    );
  }
}

class _UpNext extends StatelessWidget {
  const _UpNext();

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final player = context.watch<PlayerController>();
    final session = player.session;
    final next = session.upNext;
    return GestureDetector(
      key: const ValueKey<String>('up next'),
      behavior: HitTestBehavior.opaque,
      onTap: () => showQueueSheet(context),
      onVerticalDragEnd: (details) {
        if ((details.primaryVelocity ?? 0) < -200) showQueueSheet(context);
      },
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: look.surface,
          borderRadius: BorderRadius.circular(look.radius),
        ),
        child: Row(
          children: [
            Text(look.loud('Up next'), style: look.label),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                next == null ? 'Nothing left' : session.exercise(next).name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: look.body.copyWith(
                  color: look.ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Icon(Icons.queue_music, color: look.ink, size: 22),
          ],
        ),
      ),
    );
  }
}
