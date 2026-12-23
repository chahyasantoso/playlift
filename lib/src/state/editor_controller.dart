import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../domain/draft.dart';
import '../domain/exercise_form.dart';
import '../domain/workout.dart';
import '../motion/editor_motion.dart';
import '../motion/editor_stage.dart';
import 'workout_store.dart';

/// Names the editor offers under an empty name field; a tap types one in.
const nameIdeas = ['Back day', 'Full body', 'Upper', 'Lower'];

/// Names the blank track in Add's sheet offers under an empty name, for an exercise counted in reps
/// and for one counted in time.
const exerciseIdeas = ['Hip thrust', 'Step-up', 'Farmer walk'];
const timedIdeas = ['Side plank', 'Wall sit', 'Dead hang'];

/// How long each letter of a name idea takes to type, in ms.
const typingMs = 85;

/// The workout editor: a [Draft] of a new or existing workout, changed a step at a time, and the
/// motion each change sets off on the [stage].
///
/// The list (gerak's `GerakReorder`) moves a held row and says where it was put ([move]). A row
/// swiped far enough sideways ([swipeBy], [swipeEnd]) slides out and the rows below close the gap.
class EditorController extends ChangeNotifier {
  final EditorStage stage;
  final WorkoutStore store;

  /// The draft as it was opened, to tell whether anything changed; an exercise given a new name
  /// since has it here too, as that is kept already.
  Draft get opened => _opened;
  Draft _opened;
  Draft _draft;

  /// Called with the workout once it is saved.
  void Function(Workout workout, {required bool made})? onSaved;

  /// Called when one of the user's own exercises has a new name, for past sessions and the workout
  /// in progress to show it.
  void Function(String id, String name)? onRenamed;

  /// What the list is doing with a held row, as it was last drawn.
  ReorderState moving = const IdleReorder();
  final Map<String, double> _swiped = {};
  int _flips = 0;
  int _added = 0;
  Timer? _typing;
  bool _closed = false;

  EditorController({
    required this.stage,
    required this.store,
    required Draft draft,
  }) : _opened = draft,
       _draft = draft {
    stage.ideas(draft.title.isEmpty, now: true);
  }

  Draft get draft => _draft;

  /// Whether this edits a workout already in the Library, rather than making a new one.
  bool get editing => opened.id != null;

  /// Whether anything differs from the draft as it was opened.
  bool get changed => !_draft.sameAs(opened);

  bool get canSave => _draft.canSave;

  /// How many exercises have been added since the editor opened: the list scrolls to its end
  /// each time it goes up.
  int get added => _added;

  /// The node name of row [id]'s motion.
  String rowName(String id) => stage.row(id);

  /// The name field changed to [title].
  void name(String title) {
    _typing?.cancel();
    _set(_draft.named(title));
  }

  /// Types [idea] into the empty name, a letter at a time.
  void type(String idea) => _type(idea, (typed) => _set(_draft.named(typed)));

  void _type(String idea, void Function(String typed) write) {
    _typing?.cancel();
    var typed = 0;
    write('');
    _typing = Timer.periodic(const Duration(milliseconds: typingMs), (timer) {
      typed++;
      write(idea.substring(0, typed));
      if (typed >= idea.length) timer.cancel();
    });
  }

  /// The cover turns over to the next colour.
  void nextCover() {
    _flips++;
    stage.flip(_flips);
    _set(_draft.nextCover());
  }

  /// [exercise] leaves Add's sheet and drops in at the end of the list.
  void add(Exercise exercise) {
    // A rest changed during a workout carries over to a new track of the same exercise.
    _add(store.usual(exercise));
  }

  void _add(Exercise exercise) {
    final next = _draft.add(exercise);
    final made = next.exercises.last;
    stage.row(made.id, dropping: true);
    _added++;
    _set(next);
  }

  ExerciseForm? _form;
  ExerciseForm _blank = ExerciseForm.blank;

  /// The exercise being made or changed on Add's blank track, or null while the sheet shows its
  /// list.
  ExerciseForm? get form => _form;

  /// The exercise on offer that the form's name names already: a new one adds that one instead,
  /// and one being changed can't take its name.
  Exercise? get match => switch (_form) {
    final form? => store.named(form.name, except: form.id),
    null => null,
  };

  /// Whether the form's name is one the workout has already, so Add would add it twice.
  bool get formOnDraft => switch (_form) {
    final form? when !form.changing => _draft.has(form.toExercise('')),
    _ => false,
  };

  /// Whether the form can be kept: it has a name, not taken by another exercise.
  bool get canKeep => switch (_form) {
    final form? =>
      form.named && !formOnDraft && !(form.changing && match != null),
    null => false,
  };

  /// Exercises on offer whose names hold what is typed so far, three at most.
  List<Exercise> get near {
    final form = _form;
    if (form == null || form.changing) return const [];
    final typed = form.name.trim().toLowerCase();
    if (typed.length < 2 || match != null) return const [];
    return [
      for (final e in [...store.own, ...catalog])
        if (e.name.toLowerCase().contains(typed) && !_draft.has(e)) e,
    ].take(3).toList();
  }

  /// The blank track opens to make an exercise, with what was typed there before if it was left
  /// half way.
  void makeExercise() {
    forgetRemoved();
    _show(_blank);
  }

