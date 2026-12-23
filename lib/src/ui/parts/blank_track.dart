import 'package:gerak/moves.dart' show Eases;
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../domain/exercise_form.dart';
import '../../look/look.dart';
import '../../motion/editor_motion.dart';
import '../../motion/editor_stage.dart';
import '../../state/editor_controller.dart';
import 'cover_face.dart';
import 'idea_chip.dart';
import 'track_row.dart';

/// The blank track at the top of Add's list, the Library's blank album as a track: a tap opens it
/// where it lies into the form of a new exercise, or a pencil in the list opens it to change one of
/// the user's own. Its edge is dashed until it has a name.
///
/// It takes the open form's height all along and grows inside that, so nothing around it moves; the
/// room under it lets taps through to the list.
class BlankTrack extends StatelessWidget {
  const BlankTrack({super.key});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final editor = context.watch<EditorController>();
    final named = editor.form?.named ?? false;
    final size = editor.formSize;
    final radius = look.radius.clamp(0, 16).toDouble();
    return Moved(
      node: context.read<EditorStage>().node('blank track'),
      builder: (context, pose, form) {
        final row = pose['row'] ?? 1;
        final shown = pose['form'] ?? 0;
        return Container(
          height: formHeight,
          alignment: Alignment.topCenter,
          child: SizedBox(
            height: blankHeight + (size - blankHeight) * (pose['open'] ?? 0),
            child: CustomPaint(
              painter: SleevePainter(
                named ? look.accentMark : look.dim,
                Color.lerp(look.surface, look.page, shown)!,
                radius,
                dashed: !named,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(radius),
                child: Stack(
                  children: [
                    if (row > 0)
                      Positioned(
                        key: const ValueKey<String>('shut'),
                        left: 0,
                        right: 0,
                        top: 0,
                        height: blankHeight,
                        child: Opacity(opacity: row, child: const _Row()),
                      ),
                    // Built only while it is open, so its name field takes the keyboard each time;
                    // keyed, so it keeps what it shows as the row comes back under it.
                    if (editor.form != null || shown > 0)
                      Positioned(
                        key: const ValueKey<String>('open'),
                        left: 0,
                        right: 0,
                        top: 0,
                        height: size,
                        child: Opacity(opacity: shown, child: form),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
      child: const _Form(),
    );
  }
}

/// The blank track shut: "New exercise", with a plus.
class _Row extends StatelessWidget {
  const _Row();

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: const ValueKey<String>('new exercise'),
        onTap: context.read<EditorController>().makeExercise,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: look.accent,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.add, size: 22, color: look.onAccent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      look.loud('New exercise'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: look.display.copyWith(
                        color: look.ink,
                        fontSize: 17,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Name your own, use it in any workout',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: look.note,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The blank track open: the exercise's name, typed in, whether a new one's sets are counted in reps
/// or time, and its sets, reps (or time) and rest. It keeps what
/// it last showed while it shuts.
class _Form extends StatefulWidget {
  const _Form();

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  ExerciseForm? _last;

  /// The number the new track would take.
  int _number = 1;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final editor = context.watch<EditorController>();
    final stage = context.read<EditorStage>();
    if (editor.form != null) _number = editor.draft.exercises.length + 1;
    final form = _last = editor.form ?? _last ?? ExerciseForm.blank;
    final name = look.display.copyWith(color: look.ink, fontSize: 26);
    return IgnorePointer(
      ignoring: editor.form == null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 12, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (!form.changing) ...[
                  Text(
                    '$_number'.padLeft(2, '0'),
                    style: name.copyWith(color: look.accentMark),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: SizedBox(
                    height: 40,
                    child: TypedText(
                      // A field of its own for each exercise, so one's letters don't fall away as
                      // another's drop in.
                      key: ValueKey<String?>(form.id),
                      text: form.name,
                      onChanged: editor.nameExercise,
                      engine: stage.engine,
                      reduced: stage.reduced,
                      letterName: 'exercise letter',
                      fieldKey: const ValueKey<String>('exercise name'),
                      maxLength: maxExerciseName,
                      textCapitalization: TextCapitalization.sentences,
                      autofocus: !form.changing,
                      caret: look.accentMark,
                      hint: look.loud('Name it'),
                      hintStyle: name.copyWith(
                        color: look.dim.withValues(alpha: 0.6),
                      ),
                      style: name,
                    ),
                  ),
                ),
              ],
            ),
            Container(height: 2, color: look.line),
            const SizedBox(height: 6),
            if (!form.changing) _CountIn(form: form),
            const SizedBox(height: 4),
            TrackSettings(
              id: 'form',
              sets: form.sets,
              reps: form.reps,
              seconds: form.timed ? form.seconds : null,
              restSeconds: form.restSeconds,
              fontSize: 20,
              wideFlex: 5,
              onChange: editor.changeForm,
            ),
          ],
        ),
      ),
    );
  }
}

/// "Count each set in" Reps or Time, for a new exercise: one made stays what it was made as.
class _CountIn extends StatelessWidget {
  final ExerciseForm form;

  const _CountIn({required this.form});

  @override
  Widget build(BuildContext context) => SizedBox(
    height: countInHeight,
    child: Row(
      children: [
        Expanded(
          child: Text('Count each set in', style: Look.of(context).note),
        ),
        _RepsOrTime(form: form),
      ],
    ),
  );
}

/// How tall the row that picks reps or time is, in px.
const countInHeight = 48.0;

/// Reps and Time side by side, the picked one filled with the accent, which slides from one to the
/// other. One named like an exercise on the list is counted as that one is, and the other can't be
/// picked.
class _RepsOrTime extends StatelessWidget {
  final ExerciseForm form;

  const _RepsOrTime({required this.form});

  static const _width = 76.0;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final editor = context.watch<EditorController>();
    final stage = context.read<EditorStage>();
    final radius = (look.radius * 0.6).clamp(0, 11).toDouble();
    final fixed = editor.match != null;
    Widget side(String text, {required bool time}) {
      final on = form.timed == time;
      return Semantics(
        button: true,
        selected: on,
        enabled: on || !fixed,
        label: 'Count each set in ${text.toLowerCase()}',
        excludeSemantics: true,
        child: GestureDetector(
          key: ValueKey<String>('count in ${text.toLowerCase()}'),
          behavior: HitTestBehavior.opaque,
          onTap: on || fixed ? null : () => editor.countIn(time: time),
          child: SizedBox(
            width: _width,
            height: countInHeight,
            child: Center(
              child: Text(
                look.loud(text),
                style: look.body.copyWith(
                  color: on
                      ? look.onAccent
                      : look.dim.withValues(alpha: fixed ? 0.5 : 1),
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      );
    }

    final fill = DecoratedBox(
      decoration: BoxDecoration(
        color: look.accent,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
    return SizedBox(
      width: _width * 2 + 6,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            height: 40,
            decoration: BoxDecoration(
              color: look.surface,
              borderRadius: BorderRadius.circular(radius + 3),
              border: Border.all(color: look.line),
            ),
          ),
          Positioned(
            // With reduced motion it is on the other side at once.
            left: stage.reduced && form.timed ? 3 + _width : 3,
            width: _width,
            height: 34,
            child: stage.reduced
                ? fill
                : EasedValue<double>(
                    engine: stage.engine,
                    value: form.timed ? 1 : 0,
                    lerp: (a, b, t) => a + (b - a) * t,
                    ms: 220,
                    ease: Eases.cubicOut,
                    name: 'count in',
                    builder: (context, at, child) => Transform.translate(
                      offset: Offset(_width * at, 0),
                      child: child,
                    ),
                    child: fill,
                  ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [side('Reps', time: false), side('Time', time: true)],
          ),
        ],
      ),
    );
  }
}

/// What shows under the open blank track: a line on what Add or Save will do, names to pick (ideas
/// while it has no name, then those on the list that hold what is typed), and Remove for one of
/// the user's own.
class UnderForm extends StatelessWidget {
  const UnderForm({super.key});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final editor = context.watch<EditorController>();
    final form = editor.form;
    if (form == null) return const SizedBox.shrink();
    final match = editor.match;
    final near = editor.near;
    final ideas = form.changing || form.name.isNotEmpty
        ? const <String>[]
        : [
            for (final idea in form.timed ? timedIdeas : exerciseIdeas)
              if (editor.store.named(idea) == null) idea,
          ];
    final said = switch (form) {
      _ when form.changing && match != null =>
        '${match.name} is already on your list. Pick another name.',
      _ when form.changing =>
        'A new name shows everywhere. Workouts that already have it keep '
            'their own sets, ${form.timed ? 'time' : 'reps'} and rest.',
      _ when !form.named && ideas.isNotEmpty => 'Try one',
      _ when editor.formOnDraft =>
        '${match?.name ?? form.name.trim()} is already in this workout.',
      _ when match != null =>
        'You already have ${match.name}. This adds that one, with its best '
            'set.',
      _ when near.isNotEmpty => 'Already on the list',
      _ => 'Kept in Yours, ready for your other workouts.',
    };
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        MediaQuery.paddingOf(context).bottom + 12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(said, style: look.note.copyWith(height: 1.4)),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              for (final idea in ideas)
                IdeaChip(
                  idea,
                  key: ValueKey<String>('exercise idea $idea'),
                  onPressed: () => editor.typeExercise(idea),
                ),
              for (final exercise in near)
                IdeaChip(
                  exercise.name,
                  key: ValueKey<String>('near ${exercise.id}'),
                  onPressed: () => editor.nameExercise(exercise.name),
                ),
            ],
          ),
          if (form.changing)
            TextButton.icon(
              key: const ValueKey<String>('remove exercise'),
              onPressed: editor.removeExercise,
              style: TextButton.styleFrom(
                foregroundColor: look.accentMark,
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
              icon: const Icon(Icons.delete_outline, size: 20),
              label: Text(
                'Remove from your exercises',
                style: look.body.copyWith(
                  color: look.accentMark,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
