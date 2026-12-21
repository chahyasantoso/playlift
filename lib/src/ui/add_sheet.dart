import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../domain/workout.dart';
import '../look/look.dart';
import '../motion/editor_stage.dart';
import '../motion/motion_stage.dart';
import '../state/editor_controller.dart';
import 'look_sheet.dart';
import 'parts/accent_button.dart';
import 'parts/rolling_number.dart';

/// Opens Add's list of exercises in Flutter's own bottom sheet over the editor, [height] tall:
/// it drags down to close, and the phone's back or a tap above it closes it too. The sheet's way
/// up is [animation], which the editor owns, so the tracks behind can keep room for the sheet
/// as it moves. gerak moves the rows in it, following the sheet.
Future<void> showAddSheet(
  BuildContext context, {
  required double height,
  required AnimationController animation,
}) {
  final stage = context.read<EditorStage>();
  return showLookSheet<void>(
    context,
    name: 'add',
    height: height,
    animation: animation,
    // Light, so the tracks above stay in view as each pick drops in.
    veil: 0.25,
    providers: [
      Provider<EditorStage>.value(value: stage),
      Provider<MotionStage>.value(value: stage),
      ChangeNotifierProvider<EditorController>.value(
        value: context.read<EditorController>(),
      ),
    ],
    child: const AddSheet(),
  );
}

/// The exercises still to add: a tap drops one into the tracks, and the rows under it glide up
/// to close the gap. Done closes the sheet.
class AddSheet extends StatefulWidget {
  const AddSheet({super.key});

  @override
  State<AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends State<AddSheet> with SheetFollow {
  EditorStage get _stage => context.read<EditorStage>();
  EditorController get _editor => context.read<EditorController>();

  @override
  MotionStage get stage => _stage;

  // As the sheet opens, closes or follows the finger, so do its rows.
  @override
  Value get sheet => _stage.addShare;

  @override
  void Function() opened(double now) =>
      _stage.addOpened(now, _order(_editor.draft.offered));

  /// Each exercise's row, by its place in the catalog, top to bottom.
  static List<int> _order(List<Exercise> offered) => [
    for (final exercise in offered) _card(exercise),
  ];

  static int _card(Exercise exercise) =>
      catalog.indexWhere((e) => e.id == exercise.id);

  // The picked row leaves, the rows under it glide up into the gap, and the rows follow the
  // sheet in their new order.
  void _pick(Exercise exercise) {
    final rows = _stage.addRows;
    relayout([
      for (final row in _order(_editor.draft.offered)) rows.hold(row),
    ], () => _editor.add(exercise));
    rows.follow(sheet, _order(_editor.draft.offered));
  }

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final offered = context.watch<EditorController>().draft.offered;
    final stage = _stage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 12, 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  look.loud('Add exercises'),
                  style: look.display.copyWith(color: look.ink, fontSize: 22),
                ),
              ),
              AccentButton(
                key: const ValueKey<String>('add done'),
                text: 'Done',
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            key: const ValueKey<String>('add list'),
            padding: EdgeInsets.only(
              bottom: MediaQuery.paddingOf(context).bottom + 20,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final exercise in offered)
                  SheetRow(
                    key: ValueKey<String>('add row ${exercise.id}'),
                    stage: stage,
                    name: 'add row ${_card(exercise)}',
                    child: ListTile(
                      key: ValueKey<String>('add ${exercise.id}'),
                      onTap: () => _pick(exercise),
                      title: Text(
                        exercise.name,
                        style: look.body.copyWith(
                          color: look.ink,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        '${exercise.sets} × ${exercise.reps} · rest '
                        '${clockText(exercise.restSeconds)}',
                        style: look.note,
                      ),
                      trailing: Icon(Icons.add_circle, color: look.accentMark),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
