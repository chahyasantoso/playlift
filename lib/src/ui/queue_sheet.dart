import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../domain/session.dart';
import '../domain/workout.dart';
import '../look/look.dart';
import '../motion/player_stage.dart';
import '../motion/queue_motion.dart';
import '../state/player_controller.dart';

/// How far a card is dragged sideways before letting go sends it to the end, in px.
const sendOffDrag = 72.0;

/// The queue: a sheet that pulls up over Now playing, with the workout's exercises on a helix, the
/// playing one at the front. Tap one to play it; drag one sideways to send it to the end; drag up
/// and down to look along the queue.
class QueueSheet extends StatefulWidget {
  const QueueSheet({super.key});

  @override
  State<QueueSheet> createState() => _QueueSheetState();
}

class _QueueSheetState extends State<QueueSheet> {
  double _browse = 0;
  double _swipe = 0;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final stage = context.read<PlayerStage>();
    final player = context.watch<PlayerController>();
    final session = player.session;
    final open = player.queueOpen;
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight * 0.74;
        return Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                ignoring: !open,
                child: GestureDetector(
                  key: const ValueKey<String>('queue scrim'),
                  onTap: () => player.showQueue(false),
                  child: Moved(
                    node: stage.node('queue scrim'),
                    child: ColoredBox(color: look.page.withValues(alpha: 0.72)),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: height,
              child: IgnorePointer(
                ignoring: !open,
                // `down` is the share of the sheet below the screen's edge, so it slides by its
                // own height whatever the phone.
                child: Moved(
                  node: stage.node('queue sheet'),
                  builder: (context, pose, child) => FractionalTranslation(
                    translation: Offset(0, pose['down'] ?? 1),
                    child: child,
                  ),
                  child: _sheet(look, stage, player, session, height),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _sheet(
    Look look,
    PlayerStage stage,
    PlayerController player,
    Session session,
    double height,
  ) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final exercises = session.workout.exercises;
    return Container(
      decoration: BoxDecoration(
        color: look.surface,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(look.radius + 10),
        ),
      ),
      padding: EdgeInsets.only(bottom: bottom),
      child: Column(
        children: [
          GestureDetector(
            key: const ValueKey<String>('queue close'),
            behavior: HitTestBehavior.opaque,
            onTap: () => player.showQueue(false),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 10, 24, 6),
              child: Column(
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: look.line,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Text(
                        look.loud('Queue'),
                        style: look.display.copyWith(
                          fontSize: 26,
                          color: look.ink,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${session.ticked} of ${session.queue.length} done',
                        style: look.body.copyWith(color: look.dim),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Tap to play. Swipe aside to do it later.',
                      style: look.body.copyWith(color: look.dim),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              key: const ValueKey<String>('queue helix'),
              behavior: HitTestBehavior.opaque,
              onVerticalDragUpdate: (details) {
                final front = session.queue.indexOf(session.playing ?? '');
                _browse = (_browse - details.delta.dy / helixRise).clamp(
                  -front.toDouble(),
                  (session.queue.length - 1 - front).toDouble(),
                );
                stage.placeQueue(session, browse: _browse);
              },
              onVerticalDragEnd: (_) {
                _browse = _browse.roundToDouble();
                stage.placeQueue(session, browse: _browse);
              },
              child: ClipRect(
                child: Perspective(
                  distance: 800,
                  child: DepthStack(
                    alignment: const Alignment(0, -0.45),
                    children: [
                      for (final (card, exercise) in exercises.indexed)
                        Moved(
                          node: stage.node('queue card $card'),
                          child: _card(
                            look,
                            stage,
                            player,
                            session,
                            card,
                            exercise,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(
    Look look,
    PlayerStage stage,
    PlayerController player,
    Session session,
    int card,
    Exercise exercise,
  ) {
    final id = exercise.id;
    final playing = session.playing == id;
    final done = session.isDone(id);
    final progress = session.progressOf(id);
    final status = playing
        ? look.loud('Playing')
        : done
        ? 'Done'
        : progress.sets > 0
        ? '${progress.sets} of ${exercise.sets} sets'
        : '${exercise.sets} × ${exercise.reps}';
    return GestureDetector(
      key: ValueKey<String>('queue card $id'),
      onTap: playing || done
          ? null
          : () {
              player.send(Picked(id));
              player.showQueue(false);
            },
      onHorizontalDragStart: done ? null : (_) => _swipe = 0,
      onHorizontalDragUpdate: done
          ? null
          : (details) {
              _swipe += details.delta.dx;
              stage.dragCard(card, _swipe);
            },
      onHorizontalDragEnd: done
          ? null
          : (_) {
              final sent = _swipe.abs() > sendOffDrag;
              _swipe = 0;
              stage.dragCard(card, 0);
              if (sent) player.send(SentToEnd(id));
            },
      child: Opacity(
        opacity: done ? 0.45 : 1,
        child: Container(
          width: 264,
          height: 58,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: look.card,
            borderRadius: BorderRadius.circular(look.radius * 0.7),
            border: Border.all(
              color: playing ? look.accent : look.line,
              width: playing ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: look.plateTinted
                      ? Color(session.workout.cover)
                      : look.plateFace,
                  border: Border.all(color: look.plateRim, width: 4),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      exercise.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: look.body.copyWith(
                        color: look.cardInk,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        decoration: done ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    Text(
                      status,
                      style: look.body.copyWith(
                        color: playing ? look.accent : look.dim,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (done)
                Text(
                  '✓',
                  style: look.body.copyWith(
                    color: look.tick,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
