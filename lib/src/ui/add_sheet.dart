import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../domain/workout.dart';
import '../look/look.dart';
import '../motion/editor_motion.dart';
import '../motion/editor_stage.dart';
import '../motion/motion_stage.dart';
import '../state/editor_controller.dart';
import 'look_sheet.dart';
import 'parts/accent_button.dart';
import 'parts/blank_track.dart';
import 'parts/rolling_number.dart';
import 'parts/undo_bar.dart';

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
    child: _KeyboardLift(
      height: height - kMinInteractiveDimension,
      child: const AddSheet(),
    ),
  );
}

/// Keeps [child] [height] tall, on top of the keyboard while that is up: the sheet rises with it.
/// (The sheet's drag handle takes `kMinInteractiveDimension` above it.)
class _KeyboardLift extends StatelessWidget {
  final double height;
  final Widget child;

  const _KeyboardLift({required this.height, required this.child});

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: SizedBox(height: height, child: child),
    );
  }
}

/// The exercises to add: a tap drops one into the tracks, and the rows under it glide up to close
/// the gap. The blank track on top makes a new one; the user's own come first under Yours, and
/// stay there, ticked, once they are in the workout. Done closes the sheet.
///
/// While the blank track is open the list gives way to it, Done to Add (or Save), and back goes to
/// the list first; pulled down, the sheet closes whatever it shows.
class AddSheet extends StatefulWidget {
  const AddSheet({super.key});

