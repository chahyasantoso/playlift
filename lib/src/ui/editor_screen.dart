import 'dart:math' as math;

import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../domain/workout.dart';
import '../look/look.dart';
import '../motion/editor_motion.dart';
import '../motion/editor_stage.dart';
import '../motion/trip_stage.dart';
import '../state/editor_controller.dart';
import 'edit_route.dart';
import 'parts/cover_face.dart';
import 'parts/track_row.dart';
import 'parts/typed_name.dart';
import 'trip_layer.dart';

/// The workout editor, laid out like a playlist: the album's cover and name at the top, its
/// exercises as tracks below, and Add, which slides up a list of exercises to drop in.
///
/// Leaving with changes not saved asks first; the edge swipe and the phone's back gesture only
/// drag the page while nothing has changed.
class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late final EditorController _editor = context.read<EditorController>();
  final ScrollController _scroll = ScrollController();
  var _added = 0;
  var _adding = false;

  /// While the add panel goes down, the room it kept under the list stays until the list has
  /// glided back, so the rows never jump when the room goes.
  var _closing = false;
  var _dragged = 0.0;

  @override
  void initState() {
    super.initState();
    _editor.addListener(_follow);
  }

  /// An exercise was added: the list scrolls to show it drop in at the end.
  void _follow() {
    if (_adding && !_editor.adding) _close();
    _adding = _editor.adding;
    if (_editor.added == _added) return;
    _added = _editor.added;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    });
  }

  /// The add panel went down: the list glides back to where it fits without the panel's room,
  /// then the room goes.
  void _close() {
    setState(() => _closing = true);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (_scroll.hasClients) {
        final position = _scroll.position;
        final fits = math.max(
          0.0,
          position.maxScrollExtent - (_panelRoom - 24),
        );
        if (position.pixels > fits) {
          await _scroll.animateTo(
            fits,
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
          );
        }
      }
      if (mounted) setState(() => _closing = false);
    });
  }

  /// The room kept under the list while the add panel is up, set as the panel is laid out.
  var _panelRoom = 24.0;

  @override
  void dispose() {
    _editor.removeListener(_follow);
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _leave(bool didPop) async {
    if (didPop) return;
    final look = context.read<LookChoice>().look;
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: look.surface,
        title: Text(
          'Discard changes?',
          style: look.display.copyWith(color: look.ink, fontSize: 24),
        ),
        content: Text(
          _editor.editing
              ? 'Your changes to this workout will be lost.'
              : 'This new workout will not be kept.',
          style: look.body.copyWith(color: look.dim),
        ),
        actions: [
          TextButton(
            key: const ValueKey<String>('keep editing'),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('Keep editing', style: TextStyle(color: look.ink)),
          ),
          TextButton(
            key: const ValueKey<String>('discard'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              'Discard',
              style: TextStyle(
                color: look.accentMark,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
    if (discard == true && mounted) Navigator.of(context).pop();
  }

  void _save() {
    _editor
      ..putDown()
      ..showAdd(false)
      ..save();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final editor = context.watch<EditorController>();
    final route = ModalRoute.of(context);
    final swipe = route is EditRoute ? route : null;
    final changed = editor.changed;
    return PopScope<void>(
      canPop: !changed,
      onPopInvokedWithResult: (didPop, _) => _leave(didPop),
      child: Material(
        color: look.page,
        child: Stack(
          children: [
            Positioned.fill(
              child: SafeArea(
                child: LayoutBuilder(
                  builder: (context, box) => _body(context, editor, box),
                ),
              ),
            ),
            if (swipe != null && !changed)
              EdgeSwipe(
                route: swipe,
                stripKey: const ValueKey<String>('editor edge swipe'),
              ),
            if (swipe != null)
              BackGesture(
                route: swipe,
                takes: () => !_editor.changed,
                child: const SizedBox.shrink(),
              ),
          ],
        ),
      ),
    );
  }

  Widget _body(
    BuildContext context,
    EditorController editor,
    BoxConstraints box,
  ) {
    final look = Look.of(context);
    final panel = math.min(box.maxHeight * 0.52, 430.0);
    _panelRoom = panel;
    final rows = editor.draft.exercises;
    final leaving = editor.leaving;
    final held = editor.held;
    return Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _TopBar(onSave: editor.canSave ? _save : null),
            const _Header(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 2),
              child: Row(
                children: [
                  Text(
                    look.loud('Tracks'),
                    style: look.display.copyWith(color: look.ink, fontSize: 20),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${rows.length}',
                    style: look.body.copyWith(color: look.dim),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    key: const ValueKey<String>('add exercise'),
                    onPressed: () {
                      editor.putDown();
                      editor.showAdd(true);
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: look.accentMark,
                    ),
                    icon: const Icon(Icons.add, size: 18),
                    label: Text(
                      look.loud('Add'),
                      style: look.body.copyWith(
                        color: look.accentMark,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: rows.isEmpty && leaving.isEmpty
                  ? Center(
                      child: Text(
                        'No exercises yet. Tap Add to pick some.',
                        style: look.body.copyWith(color: look.dim),
                      ),
                    )
                  : GestureDetector(
                      // While a row is lifted, a drag anywhere on the list moves it.
                      onVerticalDragStart: held == null
                          ? null
                          : (_) => _dragged = 0,
                      onVerticalDragUpdate: held == null
                          ? null
                          : (d) => editor.dragHeld(_dragged += d.delta.dy),
                      onVerticalDragEnd: held == null
                          ? null
                          : (_) => editor.putDown(),
                      onTap: held == null ? null : editor.putDown,
                      child: SingleChildScrollView(
                        key: const ValueKey<String>('tracks'),
                        controller: _scroll,
                        physics: held == null
                            ? const ClampingScrollPhysics()
                            : const NeverScrollableScrollPhysics(),
                        padding: EdgeInsets.only(
                          bottom: editor.adding || _closing ? panel : 24,
                        ),
                        child: SizedBox(
                          height: rows.length * rowHeight,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              for (final row in leaving)
                                _Row.leaving(
                                  row.name,
                                  row.exercise,
                                  row.number,
                                ),
                              for (final (i, exercise) in rows.indexed)
                                if (exercise.id != held)
                                  _Row(editor, exercise, i + 1),
                              for (final (i, exercise) in rows.indexed)
                                if (exercise.id == held)
                                  _Row(editor, exercise, i + 1),
                            ],
                          ),
                        ),
                      ),
                    ),
            ),
          ],
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: panel,
          child: _AddPanel(height: panel),
        ),
      ],
    );
  }
}

/// Close on the left, Save on the right, and whether it makes or edits a workout between them.
class _TopBar extends StatelessWidget {
  final VoidCallback? onSave;

  const _TopBar({required this.onSave});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final editing = context.read<EditorController>().editing;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 14, 0),
      child: Row(
        children: [
          IconButton(
            key: const ValueKey<String>('editor back'),
            tooltip: 'Close',
            color: look.ink,
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.close),
          ),
          Expanded(
            child: Text(
              look.loud(editing ? 'Edit workout' : 'New workout'),
              textAlign: TextAlign.center,
              style: look.body.copyWith(
                color: look.dim,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
              ),
            ),
          ),
          // Disabled, Save wears the line colour; no fade, so the page's motion stays its own.
          TextButton(
            key: const ValueKey<String>('save workout'),
            onPressed: onSave,
            style: TextButton.styleFrom(
              backgroundColor: look.accent,
              foregroundColor: look.onAccent,
              disabledBackgroundColor: look.line,
              padding: const EdgeInsets.symmetric(horizontal: 18),
            ),
            child: Text(
              look.loud('Save'),
              style: look.body.copyWith(
                color: onSave == null ? look.dim : look.onAccent,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The album's cover, which turns over to its next colour at a tap, and its name, typed in.
class _Header extends StatelessWidget {
  const _Header();

  static const _cover = 120.0;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final editor = context.watch<EditorController>();
    final stage = context.read<EditorStage>();
    final trip = context.read<TripStage>();
    final draft = editor.draft;
    final base = coverColors.indexOf(editor.opened.cover);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TripHidden(
            trip: trip,
            boxKey: trip.editorCover,
            child: Semantics(
              button: true,
              label: 'Cover colour. Tap for the next colour',
              child: GestureDetector(
                key: const ValueKey<String>('editor cover'),
                onTap: editor.nextCover,
                child: Moved(
                  node: stage.node('editor cover'),
                  builder: (context, pose, _) {
                    final turns = (pose['rotateY'] ?? 0) / 180;
                    // Turned past edge on, the cover shows its next colour, the right way round.
                    final colour =
                        coverColors[(math.max(base, 0) + turns.round()) %
                            coverColors.length];
                    final face = CoverFace(
                      size: _cover,
                      workout: Workout(
                        id: draft.id ?? 'new',
                        title: draft.title,
                        cover: base < 0 ? draft.cover : colour,
                        exercises: draft.exercises,
                      ),
                    );
                    return turns.round().isOdd
                        ? Transform.flip(flipX: true, child: face)
                        : face;
                  },
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  look.loud('Name'),
                  style: look.body.copyWith(color: look.dim, fontSize: 11),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  height: 44,
                  child: TypedName(
                    text: draft.title,
                    onChanged: editor.name,
                    autofocus: !editor.editing,
                    caret: look.accent,
                    hint: 'Name it',
                    hintStyle: look.display.copyWith(
                      color: look.line,
                      fontSize: 32,
                    ),
                    style: look.display.copyWith(color: look.ink, fontSize: 32),
                  ),
                ),
                Container(height: 2, color: look.line),
                const SizedBox(height: 10),
                // The ideas fade on a still node of their own, apart from the page's flight.
                Moved(
                  node: context.read<EditorStage>().node('name ideas'),
                  child: IgnorePointer(
                    ignoring: draft.title.isNotEmpty,
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final idea in nameIdeas)
                          ActionChip(
                            key: ValueKey<String>('name idea $idea'),
                            label: Text(idea),
                            labelStyle: look.body.copyWith(
                              color: look.ink,
                              fontSize: 12,
                            ),
                            backgroundColor: look.surface,
                            side: BorderSide(color: look.line),
                            visualDensity: VisualDensity.compact,
                            onPressed: () => editor.type(idea),
                          ),
                      ],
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
}

/// One track row, moved by its own nodes: it glides to its place, lifts when held, and follows a
/// swipe sideways.
class _Row extends StatelessWidget {
  final EditorController? editor;
  final String name;
  final Exercise exercise;
  final int number;

  _Row(EditorController this.editor, this.exercise, this.number)
    : name = editor.rowName(exercise.id),
      super(key: ValueKey<String>('row ${editor.rowName(exercise.id)}'));

  /// A row being swiped away keeps its key, so it stays the same row on its way out.
  _Row.leaving(this.name, this.exercise, this.number)
    : editor = null,
      super(key: ValueKey<String>('row $name'));

  @override
  Widget build(BuildContext context) {
    final stage = context.read<EditorStage>();
    final editor = this.editor;
    final id = exercise.id;
    final row = TrackRow(
      number: number,
      exercise: exercise,
      lifted: editor?.held == id,
      onChange: editor == null
          ? null
          : (setting, step) => editor.change(id, setting, step),
    );
    return Positioned(
      left: 16,
      right: 16,
      top: 0,
      height: rowHeight,
      child: Moved(
        node: stage.node(name),
        child: Moved(
          node: stage.node('$name slide'),
          // The same widgets live or leaving, so a row swiped away keeps its digits as they are.
          child: IgnorePointer(
            ignoring: editor == null,
            child: GestureDetector(
              key: ValueKey<String>('track $id'),
              onLongPressStart: editor == null ? null : (_) => editor.hold(id),
              onLongPressMoveUpdate: editor == null
                  ? null
                  : (d) => editor.dragHeld(d.offsetFromOrigin.dy),
              onLongPressEnd: editor == null ? null : (_) => editor.letGo(),
              onTap: editor?.held == null ? null : editor!.putDown,
              onHorizontalDragUpdate: editor == null
                  ? null
                  : (d) => editor.swipeBy(id, d.delta.dx),
              onHorizontalDragEnd: editor == null
                  ? null
                  : (d) => editor.swipeEnd(id, d.velocity.pixelsPerSecond.dx),
              child: row,
            ),
          ),
        ),
      ),
    );
  }
}

/// The exercises to add, sliding up from the bottom: a tap drops one into the list, and Done
/// slides the panel away.
class _AddPanel extends StatelessWidget {
  final double height;

  const _AddPanel({required this.height});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final editor = context.watch<EditorController>();
    final stage = context.read<EditorStage>();
    final offered = editor.draft.offered;
    return IgnorePointer(
      ignoring: !editor.adding,
      child: Moved(
        node: stage.node('add panel'),
        builder: (context, pose, child) => Transform.translate(
          offset: Offset(0, (1 - (pose['shown'] ?? 0)) * (height + 30)),
          child: child,
        ),
        child: Material(
          color: look.surface,
          elevation: 12,
          shape: RoundedRectangleBorder(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            side: BorderSide(color: look.line),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        look.loud('Add exercises'),
                        style: look.display.copyWith(
                          color: look.ink,
                          fontSize: 22,
                        ),
                      ),
                    ),
                    TextButton(
                      key: const ValueKey<String>('add done'),
                      onPressed: () => editor.showAdd(false),
                      style: TextButton.styleFrom(
                        backgroundColor: look.accent,
                        foregroundColor: look.onAccent,
                      ),
                      child: Text(
                        look.loud('Done'),
                        style: look.body.copyWith(
                          color: look.onAccent,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 20),
                  children: [
                    for (final exercise in offered)
                      ListTile(
                        key: ValueKey<String>('add ${exercise.id}'),
                        onTap: () => editor.add(exercise),
                        title: Text(
                          exercise.name,
                          style: look.body.copyWith(
                            color: look.ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          '${exercise.sets} × ${exercise.reps} · rest '
                          '${exercise.restSeconds ~/ 60}:'
                          '${'${exercise.restSeconds % 60}'.padLeft(2, '0')}',
                          style: look.body.copyWith(
                            color: look.dim,
                            fontSize: 12,
                          ),
                        ),
                        trailing: Icon(
                          Icons.add_circle,
                          color: look.accentMark,
                        ),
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
