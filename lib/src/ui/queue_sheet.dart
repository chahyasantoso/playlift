import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../domain/session.dart';
import '../domain/workout.dart';
import '../look/look.dart';
import '../motion/motion_stage.dart';
import '../motion/player_stage.dart';
import '../state/player_controller.dart';

/// How far a row is dragged sideways before letting go sends it to the end, in px.
const sendOffDrag = 72.0;

/// Opens the queue in Flutter's own bottom sheet over Now playing: it drags down to close, and
/// the phone's back closes it too. gerak moves what is in it and behind it, following the sheet.
Future<void> showQueueSheet(BuildContext context) {
  // Read, not watched: this runs from a tap.
  final look = context.read<LookChoice>().look;
  final stage = context.read<PlayerStage>();
  final player = context.read<PlayerController>();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: look.surface,
    barrierColor: look.page.withValues(alpha: 0.6),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(look.radius + 10),
      ),
    ),
    routeSettings: const RouteSettings(name: 'queue'),
    builder: (_) => MultiProvider(
      providers: [
        Provider<PlayerStage>.value(value: stage),
        Provider<MotionStage>.value(value: stage),
        ChangeNotifierProvider<PlayerController>.value(value: player),
      ],
      child: const QueueSheet(),
    ),
  );
}

/// What the queue's sheet holds: the exercise playing now, what is up next, and what is done.
/// Tap one up next to play it; swipe one aside to do it later, and the rows glide into their new
/// places.
class QueueSheet extends StatefulWidget {
  const QueueSheet({super.key});

  @override
  State<QueueSheet> createState() => _QueueSheetState();
}

class _QueueSheetState extends State<QueueSheet> {
  RouteValue? _route;
  void Function()? _arrive;
  double _swipe = 0;

  /// The session the rows were last drawn from: once the sheet is on its way down, it keeps
  /// showing this, so nothing moves under the finger's choice as it goes.
  Session? _drawn;

