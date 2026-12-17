import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../domain/history.dart';
import '../domain/shelf.dart';
import '../domain/workout.dart';
import '../motion/library_stage.dart';
import '../motion/shelf_motion.dart';
import 'workout_store.dart';

/// Turns the Library's gestures into the shelf's changes and the stage's moves: a drag turns the
/// drum under the finger and a fling carries it on; a tap on a cover beside the front brings it
/// round, a tap on the front cover opens it; a long press lifts the front cover, and dragging then
/// moves it along the shelf, the others gliding past, until it is put down. The shelf ends with
/// the blank cover, which makes a new workout, until the library is full.
class LibraryController extends ChangeNotifier {
  final LibraryStage stage;
  final WorkoutStore store;

  /// Called with the workout whose front cover was tapped.
  void Function(Workout workout)? onOpen;

  /// Called when the blank cover at the front was tapped, to make a new workout.
  void Function()? onCreate;

  /// Called with the held workout when its Edit was tapped.
  void Function(Workout workout)? onEdit;

  Shelf _shelf;

  /// Where the drum is turned, in places: the front's place, between places while dragging.
  double _spin = 0;

  /// How far a held cover has been dragged since its last step along the shelf, in px.
  double _heldDrag = 0;
  bool _heldMoved = false;

  LibraryController({required this.stage, required this.store})
    : _shelf = Shelf(order: store.order, spare: !store.full) {
    _placeAll(at: true);
  }

  Shelf get shelf => _shelf;

  /// Every workout, in the order they were made: workout `i` is cover `i`.
  List<Workout> get workouts => store.workouts;

  /// The workout at the front, or null while the blank cover is there.
  Workout? get front => _shelf.onSpare ? null : workout(_shelf.front);

  /// Whether a cover is lifted to be moved.
  bool get holding => _shelf.held != null;

  // Every change lets the stage know whether a cover is held, so Edit rises or sinks with it.
  @override
  void notifyListeners() {
    stage.edit(holding);
    super.notifyListeners();
  }

  /// The workout lifted to be moved, or null.
  Workout? get held => switch (_shelf.held) {
    final id? => workout(id),
    null => null,
  };

  Workout workout(String id) => store.workout(id);

  /// The cover (and node) of workout [id]: its place in the library as it was made.
  int coverOf(String id) => store.coverOf(id);

  /// The shelf place of cover [cover]: a workout's, or the blank cover's at the end.
  int? placeOfCover(int cover) {
    if (cover == blankCover) return _shelf.sparePlace;
    if (cover >= workouts.length) return null;
    return _shelf.placeOf(workouts[cover].id);
  }

  /// How many px of drag turn the drum one place: the distance between neighbouring covers at the
  /// front, so a cover follows the finger.
  double get stepPx =>
      stage.reduced ? rowStep : drumRadius * drumStep * math.pi / 180;

  /// A drag moved [dx] px sideways: the drum turns under the finger, or the held cover moves.
  void dragBy(double dx) {
    if (holding) {
      _moveHeld(dx);
      return;
    }
    final last = _shelf.lastPlace.toDouble();
    _spin = (_spin - dx / stepPx).clamp(-0.35, last + 0.35);
    _placeAll();
    stage
      ..lean(dx * 0.9)
      ..look((dx / 14).clamp(-1, 1));
    _focus(_spin.round());
  }

  /// A drag let go at [velocity] px a second: a fling carries the drum on to the place it would
  /// coast to; a held cover is put down.
  void release(double velocity) {
    if (holding) {
      drop();
      return;
    }
    final coast = velocity / stepPx * 0.22;
    _focus((_spin - coast).round());
    _settle();
  }

  /// A tap on the cover at shelf place [place]: the front one opens, another comes round to the
  /// front. While a cover is held, a tap puts it down.
  void tap(int place) {
    if (holding) {
      drop();
      return;
    }
    if (place == _shelf.focus) {
      if (front case final workout?) {
        onOpen?.call(workout);
      } else {
        onCreate?.call();
      }
      return;
    }
    _focus(place);
    _settle();
  }

  /// A long press on the cover at [place]: the front cover is lifted to be moved.
  void hold(int place) {
    if (holding || place != _shelf.focus) return;
    _shelf = _shelf.hold();
    _heldDrag = 0;
    _heldMoved = false;
    stage
      ..lift(coverOf(_shelf.front), true)
      ..look(0);
    notifyListeners();
  }

  /// The long press that lifted a cover ended: if the finger moved it, it is put down; if not, it
  /// stays lifted for a drag to move it, or a tap to put it down.
  void holdEnded() {
    if (holding && _heldMoved) drop();
  }

  PastSession? _shown;
  bool _viewing = false;

  /// The past session whose details are up, or were up last (the sheet keeps it while it goes
  /// down).
  PastSession? get shown => _shown;

  /// Whether a past session's details are up.
  bool get viewing => _viewing;

  /// A Recently played card was tapped: its session's details come up. Null puts them away.
  void view(PastSession? session) {
    if (session != null) _shown = session;
    _viewing = session != null;
    stage.showRecent(_viewing);
    notifyListeners();
  }

  /// The held cover's Edit was tapped: it is put down, quietly, and its workout opens in the
  /// editor.
  void edit() {
    final workout = held;
    if (workout == null) return;
    _shelf = _shelf.drop();
    stage
      ..lift(coverOf(workout.id), false)
      ..look(0);
    notifyListeners();
    onEdit?.call(workout);
  }

