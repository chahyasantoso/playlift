import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../domain/session.dart';
import '../../look/look.dart';
import 'rolling_number.dart';

/// Lists the sets of [title] logged so far, each with − and + on its reps, in a dialog worn in the
/// look. Returns their reps as put right, or null when it is closed without Save.
Future<List<int>?> askToFixSets(
  BuildContext context, {
  required String title,
  required List<int> logged,
}) {
  // Read, not watched: this runs from a tap.
  final look = context.read<LookChoice>().look;
  return showDialog<List<int>>(
    context: context,
    builder: (_) => _FixSets(look: look, title: title, logged: logged),
  );
}

class _FixSets extends StatefulWidget {
  final Look look;
  final String title;
  final List<int> logged;

  const _FixSets({
    required this.look,
    required this.title,
    required this.logged,
  });

  @override
  State<_FixSets> createState() => _FixSetsState();
}

class _FixSetsState extends State<_FixSets> {
  late final List<int> _reps = [...widget.logged];

  void _nudge(int set, int by) =>
      setState(() => _reps[set] = (_reps[set] + by).clamp(minReps, maxReps));

  @override
  Widget build(BuildContext context) {
    final look = widget.look;
    Widget button(int set, int by) => SizedBox.square(
      dimension: 48,
      child: IconButton(
        key: ValueKey<String>('fix $set ${by < 0 ? '-' : '+'}'),
        tooltip: by < 0
            ? 'One rep fewer in set ${set + 1}'
            : 'One rep more in set ${set + 1}',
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
          Text('Put right the reps you logged.', style: look.note),
          const SizedBox(height: 8),
          for (var i = 0; i < _reps.length; i++)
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
                  width: 40,
                  child: Center(
                    child: RollingNumber(
                      _reps[i],
                      digits: 2,
                      style: look.display.copyWith(
                        color: look.ink,
                        fontSize: 22,
                      ),
                    ),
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
          onPressed: () => Navigator.of(context).pop(_reps),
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
