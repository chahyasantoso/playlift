import 'dart:math' as math;

import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../domain/workout.dart';
import '../look/look.dart';
import '../motion/editor_motion.dart';
import '../motion/editor_stage.dart';
import '../motion/moves.dart';
import '../motion/trip_stage.dart';
import '../state/editor_controller.dart';
import 'add_sheet.dart';
import 'edit_route.dart';
import 'parts/accent_button.dart';
import 'parts/cover_face.dart';
import 'parts/idea_chip.dart';
import 'parts/track_row.dart';
import 'trip_layer.dart';

/// The workout editor, laid out like a playlist: the album's cover and name at the top, its
/// exercises as tracks below, and Add, which opens a sheet of exercises to drop in.
///
/// Leaving with changes not saved asks first; the edge swipe and the phone's back gesture only
/// drag the page while nothing has changed.
class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen>
    with TickerProviderStateMixin {
  late final EditorController _editor = context.read<EditorController>();
  final ScrollController _scroll = ScrollController();
  var _added = 0;

  /// Add's sheet's way up (0 shut, 1 open), finger included, while it is open or closing; and
  /// the sheets opened before, kept until they are done with.
  AnimationController? _sheet;
  final List<AnimationController> _sheets = [];

  /// How far above the list's bottom the sheet's top is when it is all the way up, in px.
  var _sheetRoom = 0.0;

  @override
  void initState() {
    super.initState();
    _editor.addListener(_follow);
  }

  /// An exercise was added: the list scrolls to show it drop in at the end, just above the sheet.
  void _follow() {
    if (_editor.added == _added) return;
    _added = _editor.added;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      // Eased in as well as out: the list starts from still, under a row that is dropping in
      // where it can be seen.
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  /// Where the tracks start on screen, so Add's sheet can leave a row of them in view.
  final _tracks = GlobalKey();

  /// Add opens its sheet over the tracks: about half the screen tall, short enough that a row of
  /// tracks shows above it, to watch each pick drop in. The name field lets go first, so the
  /// keyboard goes down and doesn't come back when the sheet closes.
  void _openAdd() {
    FocusManager.instance.primaryFocus?.unfocus();
    final media = MediaQuery.of(context);
    final inset = media.padding.bottom;
    final box = _tracks.currentContext?.findRenderObject() as RenderBox?;
    final top = box == null || !box.hasSize
        ? media.size.height / 2
        : box.localToGlobal(Offset.zero).dy;
    final tall = (media.size.height - top - rowHeight - 16).clamp(
      300.0 + inset,
      480.0 + inset,
    );
    final room = tall - inset;
    // A sheet still closing keeps its own animation until it is gone.
    _sheets.removeWhere((old) {
      if (old == _sheet || !old.isDismissed) return false;
      old.dispose();
      return true;
    });
    final sheet = BottomSheet.createAnimationController(this);
    _sheets.add(sheet);
    setState(() {
      _sheet = sheet;
      _sheetRoom = room;
    });
    showAddSheet(context, height: room + inset, animation: sheet);
  }

  /// Each track's row as last built, and what it was built from.
  final Map<String, ({Exercise exercise, int number, bool lifted, _Row row})>
  _built = {};

  /// Track [exercise]'s row at [number]: the very same widget as before while nothing it shows
  /// has changed. The list builds its rows again on every move of a held one, and this way only
  /// the rows whose numbers change are built with it.
  _Row _rowFor(Exercise exercise, int number, {required bool lifted}) {
    final had = _built[exercise.id];
    final name = _editor.rowName(exercise.id);
    if (had != null &&
        identical(had.exercise, exercise) &&
        had.number == number &&
        had.lifted == lifted &&
        had.row.name == name) {
      return had.row;
    }
    final row = _Row(_editor, name, exercise, number, lifted: lifted);
    _built[exercise.id] = (
      exercise: exercise,
      number: number,
      lifted: lifted,
      row: row,
    );
    return row;
  }

  /// The place row [index] has as the list shows it now: a held row counts where it would be put
  /// down, and the rows it has passed one place along.
  static int _shownAt(int index, ReorderState moving) {
    final (from, to) = switch (moving) {
      DraggingReorder(:final fromIndex, :final targetIndex) => (
        fromIndex,
        targetIndex,
      ),
      // Once put down, the list has it in its new place already.
      IdleReorder() || LiftedReorder() || DroppingReorder() => (index, index),
    };
    if (index == from) return to;
    if (from < index && index <= to) return index - 1;
    if (to <= index && index < from) return index + 1;
    return index;
  }

  @override
  void dispose() {
    _editor.removeListener(_follow);
    _scroll.dispose();
    for (final sheet in _sheets) {
      sheet.dispose();
    }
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
    _editor.save();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    // The page itself only follows whether anything changed; the parts below each follow only
    // what they show, so a row dragged past another rebuilds the list and not the page.
    final changed = context.select<EditorController, bool>((e) => e.changed);
    final route = ModalRoute.of(context);
    final swipe = route is EditRoute ? route : null;
    return PopScope<void>(
      canPop: !changed,
      onPopInvokedWithResult: (didPop, _) => _leave(didPop),
      child: Material(
        color: look.page,
        child: Stack(
          children: [
            Positioned.fill(
              child: SafeArea(
                child: LayoutBuilder(builder: (context, box) => _body(context)),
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

  Widget _body(BuildContext context) {
    final look = Look.of(context);
    return Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _TopBar(onSave: _save),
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
                  Builder(
                    builder: (context) => Text(
                      '${context.select<EditorController, int>((e) => e.draft.exercises.length)}',
                      style: look.body.copyWith(color: look.dim),
                    ),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    key: const ValueKey<String>('add exercise'),
                    onPressed: _openAdd,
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
              key: _tracks,
              child: Builder(builder: _list),
            ),
          ],
        ),
      ],
    );
  }

  /// The tracks. Held, a row lifts and moves with the finger, the others gliding aside, and the
  /// list scrolls as it nears the top or bottom edge; screen readers move a row up or down.
  Widget _list(BuildContext context) {
    final look = Look.of(context);
    final stage = context.read<EditorStage>();
    final rows = context.select<EditorController, List<Exercise>>(
      (editor) => editor.draft.exercises,
    );
    return Stack(
      children: [
        if (rows.isEmpty)
          Center(
            child: Text(
              'No exercises yet. Tap Add to pick some.',
              style: look.body.copyWith(color: look.dim),
            ),
          ),
        // While Add's sheet is up, the list keeps room under its last row as tall as the sheet,
        // following the sheet's way up: pulled down, a list scrolled to its end slides down with
        // it, as the room shrinks.
        ListenableBuilder(
          listenable: _sheet ?? const AlwaysStoppedAnimation(0.0),
          builder: (context, child) => SingleChildScrollView(
            key: const ValueKey<String>('tracks'),
            controller: _scroll,
            physics: const ClampingScrollPhysics(),
            padding: EdgeInsets.only(
              bottom: math.max(24.0, _sheetRoom * (_sheet?.value ?? 0) + 12),
            ),
            child: child,
          ),
          child: GerakReorder<Exercise>(
            engine: stage.engine,
            name: 'row',
            items: rows,
            itemKey: (exercise) => exercise.id,
            itemLabel: (exercise) => exercise.name,
            onReorder: _editor.move,
            liftSpring: springs.spatial.fast,
            dropSpring: springs.spatial.normal,
            siblingSpring: springs.spatial.normal,
            // The row draws its own shadow, to its own shape.
            liftShadows: const [],
            // A new row drops in, and a removed one slides out, on the row's own slide.
            enterRest: (_) => const {'opacity': 1},
            enter: (_, _) {},
            exit: (row, _) => row.removeWith(rowGone, rowOutMs),
            builder: (context, exercise, _, row) {
              // A row on its way out is drawn as it last was.
              final had = _built[exercise.id];
              if (had != null && !rows.any((e) => e.id == exercise.id)) {
                return had.row;
              }
              _editor.moving = row.state;
              return _rowFor(
                exercise,
                _shownAt(row.index, row.state) + 1,
                lifted: row.isLifted,
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Close on the left, Save on the right, and whether it makes or edits a workout between them.
class _TopBar extends StatelessWidget {
  final VoidCallback onSave;

  const _TopBar({required this.onSave});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final editing = context.read<EditorController>().editing;
    final canSave = context.select<EditorController, bool>((e) => e.canSave);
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
              style: look.eyebrow.copyWith(fontSize: 12),
            ),
          ),
          AccentButton(
            key: const ValueKey<String>('save workout'),
            text: 'Save',
            onPressed: canSave ? onSave : null,
            padding: const EdgeInsets.symmetric(horizontal: 18),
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
    // Only what the header shows: a row moved or a number changed leaves it as it is.
    context.select<EditorController, (String, int, int, int)>((editor) {
      final draft = editor.draft;
      return (
        draft.title,
        draft.cover,
        draft.exercises.length,
        draft.exercises.fold(0, (sum, e) => sum + e.sets),
      );
    });
    final editor = context.read<EditorController>();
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
                Text(look.loud('Name'), style: look.caption),
                const SizedBox(height: 4),
                SizedBox(
                  height: 44,
                  child: TypedText(
                    text: draft.title,
                    onChanged: editor.name,
                    engine: stage.engine,
                    letterName: 'name letter',
                    fieldKey: const ValueKey<String>('workout name'),
                    maxLength: 18,
                    textCapitalization: TextCapitalization.words,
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
                          IdeaChip(
                            idea,
                            key: ValueKey<String>('name idea $idea'),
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

/// One track row, inside the list's own motion: it follows a swipe sideways, and drops in when it
/// is new.
class _Row extends StatelessWidget {
  final EditorController editor;
  final String name;
  final Exercise exercise;
  final int number;
  final bool lifted;

  const _Row(
    this.editor,
    this.name,
    this.exercise,
    this.number, {
    required this.lifted,
  });

  @override
  Widget build(BuildContext context) {
    final id = exercise.id;
    return SizedBox(
      width: double.infinity,
      height: rowHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Moved(
          node: context.read<EditorStage>().node(name),
          child: SwipeAside(
            onMove: (by) => editor.swipeBy(id, by),
            onLetGo: (speed) => editor.swipeEnd(id, speed),
            child: TrackRow(
              key: ValueKey<String>('track $id'),
              number: number,
              exercise: exercise,
              lifted: lifted,
              onChange: (setting, step) => editor.change(id, setting, step),
            ),
          ),
        ),
      ),
    );
  }
}
