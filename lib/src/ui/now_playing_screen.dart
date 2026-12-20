import 'dart:math' as math;

import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../features/moko/domain/moko_stage.dart';
import '../domain/session.dart';
import '../look/look.dart';
import '../features/moko/motion/moko_motion.dart';
import '../motion/player_stage.dart';
import '../state/feel.dart';
import '../features/moko/moko_feature.dart';
import '../features/moko/state/moko_growth.dart';
import '../features/moko/ui/moko_level.dart';
import '../state/player_controller.dart';
import '../motion/trip_stage.dart';
import 'done_panel.dart';
import 'guide_layer.dart';
import '../features/moko/ui/moko_evolve.dart';
import 'parts/plate.dart';
import 'parts/rolling_number.dart';
import 'parts/set_controls.dart';
import 'parts/split_title.dart';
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
            child: SafeArea(
              child: Column(
                children: [
                  const _TopBar(),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, box) => _Stage(size: box.biggest),
                    ),
                  ),
                  const _Exercise(),
                  const SizedBox(height: 8),
                  _Bottom(finished: finished),
                ],
              ),
            ),
          ),
          if (finished && !calm) const Positioned.fill(child: Confetti()),
          const Positioned.fill(child: GuideLayer()),
        ],
      ),
    );
  }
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
    final looks = context.read<LookChoice>();
    final feel = context.read<Feel>();
    final back = Navigator.of(context).canPop();
    return Padding(
      padding: EdgeInsets.fromLTRB(back ? 4 : 20, 6, 6, 0),
      child: Row(
        children: [
          if (back)
            IconButton(
              key: const ValueKey<String>('back'),
              tooltip: 'Library',
              icon: Icon(Icons.arrow_back, color: look.ink),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  look.loud('Playing from'),
                  style: look.body.copyWith(color: look.dim, fontSize: 11),
                ),
                Text(
                  look.loud(player.session.workout.title),
                  style: look.display.copyWith(fontSize: 22, color: look.ink),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            key: const ValueKey<String>('menu'),
            tooltip: 'More',
            icon: Icon(Icons.more_horiz, color: look.ink),
            onSelected: (choice) => switch (choice) {
              'look' => looks.next(),
              'end' => player.send(const EndPressed()),
              'sound' => feel.sound = !feel.sound,
              'guide' => player.showGuide(),
              _ => null,
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                key: const ValueKey<String>('menu look'),
                value: 'look',
                child: Text(
                  'Look: ${looks.looks[(looks.looks.indexOf(look) + 1) % looks.looks.length].name}',
                ),
              ),
              PopupMenuItem(
                key: const ValueKey<String>('menu sound'),
                value: 'sound',
                child: Text('Click sound: ${feel.sound ? 'On' : 'Off'}'),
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
            child: SplitTitle(
              look.loud(finished ? 'Workout done' : exercise.name),
              style: look.display.copyWith(fontSize: 40, color: look.ink),
            ),
          ),
          const SizedBox(height: 6),
          if (!finished && progress != null) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  look.loud(
                    'Set ${math.min(progress.sets + 1, exercise.sets)} of ${exercise.sets}'
                    '${switch (context.read<PlayerController>().bestOf(exercise.id)) {
                      final best? => ' · Best ${best.reps}',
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
                      color: i < progress.sets ? look.accent : look.line,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            const _SoFar(),
          ] else ...[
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

/// The line under Done's subtitle: the form Moko grew into, and any best set beaten; null when
/// there's neither.
String? _doneLine(BuildContext context) {
  final player = context.read<PlayerController>();
  final gain = player.gain;
  final beaten = player.beaten;
  final best = switch (beaten) {
    [] => null,
    [final one] => 'New best: ${one.name} ${one.best.reps}',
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

/// The workout so far: its reps, rolling up as each set is logged, and how many exercises are
/// ticked.
class _SoFar extends StatelessWidget {
  const _SoFar();

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final session = context.watch<PlayerController>().session;
    final style = look.body.copyWith(color: look.dim, fontSize: 12);
    final strong = style.copyWith(color: look.ink, fontWeight: FontWeight.w700);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        RollingNumber(session.totals.reps, style: strong, digits: 3),
        Text(look.loud(' reps  ·  '), style: style),
        Text('${session.ticked}/${session.queue.length}', style: strong),
        Text(look.loud(' done'), style: style),
      ],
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
            Text(
              look.loud('Up next'),
              style: look.body.copyWith(
                color: look.dim,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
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
