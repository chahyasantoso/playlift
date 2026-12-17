import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/draft.dart';
import '../domain/workout.dart';
import '../motion/editor_motion.dart';
import '../motion/editor_stage.dart';
import 'workout_store.dart';

/// Names the editor offers under an empty name field; a tap types one in.
const nameIdeas = ['Back day', 'Full body', 'Upper', 'Lower'];

/// How long each letter of a name idea takes to type, in ms.
const typingMs = 85;

/// A row that has been swiped out and is sliding away, still drawn until it is gone.
typedef LeavingRow = ({String name, Exercise exercise, int number});

/// The workout editor: a [Draft] of a new or existing workout, changed a step at a time, and the
/// motion each change sets off on the [stage].
///
/// Rows are moved by holding one ([hold]), which lifts it, then dragging it ([dragHeld]); the
/// others slide aside as it passes them, and it settles in its new place when let go ([putDown]).
/// A row swiped far enough sideways ([swipeBy], [swipeEnd]) slides out and the rows below close
/// the gap.
class EditorController extends ChangeNotifier {
  final EditorStage stage;
  final WorkoutStore store;

  /// The draft as it was opened, to tell whether anything changed.
  final Draft opened;
  Draft _draft;

  /// Called with the workout once it is saved.
  void Function(Workout workout, {required bool made})? onSaved;

  String? _held;
  double _heldFrom = 0;
  bool _heldMoved = false;
  final Map<String, double> _swiped = {};
  final List<LeavingRow> _leaving = [];
  bool _adding = false;
  int _flips = 0;
  int _added = 0;
  Timer? _typing;
  bool _closed = false;

  EditorController({
    required this.stage,
    required this.store,
    required Draft draft,
  }) : opened = draft,
       _draft = draft {
    stage.ideas(draft.title.isEmpty, now: true);
    for (final (place, exercise) in draft.exercises.indexed) {
      stage.row(exercise.id, place: place);
    }
  }

  Draft get draft => _draft;

  /// Whether this edits a workout already in the Library, rather than making a new one.
  bool get editing => opened.id != null;

  /// Whether anything differs from the draft as it was opened.
  bool get changed => !_draft.sameAs(opened);

  bool get canSave => _draft.canSave;

  /// The row lifted to be moved, or null.
  String? get held => _held;

  /// Rows swiped out and still sliding away.
  List<LeavingRow> get leaving => List.unmodifiable(_leaving);

  /// Whether the add panel is up.
  bool get adding => _adding;

  /// How many exercises have been added since the editor opened: the list scrolls to its end
  /// each time it goes up.
  int get added => _added;

  /// The node name of row [id]'s motion.
  String rowName(String id) =>
      stage.row(id, place: _draft.exercises.indexWhere((e) => e.id == id));

  /// The name field changed to [title].
  void name(String title) {
    _typing?.cancel();
    _set(_draft.named(title));
  }

  /// Types [idea] into the empty name, a letter at a time.
  void type(String idea) {
    _typing?.cancel();
    var typed = 0;
    _set(_draft.named(''));
    _typing = Timer.periodic(const Duration(milliseconds: typingMs), (timer) {
      typed++;
      _set(_draft.named(idea.substring(0, typed)));
      if (typed >= idea.length) timer.cancel();
    });
  }

  /// The cover turns over to the next colour.
  void nextCover() {
    _flips++;
    stage.flip(_flips);
    _set(_draft.nextCover());
  }

  /// The add panel slides up, or down.
  void showAdd(bool open) {
    if (open == _adding) return;
    _adding = open;
    stage.panel(open);
    notifyListeners();
  }

  /// [exercise] leaves the add panel and drops in at the end of the list.
  void add(Exercise exercise) {
    // A rest changed during a workout carries over to a new track of the same exercise.
    final rest = store.restOf(exercise.id);
    final next = _draft.add(
      rest == null ? exercise : exercise.copyWith(restSeconds: rest),
    );
    final made = next.exercises.last;
    stage.row(made.id, place: next.exercises.length - 1, dropping: true);
    _added++;
    _set(next);
  }

  /// Exercise [id]'s [setting] goes [steps] steps up (or down, when negative).
  void change(String id, Setting setting, int steps) =>
      _set(_draft.change(id, setting, steps));

  /// Row [id] is lifted to be moved. Lifting another puts the first down.
  void hold(String id) {
    if (_held == id) return;
    putDown();
    _held = id;
    _heldMoved = false;
    _heldFrom = _placeOf(id) * rowHeight;
    stage.lift(id, true);
    notifyListeners();
  }

  /// The held row is dragged [dy] px from where it was lifted: it follows the finger, and moves
  /// along the list a place at a time as it passes the middle of the next row.
  void dragHeld(double dy) {
    final id = _held;
    if (id == null) return;
    final last = (_draft.exercises.length - 1) * rowHeight;
    final y = (_heldFrom + dy).clamp(-rowHeight * 0.3, last + rowHeight * 0.3);
    // A finger never stays quite still: only a real move counts, so a hold stays lifted.
    if (dy.abs() > 6) _heldMoved = true;
    stage.follow(id, y);
    final to = (y / rowHeight).round().clamp(0, _draft.exercises.length - 1);
    if (to == _placeOf(id)) return;
    _draft = _draft.move(id, to);
    _placeOthers(except: id);
    notifyListeners();
  }

  /// The finger that lifted the held row lets go: moved, the row is put down where it is; only
  /// held, it stays lifted for a drag.
  void letGo() {
    if (_heldMoved) putDown();
  }

  /// The held row is put down at its place.
  void putDown() {
    final id = _held;
    if (id == null) return;
    _held = null;
    stage
      ..lift(id, false)
      ..place(id, _placeOf(id));
    notifyListeners();
  }

  /// Row [id] is swiped [dx] px further sideways.
  void swipeBy(String id, double dx) {
    if (_held != null) return;
    final x = ((_swiped[id] ?? 0) + dx).clamp(-swipeOutPx, 60.0);
    _swiped[id] = x;
    stage.swipe(id, x);
  }

  /// The swipe on row [id] ended at [speed] px a second: far enough to the left, or flicked,
  /// and the row slides out and the rows below close the gap; or else it slides back.
  void swipeEnd(String id, double speed) {
    final x = _swiped.remove(id) ?? 0;
    if (x > -swipeAway && speed > -900) {
      stage.swipe(id, 0);
      return;
    }
    final place = _placeOf(id);
    if (place < 0) return;
    final row = (
      name: rowName(id),
      exercise: _draft.exercises[place],
      number: place + 1,
    );
    _leaving.add(row);
    stage.swipeOut(id, () {
      _leaving.remove(row);
      if (!_closed) notifyListeners();
    });
    _draft = _draft.remove(id);
    _placeOthers();
    notifyListeners();
  }

  /// Saves the draft to the store: a new workout goes to the start of the Library.
  Workout save() {
    final made = !editing;
    final workout = _draft.toWorkout(store.newId());
    store.put(workout);
    onSaved?.call(workout, made: made);
    return workout;
  }

  int _placeOf(String id) => _draft.exercises.indexWhere((e) => e.id == id);

  /// Every row but [except] glides to its place in the draft.
  void _placeOthers({String? except}) {
    for (final (place, exercise) in _draft.exercises.indexed) {
      if (exercise.id != except) stage.place(exercise.id, place);
    }
  }

  void _set(Draft draft) {
    _draft = draft;
    if (!_closed) stage.ideas(draft.title.isEmpty);
    if (!_closed) notifyListeners();
  }

  @override
  void dispose() {
    _closed = true;
    _typing?.cancel();
    super.dispose();
  }
}