  /// [workout] was made in the editor and kept: its cover goes to the start of the shelf, at the
  /// front, the others gliding round, and Moko cheers [after] ms from now (once it is back).
  ///
  /// The editor covers the Library meanwhile, so the shelf is laid out again at once, and the
  /// cover flies home to the front of a drum that stands still.
  void added(Workout workout, {double after = 0}) {
    // A new workout may take a deleted one's cover, which is still faded out.
    _forget();
    stage.gone(coverOf(workout.id), false, now: true);
    _shelf = _shelf.add(workout.id, spare: !store.full);
    _spin = _shelf.focus.toDouble();
    _placeAll(at: true);
    stage
      ..lean(0)
      ..look(0);
    notifyListeners();
    stage.cheer(after);
  }

  /// A workout was changed in the editor: its cover and title show the change.
  void edited() => notifyListeners();

  /// Workout [id] was played to the end: its cover goes to the start of the shelf, at the front,
  /// the drum turning round to it, and Moko cheers [after] ms from now (once it is back).
  void newest(String id, {double after = 0}) {
    final moved = _shelf.newest(id);
    if (!identical(moved, _shelf)) {
      _shelf = moved;
      store.reorder(_shelf.order);
      _settle();
      notifyListeners();
    }
    stage.cheer(after);
  }

  /// How long the Undo for a deleted workout stays up, in ms.
  static const undoMs = 5000;

  /// The workout just deleted and the place it had, while Undo can still bring it back.
  ({Workout workout, int place})? _deleted;
  Timer? _undoTimer;

  /// The workout just deleted, while Undo can still bring it back.
  Workout? get deleted => _deleted?.workout;

  /// The held workout is deleted: its cover falls off the drum and fades, the others close the
  /// gap, and Undo shows for a few seconds. Its past sessions stay in Recently played.
  void delete() {
    final id = _shelf.held;
    if (id == null) return;
    final workout = store.workout(id);
    final place = _shelf.placeOf(id);
    final cover = coverOf(id);
    _shelf = _shelf.drop();
    store.remove(id);
    _shelf = _shelf.remove(id, spare: !store.full);
    stage
      ..lift(cover, false)
      ..gone(cover, true);
    _settle();
    _deleted = (workout: workout, place: place);
    _undoTimer?.cancel();
    _undoTimer = Timer(const Duration(milliseconds: undoMs), _forget);
    stage.undoShown(true);
    notifyListeners();
  }

  /// Undo: the workout just deleted comes back to its place, at the front, rising onto the drum
  /// as the others make room.
  void undo() {
    final deleted = _deleted;
    if (deleted == null || !store.isRemoved(deleted.workout.id)) return;
    final id = deleted.workout.id;
    store.restore(id, deleted.place);
    _shelf = _shelf.restore(id, deleted.place, spare: !store.full);
    _spin = _shelf.focus.toDouble();
    stage.put(coverOf(id), 0);
    _forget();
    _settle();
    stage
      ..gone(coverOf(id), false)
      ..cheer(150);
    notifyListeners();
  }

  void _forget() {
    _undoTimer?.cancel();
    _undoTimer = null;
    if (_deleted == null) return;
    _deleted = null;
    stage.undoShown(false);
    notifyListeners();
  }

  @override
  void dispose() {
    _undoTimer?.cancel();
    super.dispose();
  }

  /// The held cover is put down where it is.
  void drop() {
    final id = _shelf.held;
    if (id == null) return;
    _shelf = _shelf.drop();
    store.reorder(_shelf.order);
    stage
      ..lift(coverOf(id), false)
      ..look(0)
      ..cheer();
    notifyListeners();
  }

  void _moveHeld(double dx) {
    _heldDrag += dx;
    stage.look((_heldDrag / 40).clamp(-1, 1));
    final half = stepPx / 2;
    while (_heldDrag.abs() >= half) {
      final by = _heldDrag > 0 ? 1 : -1;
      final moved = _shelf.shift(by);
      if (identical(moved, _shelf)) {
        _heldDrag = by * half * 0.99;
        break;
      }
      _shelf = moved;
      _heldMoved = true;
      _heldDrag -= by * stepPx;
      _spin = _shelf.focus.toDouble();
      _placeAll();
      notifyListeners();
    }
  }

  void _focus(int place) {
    final moved = _shelf.focusOn(place);
    if (identical(moved, _shelf)) return;
    _shelf = moved;
    notifyListeners();
  }

  /// The drum turns to the front's place and stands still.
  void _settle() {
    _spin = _shelf.focus.toDouble();
    _placeAll();
    stage
      ..lean(0)
      ..look(0);
  }

  /// Puts every cover at its place on the shelf less the spin, the blank cover last; without a
  /// spare place it stands far round the drum, out of sight.
  /// With [at], each is put there at once, unseen. A deleted workout's cover stays where it fell,
  /// faded out.
  void _placeAll({bool at = false}) {
    final put = at ? stage.put : stage.place;
    for (final (place, id) in _shelf.order.indexed) {
      put(coverOf(id), place - _spin);
    }
    put(blankCover, (_shelf.sparePlace ?? _away) - _spin);
    // Covers kept for workouts not made yet wait far round the drum.
    for (var cover = store.workouts.length; cover < blankCover; cover++) {
      stage.put(cover, _away);
    }
  }

  /// A place so far round the drum that a cover there is not seen.
  static const _away = 40.0;
}