  @override
  State<AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends State<AddSheet> with SheetFollow {
  late final EditorStage _stage = context.read<EditorStage>();
  late final EditorController _editor = context.read<EditorController>();

  @override
  MotionStage get stage => _stage;

  // As the sheet opens, closes or follows the finger, so do its rows.
  @override
  Value get sheet => _stage.addShare;

  @override
  void Function() opened(double now) => _stage.addOpened(now, _order());

  @override
  void dispose() {
    _editor.sheetGone();
    super.dispose();
  }

  /// The sheet's rows top to bottom, by number: the blank track, the user's own exercises and
  /// Playlift's, each under its heading once there are both, and what is under the open form.
  List<int> _order() {
    final own = _editor.store.own;
    return [
      for (final key in [
        'blank',
        if (own.isNotEmpty) ...['yours', for (final e in own) e.id, 'playlift'],
        for (final e in _editor.draft.offered) e.id,
        'under form',
      ])
        _stage.addRow(key),
    ];
  }

  /// Runs [change], which may put rows on the list or take some off: rows that stay glide to their
  /// new places, and new ones come in. With reduced motion they are there at once.
  void _relist(VoidCallback change) {
    final rows = _stage.addRows;
    final before = _order();
    final staying = [for (final row in before) rows.hold(row)];
    if (_stage.reduced) {
      for (final row in staying) {
        row.cut();
      }
      change();
    } else {
      relayout(staying, change);
    }
    final after = _order();
    rows.follow(sheet, after);
    _stage.rowsIn([
      for (final row in after)
        if (!before.contains(row)) row,
    ]);
  }

  void _pick(Exercise exercise) {
    _editor.forgetRemoved();
    _relist(() => _editor.add(exercise));
  }

  void _keep() {
    FocusManager.instance.primaryFocus?.unfocus();
    _relist(_editor.keepForm);
  }

  void _back() {
    FocusManager.instance.primaryFocus?.unfocus();
    _editor.closeForm();
  }

  /// Something asked the sheet to close while the form is open: pulled down it goes, and the phone's
  /// back or a tap above it goes to the list first.
  void _leaveForm() {
    final pulled = ModalRoute.of(context)!.animation!.value < 1;
    pulled ? Navigator.of(context).pop() : _back();
  }

  @override
  Widget build(BuildContext context) {
    final editor = context.watch<EditorController>();
    final open = editor.form != null;
    return PopScope<void>(
      canPop: !open,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leaveForm();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(onBack: _back, onKeep: _keep),
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  top: blankHeight + 12,
                  child: Moved(
                    node: _stage.node('add list'),
                    child: IgnorePointer(
                      ignoring: open,
                      child: ExcludeSemantics(
                        excluding: open,
                        child: _list(context, editor),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  top: editor.formSize + 4,
                  child: IgnorePointer(
                    ignoring: !open,
                    child: Moved(
                      node: _stage.node('under form'),
                      child: SheetRow(
                        stage: _stage,
                        name: 'add row ${_stage.addRow('under form')}',
                        child: const UnderForm(),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  top: 4,
                  child: SheetRow(
                    stage: _stage,
                    name: 'add row ${_stage.addRow('blank')}',
                    child: const BlankTrack(),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: SafeArea(
                    top: false,
                    child: UndoBar(
                      node: _stage.node('own undo bar'),
                      text: switch (editor.removed) {
                        final gone?
                            when editor.store.uses(gone.id) ||
                                editor.draft.has(gone) =>
                          'Removed. Workouts that have it keep it',
                        final gone? => '${gone.name} removed',
                        null => null,
                      },
                      undoKey: 'undo remove exercise',
                      onUndo: () => _relist(_editor.undoRemove),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(BuildContext context, EditorController editor) {
    final own = editor.store.own;
    return SingleChildScrollView(
      key: const ValueKey<String>('add list'),
      padding: EdgeInsets.only(
        bottom: MediaQuery.paddingOf(context).bottom + 20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (own.isNotEmpty) ...[
            _heading(context, 'yours', 'Yours'),
            for (final exercise in own) _row(context, editor, exercise, true),
            _heading(context, 'playlift', 'From Playlift'),
          ],
          for (final exercise in editor.draft.offered)
            _row(context, editor, exercise, false),
        ],
      ),
    );
  }

  Widget _heading(BuildContext context, String row, String text) {
    final look = Look.of(context);
    return SheetRow(
      key: ValueKey<String>('add row $row'),
      stage: _stage,
      name: 'add row ${_stage.addRow(row)}',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
        child: Semantics(
          header: true,
          child: Text(look.loud(text), style: look.eyebrow),
        ),
      ),
    );
  }

  /// [exercise]'s row; one of the user's own has a pencil, and a tick once it is in the workout.
  Widget _row(
    BuildContext context,
    EditorController editor,
    Exercise exercise,
    bool own,
  ) {
    final look = Look.of(context);
    final usual = editor.store.usual(exercise);
    final added = own && editor.draft.has(exercise);
    return SheetRow(
      key: ValueKey<String>('add row ${exercise.id}'),
      stage: _stage,
      name: 'add row ${_stage.addRow(exercise.id)}',
      child: ListTile(
        key: ValueKey<String>('add ${exercise.id}'),
        onTap: added ? null : () => _pick(exercise),
        title: Text(
          exercise.name,
          style: look.body.copyWith(
            color: look.ink,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          '${added ? 'In this workout · ' : ''}'
          '${usual.sets} × ${countText(usual.goal, timed: usual.timed)} · rest '
          '${clockText(usual.restSeconds)}',
          style: look.note,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (own) ...[
              IconButton(
                key: ValueKey<String>('edit ${exercise.id}'),
                tooltip: 'Edit ${exercise.name}',
                color: look.dim,
                iconSize: 20,
                onPressed: () => editor.changeExercise(exercise),
                icon: const Icon(Icons.edit),
              ),
              const SizedBox(width: 8),
            ],
            Icon(
              added ? Icons.check : Icons.add_circle,
              color: look.accentMark,
            ),
          ],
        ),
      ),
    );
  }
}

/// The sheet's top: its title and Done, or, while the blank track is open, back, what it makes or
/// changes, and Add or Save.
class _Header extends StatelessWidget {
  final VoidCallback onBack;
  final VoidCallback onKeep;

  const _Header({required this.onBack, required this.onKeep});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final editor = context.watch<EditorController>();
    final form = editor.form;
    return Padding(
      padding: EdgeInsets.fromLTRB(form == null ? 20 : 6, 0, 12, 6),
      child: Row(
        children: [
          if (form != null)
            IconButton(
              key: const ValueKey<String>('form back'),
              tooltip: 'Back to the list',
              color: look.ink,
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back),
            ),
          Expanded(
            child: Text(
              look.loud(switch (form) {
                null => 'Add exercises',
                _ when form.changing => 'Edit exercise',
                _ => 'New exercise',
              }),
              style: look.display.copyWith(color: look.ink, fontSize: 22),
            ),
          ),
          if (form == null)
            AccentButton(
              key: const ValueKey<String>('add done'),
              text: 'Done',
              onPressed: () => Navigator.of(context).pop(),
            )
          else
            AccentButton(
              key: const ValueKey<String>('form keep'),
              text: form.changing ? 'Save' : 'Add',
              onPressed: editor.canKeep ? onKeep : null,
            ),
        ],
      ),
    );
  }
}
