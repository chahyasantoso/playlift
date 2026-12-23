import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../domain/session.dart';
import '../../look/look.dart';
import 'rolling_number.dart';

/// Lists the sets of [title] logged so far, each with − and + on its reps (or by five seconds on how
/// long it was held, when [timed]), in a dialog worn in the look. Returns them as put right, or null
/// when it is closed without Save.
Future<List<int>?> askToFixSets(
  BuildContext context, {
  required String title,
  required List<int> logged,
  bool timed = false,
}) {
  // Read, not watched: this runs from a tap.
  final look = context.read<LookChoice>().look;
  return showDialog<List<int>>(
    context: context,
    builder: (_) =>
        _FixSets(look: look, title: title, logged: logged, timed: timed),
  );
}

class _FixSets extends StatefulWidget {
  final Look look;
  final String title;
  final List<int> logged;
  final bool timed;

  const _FixSets({
    required this.look,
    required this.title,
    required this.logged,
    required this.timed,
  });

  @override
  State<_FixSets> createState() => _FixSetsState();
}

class _FixSetsState extends State<_FixSets> {
  late final List<int> _logged = [...widget.logged];

  void _nudge(int set, int by) => setState(
    () => _logged[set] = widget.timed
        ? (_logged[set] + by * holdStep).clamp(1, maxHold)
        : (_logged[set] + by).clamp(minReps, maxReps),
  );

  @override
  Widget build(BuildContext context) {
    final look = widget.look;
    final number = look.display.copyWith(color: look.ink, fontSize: 22);
    Widget button(int set, int by) => SizedBox.square(
      dimension: 48,
      child: IconButton(
        key: ValueKey<String>('fix $set ${by < 0 ? '-' : '+'}'),
        tooltip:
            '${widget.timed ? '$holdStep seconds ${by < 0 ? 'less' : 'more'}' : 'One rep ${by < 0 ? 'fewer' : 'more'}'} in set ${set + 1}',
        color: look.ink,
        onPressed: () => _nudge(set, by),
        icon: Icon(by < 0 ? Icons.remove : Icons.add, size: 20),
      ),
    );
    return AlertDialog(
      backgroundColor: look.surface,
      title: Text(
        look.loud(widget.title),
        style: look.display.copyWith(color: look.ink, fontSize: 24),
      ),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Put right the ${widget.timed ? 'time' : 'reps'} you logged.',
            style: look.note,
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < _logged.length; i++)
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Set ${i + 1}',
                    style: look.body.copyWith(color: look.ink),
                  ),
                ),
                button(i, -1),
                SizedBox(
                  width: widget.timed ? 56 : 40,
                  child: Center(
                    child: widget.timed
                        ? RollingClock(_logged[i], style: number)
                        : RollingNumber(_logged[i], digits: 2, style: number),
                  ),
                ),
                button(i, 1),
              ],
            ),
        ],
      ),
      actions: [
        TextButton(
          key: const ValueKey<String>('fix cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text('Cancel', style: look.body.copyWith(color: look.dim)),
        ),
        TextButton(
          key: const ValueKey<String>('fix save'),
          onPressed: () => Navigator.of(context).pop(_logged),
          child: Text(
            'Save',
            style: look.body.copyWith(
              color: look.accentMark,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}
