import 'package:material_ui/material_ui.dart';

import '../../domain/draft.dart';
import '../../domain/workout.dart';
import '../../look/look.dart';
import 'rolling_number.dart';

/// One exercise in the editor's list, as a track: its number, its name, and its sets, reps and
/// rest, each with a minus and a plus. The numbers roll as they change.
class TrackRow extends StatelessWidget {
  final int number;
  final Exercise exercise;

  /// Whether it is lifted to be moved.
  final bool lifted;

  /// Called with a setting and a step, +1 or -1; null when the row is on its way out.
  final void Function(Setting setting, int step)? onChange;

  const TrackRow({
    super.key,
    required this.number,
    required this.exercise,
    this.lifted = false,
    this.onChange,
  });

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final id = exercise.id;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 5),
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 6),
      decoration: BoxDecoration(
        color: look.surface,
        borderRadius: BorderRadius.circular(look.radius.clamp(0, 16)),
        border: Border.all(
          color: lifted ? look.accentMark : look.line,
          width: lifted ? 2 : 1,
        ),
        boxShadow: [
          if (lifted)
            const BoxShadow(
              color: Color(0x44000000),
              blurRadius: 18,
              offset: Offset(0, 10),
            ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              RollingNumber(
                number,
                digits: 2,
                pad: true,
                style: look.display.copyWith(
                  color: look.accentMark,
                  fontSize: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  look.loud(exercise.name),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: look.display.copyWith(color: look.ink, fontSize: 18),
                ),
              ),
              Icon(Icons.drag_indicator, size: 18, color: look.dim),
            ],
          ),
          const SizedBox(height: 2),
          TrackSettings(
            id: id,
            sets: exercise.sets,
            reps: exercise.reps,
            seconds: exercise.seconds,
            restSeconds: exercise.restSeconds,
            onChange: onChange,
          ),
        ],
      ),
    );
  }
}

/// Sets, reps (or the time each is held) and rest side by side, each between a minus and a plus: a track's in the editor, and
/// the ones an exercise of the user's own starts with. [id] begins the buttons' keys, as in
/// `curl reps +`.
class TrackSettings extends StatelessWidget {
  final String id;
  final int sets;
  final int reps;

  /// How long each set is held, for a timed exercise: it shows in place of [reps].
  final int? seconds;
  final int restSeconds;

  /// How big the values between the buttons are.
  final double fontSize;

  /// How wide the reps (or the hold) and the rest are, with the sets 4: more, and a clock keeps its
  /// size between the buttons.
  final int wideFlex;

  /// Called with a setting and a step, +1 or -1; null when nothing can be changed.
  final void Function(Setting setting, int step)? onChange;

  const TrackSettings({
    super.key,
    required this.id,
    required this.sets,
    required this.reps,
    this.seconds,
    required this.restSeconds,
    required this.onChange,
    this.fontSize = 18,
    this.wideFlex = 4,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final (key, label, setting, value) in [
        ('sets', 'Sets', Setting.sets, _Count(sets)),
        if (seconds case final seconds?)
          ('time', 'Time', Setting.time, _Clock(seconds))
        else
          ('reps', 'Reps', Setting.reps, _Count(reps)),
        ('rest', 'Rest', Setting.rest, _Clock(restSeconds)),
      ])
        Expanded(
          flex: setting == Setting.sets ? 4 : wideFlex,
          child: _Stepper(
            id: '$id $key',
            label: label,
            onChange: _on(setting),
            value: value,
            fontSize: fontSize,
          ),
        ),
    ],
  );

  void Function(int step)? _on(Setting setting) => switch (onChange) {
    final change? => (step) => change(setting, step),
    null => null,
  };
}

/// One setting: its label, and its value between a minus and a plus.
class _Stepper extends StatelessWidget {
  final String id;
  final String label;
  final Widget value;
  final void Function(int step)? onChange;
  final double fontSize;

  const _Stepper({
    required this.id,
    required this.label,
    required this.value,
    required this.onChange,
    required this.fontSize,
  });

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    Widget button(String sign, int step, IconData icon) => SizedBox.square(
      dimension: 34,
      child: IconButton(
        key: ValueKey<String>('$id $sign'),
        tooltip:
            '${step > 0
                ? 'More'
                : label == 'Time'
                ? 'Less'
                : 'Fewer'} ${label.toLowerCase()}',
        padding: EdgeInsets.zero,
        iconSize: 18,
        color: look.ink,
        onPressed: switch (onChange) {
          final change? => () => change(step),
          null => null,
        },
        icon: Icon(icon),
      ),
    );
    return Column(
      children: [
        Text(look.loud(label), style: look.caption.copyWith(fontSize: 10)),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            button('-', -1, Icons.remove),
            // On a narrow phone a long value (a rest of 1:30) shrinks to fit between − and +.
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: DefaultTextStyle.merge(
                  style: look.display.copyWith(
                    color: look.ink,
                    fontSize: fontSize,
                  ),
                  child: value,
                ),
              ),
            ),
            button('+', 1, Icons.add),
          ],
        ),
      ],
    );
  }
}

/// A count that rolls as it changes.
class _Count extends StatelessWidget {
  final int count;

  const _Count(this.count);

  @override
  Widget build(BuildContext context) => RollingNumber(
    count,
    digits: 2,
    style: DefaultTextStyle.of(context).style,
  );
}

/// A rest or a hold, as minutes and seconds, each rolling as it changes.
class _Clock extends StatelessWidget {
  final int seconds;

  const _Clock(this.seconds);

  @override
  Widget build(BuildContext context) => RollingClock(
    seconds,
    style: DefaultTextStyle.of(context).style,
    semanticsLabel: '$seconds seconds',
  );
}
