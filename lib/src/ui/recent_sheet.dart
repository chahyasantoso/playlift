import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../domain/history.dart';
import '../look/look.dart';
import '../motion/past_details.dart';
import '../state/history_store.dart';
import '../motion/motion_stage.dart';
import 'look_sheet.dart';
import 'parts/fix_sets.dart';
import 'parts/recent_shelf.dart';
import 'parts/rolling_number.dart';

/// Opens past [session]'s details in Flutter's own bottom sheet, over the Library or Done: when it
/// was, how long it took, and each exercise's sets with their reps and times, which a tap puts
/// right. It drags down to close, and the phone's back closes it too; gerak, on the page's own
/// [stage], steps the page back and brings the rows in, following the sheet.
Future<void> showRecentSheet(
  BuildContext context,
  PastSession session, {
  required PastDetails stage,
}) => showLookSheet<void>(
  context,
  name: 'recent',
  providers: [
    Provider<PastDetails>.value(value: stage),
    ChangeNotifierProvider<HistoryStore>.value(
      value: context.read<HistoryStore>(),
    ),
  ],
  child: RecentSheet(session: session),
);

/// What a past session's sheet holds.
class RecentSheet extends StatefulWidget {
  final PastSession session;

  const RecentSheet({super.key, required this.session});

  @override
  State<RecentSheet> createState() => _RecentSheetState();
}

class _RecentSheetState extends State<RecentSheet> with SheetFollow {
  @override
  MotionStage get stage => context.read<PastDetails>();

  @override
  Value get sheet => context.read<PastDetails>().recentShare;

  // The header is row 0, then each exercise.
  @override
  void Function() opened(double now) => context
      .read<PastDetails>()
      .recentOpened(now, widget.session.exercises.length + 1);

  @override
  Widget build(BuildContext context) => _Sheet(
    // As it is kept now: a set may have been put right since.
    session:
        context.watch<HistoryStore>().session(widget.session.serial) ??
        widget.session,
  );
}

class _Sheet extends StatelessWidget {
  final PastSession session;

  const _Sheet({required this.session});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final history = context.read<HistoryStore>();
    final stage = context.read<PastDetails>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SheetRow(
            stage: stage,
            name: 'recent row 0',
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
                    SheetRow(
                      stage: stage,
                      name: 'recent row ${i + 1}',
                      child: _Exercise(serial: session.serial, exercise: e),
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

/// One exercise of the session: its name, then each set's reps over the time it took. A tap puts its
/// reps right.
class _Exercise extends StatelessWidget {
  /// The session's number in the history.
  final int serial;
  final PastExercise exercise;

  const _Exercise({required this.serial, required this.exercise});

  Future<void> _fix(BuildContext context) async {
    final history = context.read<HistoryStore>();
    final logged = await askToFixSets(
      context,
      title: exercise.name,
      logged: exercise.logged,
    );
    if (logged != null) history.fix(serial, exercise.id, logged);
  }

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final best = exercise.best;
    final column = Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  look.loud(exercise.name),
                  style: look.body.copyWith(
                    color: look.ink,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Icon(Icons.edit, size: 13, color: look.dim),
            ],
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
    return Semantics(
      button: true,
      hint: 'Fix its reps',
      child: GestureDetector(
        key: ValueKey<String>('fix past ${exercise.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _fix(context),
        child: column,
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
              final ms? => clockText((ms / 1000).round()),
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