  PlayerStage get _stage => context.read<PlayerStage>();
  PlayerController get _player => context.read<PlayerController>();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_route != null) return;
    // The sheet's own route leads: as it opens, closes or follows the finger, so do the rows and
    // Now playing behind it.
    final route = ModalRoute.of(context)!;
    _route = routeValue(_stage.engine, route);
    _follow();
    // Once the sheet is nearly up, its rows come in one after another.
    _arrive = _stage.queue.arrive(
      _route!.value,
      now: route.animation?.value ?? 1,
      order: _order(),
    );
  }

  @override
  void dispose() {
    _arrive?.call();
    _route?.stop();
    super.dispose();
  }

  List<int> _order() => [for (final row in _rows(_player.session)) row.card];

  void _follow() => _stage.queue.follow(_route!.value, order: _order());

  // The sheet goes down as it is, and the plate turns over to the picked exercise behind it.
  void _play(String id) {
    Navigator.of(context).pop();
    _player.send(Picked(id));
  }

  void _later(int card, String id) {
    final sent = _swipe.abs() > sendOffDrag;
    _swipe = 0;
    _stage.queue.drag(card, 0);
    if (!sent) return;
    relayout(_stage.queue.rows, () => _player.send(SentToEnd(id)));
    _follow();
  }

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final live = context.watch<PlayerController>().session;
    final closing = !(ModalRoute.of(context)?.isActive ?? true);
    final session = closing ? _drawn ?? live : live;
    _drawn = session;
    final rows = _rows(session);
    final label = look.body.copyWith(
      color: look.dim,
      fontSize: 11,
      fontWeight: FontWeight.w700,
    );
    final children = <Widget>[];
    String? section;
    for (final row in rows) {
      if (row.section != section) {
        section = row.section;
        children.add(
          Padding(
            padding: EdgeInsets.only(top: children.isEmpty ? 4 : 14, bottom: 8),
            child: Text(look.loud(section), style: label),
          ),
        );
      }
      children.add(_row(look, session, row));
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            key: const ValueKey<String>('queue close'),
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.of(context).pop(),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  look.loud('Queue'),
                  style: look.display.copyWith(fontSize: 26, color: look.ink),
                ),
                const Spacer(),
                Text(
                  '${session.ticked} of ${session.queue.length} done',
                  style: look.body.copyWith(color: look.dim),
                ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Tap one to play it. Swipe one aside to do it later.',
            style: look.body.copyWith(color: look.dim, fontSize: 12),
          ),
          const SizedBox(height: 6),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(Look look, Session session, _Row row) {
    final stage = _stage;
    final exercise = row.exercise;
    final id = exercise.id;
    final card = row.card;
    final playing = row.kind == _Kind.playing;
    final next = row.kind == _Kind.next;
    final done = row.kind == _Kind.done;
    final progress = session.progressOf(id);
    final status = playing
        ? 'set ${(progress.sets + 1).clamp(1, exercise.sets)} of ${exercise.sets}'
        : done
        ? 'Done · ${progress.sets} sets · ${progress.reps} reps'
        : progress.sets > 0
        ? '${progress.sets} of ${exercise.sets} sets'
        : '${exercise.sets} × ${exercise.reps}';
    final statusStyle = look.body.copyWith(color: look.dim, fontSize: 12);
    // A done row lies flat on the sheet (no fill, no border) below the raised rows still to do;
    // its border stays, unseen, so nothing in it shifts.
    final face = Container(
      height: playing ? 72 : 58,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: done ? null : look.card,
        borderRadius: BorderRadius.circular(look.radius * 0.7),
        border: Border.all(
          color: playing
              ? look.accentMark
              : done
              ? const Color(0x00000000)
              : look.line,
          width: playing ? 2 : 1,
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            child: switch (row.kind) {
              _Kind.playing => _MiniPlate(
                look: look,
                cover: Color(session.workout.cover),
                spin: stage.node('queue plate'),
              ),
              _Kind.next => Text(
                '${row.number}',
                style: look.display.copyWith(color: look.dim, fontSize: 18),
              ),
              _Kind.done => Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  key: ValueKey<String>('queue tick $id'),
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: look.tick,
                  ),
                  child: Icon(Icons.check, size: 18, color: look.card),
                ),
              ),
            },
          ),
          const SizedBox(width: 8),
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
                    color: done ? look.dim : look.cardInk,
                    fontSize: playing ? 17 : 15,
                    fontWeight: FontWeight.w700,
                    decoration: done ? TextDecoration.lineThrough : null,
                    decorationColor: look.dim,
                  ),
                ),
                if (playing)
                  Row(
                    children: [
                      _Pill(look: look, text: look.loud('Playing')),
                      const SizedBox(width: 6),
                      Text(status, maxLines: 1, style: statusStyle),
                    ],
                  )
                else
                  Text(status, maxLines: 1, style: statusStyle),
              ],
            ),
          ),
        ],
      ),
    );
    return Moved(
      node: stage.node('queue row $card'),
      child: Moved(
        node: stage.node('queue row $card in'),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Stack(
            children: [
              // What a swipe shows under the row: it goes to the end, to do later.
              if (next)
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: look.accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(look.radius * 0.7),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: Row(
                        children: [
                          for (final side in [0, 1]) ...[
                            if (side == 1) const Spacer(),
                            Icon(
                              Icons.update,
                              color: look.accentMark,
                              size: 18,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              look.loud('Later'),
                              style: look.body.copyWith(
                                color: look.accentMark,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              Moved(
                node: stage.node('queue row $card swipe'),
                child: GestureDetector(
                  key: ValueKey<String>('queue card $id'),
                  behavior: HitTestBehavior.opaque,
                  onTap: next ? () => _play(id) : null,
                  onHorizontalDragStart: next ? (_) => _swipe = 0 : null,
                  onHorizontalDragUpdate: next
                      ? (details) {
                          _swipe += details.delta.dx;
                          stage.queue.drag(card, _swipe);
                        }
                      : null,
                  onHorizontalDragEnd: next ? (_) => _later(card, id) : null,
                  child: face,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _Kind { playing, next, done }

/// "Playing" as a small pill in the accent, with [Look.onAccent] text, so it reads in every look.
class _Pill extends StatelessWidget {
  final Look look;
  final String text;

  const _Pill({required this.look, required this.text});

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey<String>('queue playing pill'),
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
    decoration: BoxDecoration(
      color: look.accent,
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(
      text,
      style: look.body.copyWith(
        color: look.onAccent,
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.4,
      ),
    ),
  );
}

/// One row of the sheet: exercise [card] of the workout, which section it is in, and its number
/// up next.
typedef _Row = ({
  int card,
  Exercise exercise,
  _Kind kind,
  String section,
  int number,
});

/// The sheet's rows, top to bottom: the exercise playing, then the rest of the queue still to do,
/// in the queue's order, then the done ones.
List<_Row> _rows(Session session) {
  final exercises = session.workout.exercises;
  int cardOf(String id) => exercises.indexWhere((e) => e.id == id);
  final playing = session.playing;
  final rows = <_Row>[];
  if (playing != null && !session.isDone(playing)) {
    rows.add((
      card: cardOf(playing),
      exercise: session.exercise(playing),
      kind: _Kind.playing,
      section: 'Now playing',
      number: 0,
    ));
  }
  var number = 0;
  for (final id in session.queue) {
    if (id == playing || session.isDone(id)) continue;
    rows.add((
      card: cardOf(id),
      exercise: session.exercise(id),
      kind: _Kind.next,
      section: 'Up next',
      number: ++number,
    ));
  }
  for (final id in session.queue) {
    if (!session.isDone(id)) continue;
    rows.add((
      card: cardOf(id),
      exercise: session.exercise(id),
      kind: _Kind.done,
      section: 'Done',
      number: 0,
    ));
  }
  return rows;
}

/// The plate in small, beside the exercise playing: it spins when Now playing's own plate does.
class _MiniPlate extends StatelessWidget {
  final Look look;
  final Color cover;
  final GerakNode spin;

  const _MiniPlate({
    required this.look,
    required this.cover,
    required this.spin,
  });

  @override
  Widget build(BuildContext context) => Moved(
    node: spin,
    child: Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: look.plateTinted ? cover : look.plateFace,
        border: Border.all(color: look.plateRim, width: 4),
      ),
      child: Stack(
        children: [
          Center(
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: look.plateRim,
              ),
            ),
          ),
          // A mark near the edge, so the turn shows.
          Align(
            alignment: const Alignment(0, -0.72),
            child: Container(
              width: 4,
              height: 4,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: look.accent,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