  /// The user's own [exercise] opens to be changed.
  void changeExercise(Exercise exercise) {
    forgetRemoved();
    _show(ExerciseForm.of(store.usual(exercise)));
  }

  /// Back to the list. A new exercise typed half way stays for the next time.
  void closeForm() {
    _typing?.cancel();
    _show(null);
  }

  /// Add's sheet has gone, whatever it showed.
  void sheetGone() {
    _typing?.cancel();
    _form = null;
    stage.formOpen(false, now: true);
    forgetRemoved();
  }

  /// How tall the blank track is once open, in px, for the exercise it is open for, or was last.
  double get formSize => _changing ? changeHeight : formHeight;
  bool _changing = false;

  void _show(ExerciseForm? form) {
    _form = form;
    if (form != null) _changing = form.changing;
    stage.formOpen(form != null);
    _tell();
  }

  void _setForm(ExerciseForm form) {
    _form = form;
    if (!form.changing) _blank = form;
    _tell();
  }

  /// The form's name field changed to [name].
  void nameExercise(String name) {
    _typing?.cancel();
    _nameExercise(name);
  }

  void _nameExercise(String name) {
    final form = _form;
    if (form == null) return;
    final match = store.named(name, except: form.id);
    _setForm(
      form.called(name, match: match == null ? null : store.usual(match)),
    );
  }

  /// The new exercise's sets are counted in time, or in reps. One already on the list by its name is
  /// counted as it is.
  void countIn({required bool time}) {
    if (_form case final form? when match == null) {
      _setForm(form.countedIn(time: time));
    }
  }

  /// Types [idea] into the form's name, a letter at a time.
  void typeExercise(String idea) => _type(idea, _nameExercise);

  /// The form's [setting] goes [steps] steps up (or down, when negative).
  void changeForm(Setting setting, int steps) {
    if (_form case final form?) _setForm(form.change(setting, steps));
  }

  /// Add, or Save: a new exercise is kept among the user's own (or is the one on the list with its
  /// name) and drops in at the end of the tracks; one being changed is kept as it is now, with its
  /// new name wherever it shows. The sheet goes back to its list.
  void keepForm() {
    final form = _form;
    if (form == null || !canKeep) return;
    _typing?.cancel();
    _form = null;
    stage.formOpen(false);
    if (form.id case final id?) {
      final changed = form.toExercise(id);
      store.changeOwn(changed);
      _draft = _draft.renamed(id, changed.name);
      _opened = _opened.renamed(id, changed.name);
      onRenamed?.call(id, changed.name);
      _tell();
      return;
    }
    _blank = ExerciseForm.blank;
    final known = store.named(form.name);
    // With the numbers on the form, whoever's it is.
    _add(
      known != null
          ? form.toExercise(known.id).copyWith(name: known.name)
          : store.makeOwn(
              form.name,
              sets: form.sets,
              reps: form.reps,
              seconds: form.timed ? form.seconds : null,
              restSeconds: form.restSeconds,
            ),
    );
  }

  /// How long Undo stays up after an exercise is removed, in ms.
  static const undoMs = 5000;

  Exercise? _gone;
  Timer? _undoTimer;

  /// The exercise of the user's own just removed, while Undo can still bring it back.
  Exercise? get removed => _gone;

  /// The exercise on the form leaves the user's own list; workouts that have it keep it. The sheet
  /// goes back to its list, with Undo for a few seconds.
  void removeExercise() {
    final id = _form?.id;
    final exercise = store.own.where((e) => e.id == id).firstOrNull;
    if (exercise == null) return;
    store.removeOwn(exercise.id);
    _gone = exercise;
    stage.undoShown(true);
    _undoTimer?.cancel();
    _undoTimer = Timer(const Duration(milliseconds: undoMs), () {
      forgetRemoved();
      _tell();
    });
    closeForm();
  }

  /// Undo: the exercise just removed is back in its place among the user's own.
  void undoRemove() {
    if (_gone case final exercise?) store.restoreOwn(exercise.id);
    forgetRemoved();
    _tell();
  }

  /// Undo goes: its time is up, or something else is being done.
  void forgetRemoved() {
    _undoTimer?.cancel();
    _undoTimer = null;
    if (_gone == null) return;
    _gone = null;
    stage.undoShown(false);
  }

  void _tell() {
    if (!_closed) notifyListeners();
  }

  /// Exercise [id]'s [setting] goes [steps] steps up (or down, when negative).
  void change(String id, Setting setting, int steps) =>
      _set(_draft.change(id, setting, steps));

  /// The row at place [from] was put down at place [to].
  void move(int from, int to) =>
      _set(_draft.move(_draft.exercises[from].id, to));

  /// Row [id] is swiped [dx] px further sideways.
  void swipeBy(String id, double dx) {
    if (moving.isActive) return;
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
    stage.swipeOut(id);
    _set(_draft.remove(id));
  }

  /// Saves the draft to the store: a new workout goes to the start of the Library.
  Workout save() {
    final made = !editing;
    final workout = _draft.toWorkout(store.newId());
    store.put(workout);
    onSaved?.call(workout, made: made);
    return workout;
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
    _undoTimer?.cancel();
    super.dispose();
  }
}
