import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../domain/history.dart';
import '../look/look.dart';
import '../motion/library_stage.dart';
import '../state/history_store.dart';
import 'parts/recent_shelf.dart';

/// Opens past [session]'s details in Flutter's own bottom sheet over the Library: when it was, how
/// long it took, and each exercise's sets with their reps and times. It drags down to close, and
/// the phone's back closes it too; gerak steps the Library back and brings the rows in, following
/// the sheet.
Future<void> showRecentSheet(BuildContext context, PastSession session) {
  // Read, not watched: this runs from a tap.
  final look = context.read<LookChoice>().look;
  final stage = context.read<LibraryStage>();
  final history = context.read<HistoryStore>();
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
    routeSettings: const RouteSettings(name: 'recent'),
    builder: (_) => MultiProvider(
      providers: [
        Provider<LibraryStage>.value(value: stage),
        ChangeNotifierProvider<HistoryStore>.value(value: history),
      ],
      child: RecentSheet(session: session),
    ),
  );
}

/// What a past session's sheet holds.
class RecentSheet extends StatefulWidget {
  final PastSession session;

  const RecentSheet({super.key, required this.session});

  @override
  State<RecentSheet> createState() => _RecentSheetState();
}

class _RecentSheetState extends State<RecentSheet> {
  RouteValue? _route;
  void Function()? _arrive;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_route != null) return;
    final stage = context.read<LibraryStage>();
    final route = ModalRoute.of(context)!;
    _route = routeValue(stage.engine, route);
    // The header is row 0, then each exercise.
    _arrive = stage.followRecent(
      _route!.value,
      route.animation?.value ?? 1,
      widget.session.exercises.length + 1,
    );
  }

  @override
  void dispose() {
    _arrive?.call();
    _route?.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Sheet(session: widget.session);
}

class _Sheet extends StatelessWidget {
  final PastSession session;

  const _Sheet({required this.session});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final history = context.read<HistoryStore>();
    final stage = context.read<LibraryStage>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Row(
            stage: stage,
            row: 0,
            child: GestureDetector(
              key: const ValueKey<String>('recent close'),
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(context).pop(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: Color(session.cover),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          look.loud(session.title),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: look.display.copyWith(
                            fontSize: 26,
                            color: look.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${dayOf(session.finishedAt, history.now())} · '
                    '${minutes(session.ms)} · ${session.sets} sets · '
                    '${session.reps} reps',
                    style: look.body.copyWith(color: look.dim),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, e) in session.exercises.indexed)
                    _Row(
                      stage: stage,
                      row: i + 1,
                      child: _Exercise(exercise: e),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Row [row] of the sheet: its outer node follows the sheet as the finger pulls it, and its inner
/// one plays the row's way in.
class _Row extends StatelessWidget {
  final LibraryStage stage;
  final int row;
  final Widget child;

  const _Row({required this.stage, required this.row, required this.child});

  @override
  Widget build(BuildContext context) => Moved(
    node: stage.node('recent row $row'),
    child: Moved(node: stage.node('recent row $row in'), child: child),
  );
}

/// One exercise of the session: its name, then each set's reps over the time it took.
class _Exercise extends StatelessWidget {
  final PastExercise exercise;

  const _Exercise({required this.exercise});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final best = exercise.best;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            look.loud(exercise.name),
            style: look.body.copyWith(
              color: look.ink,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < exercise.logged.length; i++)
                _SetChip(
                  reps: exercise.logged[i],
                  ms: i < exercise.times.length ? exercise.times[i] : null,
                  top:
                      best != null &&
                      Best(
                            exercise.logged[i],
                            i < exercise.times.length
                                ? exercise.times[i]
                                : null,
                          ) ==
                          best,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One set: its reps, and under them how long it took (a dash when it was logged without Play).
/// The session's best set of the exercise is filled with the accent.
class _SetChip extends StatelessWidget {
  final int reps;
  final int? ms;
  final bool top;

  const _SetChip({required this.reps, required this.ms, required this.top});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final ink = top ? look.onAccent : look.ink;
    return Container(
      width: 58,
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: top ? look.accent : look.page,
        borderRadius: BorderRadius.circular(look.radius * 0.6),
        border: Border.all(color: top ? look.accent : look.line),
      ),
      child: Column(
        children: [
          Text(
            '$reps',
            style: look.display.copyWith(color: ink, fontSize: 20, height: 1),
          ),
          const SizedBox(height: 2),
          Text(
            switch (ms) {
              final ms? => clock(ms),
              null => '–',
            },
            style: look.body.copyWith(
              color: top ? ink : look.dim,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}
