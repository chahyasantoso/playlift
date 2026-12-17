import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../domain/history.dart';
import '../look/look.dart';
import '../state/history_store.dart';
import '../state/library_controller.dart';
import 'parts/recent_shelf.dart';

/// A past session's details, in a sheet that comes up over the Library: when it was, how long it
/// took, and each exercise's sets with their reps and times. Tap outside it or its handle to put
/// it away.
class RecentSheet extends StatelessWidget {
  const RecentSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final library = context.watch<LibraryController>();
    final stage = library.stage;
    final open = library.viewing;
    final session = library.shown;
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight * 0.62;
        return Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                ignoring: !open,
                child: GestureDetector(
                  key: const ValueKey<String>('recent scrim'),
                  onTap: () => library.view(null),
                  child: Moved(
                    node: stage.node('recent scrim'),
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
                // `down` is the share of the sheet below the screen's edge.
                child: Moved(
                  node: stage.node('recent sheet'),
                  // All the way down it isn't drawn at all.
                  builder: (context, pose, child) =>
                      switch (pose['down'] ?? 1) {
                        >= 1 => const SizedBox.shrink(),
                        final down => FractionalTranslation(
                          translation: Offset(0, down),
                          child: child,
                        ),
                      },
                  child: session == null
                      ? const SizedBox.shrink()
                      : _Sheet(session: session),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Sheet extends StatelessWidget {
  final PastSession session;

  const _Sheet({required this.session});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final history = context.read<HistoryStore>();
    final library = context.read<LibraryController>();
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Container(
      decoration: BoxDecoration(
        color: look.surface,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(look.radius + 10),
        ),
      ),
      padding: EdgeInsets.only(bottom: bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            key: const ValueKey<String>('recent close'),
            behavior: HitTestBehavior.opaque,
            onTap: () => library.view(null),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 10, 24, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: look.line,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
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
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              children: [
                for (final e in session.exercises) _Exercise(exercise: e),
              ],
            ),
          ),
        ],
      ),
    );
  }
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
