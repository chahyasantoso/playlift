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
          Row(
            children: [
              Expanded(
                child: _Stepper(
                  id: '$id sets',
                  label: 'Sets',
                  onChange: _on(Setting.sets),
                  value: _Count(exercise.sets),
                ),
              ),
              Expanded(
                child: _Stepper(
                  id: '$id reps',
                  label: 'Reps',
                  onChange: _on(Setting.reps),
                  value: _Count(exercise.reps),
                ),
              ),
              Expanded(
                child: _Stepper(
                  id: '$id rest',
                  label: 'Rest',
                  onChange: _on(Setting.rest),
                  value: _Rest(exercise.restSeconds),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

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

  const _Stepper({
    required this.id,
    required this.label,
    required this.value,
    required this.onChange,
  });

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    Widget button(String sign, int step, IconData icon) => SizedBox.square(
      dimension: 34,
      child: IconButton(
        key: ValueKey<String>('$id $sign'),
        tooltip: '${step > 0 ? 'More' : 'Fewer'} ${label.toLowerCase()}',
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
        Text(
          look.loud(label),
          style: look.body.copyWith(color: look.dim, fontSize: 10),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            button('-', -1, Icons.remove),
            // On a narrow phone a long value (a rest of 1:30) shrinks to fit between − and +.
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: DefaultTextStyle.merge(
                  style: look.display.copyWith(color: look.ink, fontSize: 18),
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

/// A rest, as minutes and seconds, each rolling as it changes.
class _Rest extends StatelessWidget {
  final int seconds;

  const _Rest(this.seconds);

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style;
    return Semantics(
      label: '$seconds seconds',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          RollingNumber(seconds ~/ 60, style: style),
          Text(':', style: style),
          RollingNumber(seconds % 60, digits: 2, pad: true, style: style),
        ],
      ),
    );
  }
}
