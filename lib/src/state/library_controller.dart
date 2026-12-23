import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:gerak_flutter/gerak_flutter.dart' show rubberBand;

import '../domain/shelf.dart';
import '../domain/workout.dart';
import '../motion/library_stage.dart';
import '../motion/shelf_motion.dart';
import 'workout_store.dart';

/// Turns the Library's gestures into the shelf's changes and the stage's moves: a drag turns the
/// drum under the finger, a flick lets it coast to rest on a cover, and past the ends it gives like
/// rubber; a tap on a cover beside the front brings it
/// round, a tap on the front cover opens it; a long press lifts the front cover, and dragging then
/// moves it along the shelf, the others gliding past, until it is put down. The shelf ends with
/// the blank cover, which makes a new workout.
class LibraryController extends ChangeNotifier {
  final LibraryStage stage;
  final WorkoutStore store;

  /// Called with the workout whose front cover was tapped.
  void Function(Workout workout)? onOpen;

  /// The mini player was tapped: its [workout] opens again.
  void Function(Workout workout)? onResume;

  /// Called to make a new workout, with the blank cover at the front.
  void Function()? onCreate;

  /// Called with the held workout when its Edit was tapped.
  void Function(Workout workout)? onEdit;

  /// Called as another cover comes to the front of a drum the user turns: for the phone to tick.
  void Function()? onPass;

  Shelf _shelf;

  /// Where a drag has pulled the drum, in places, before the ends hold it back; null when no finger
  /// turns it.
  double? _pulled;

  /// Whether the drum turns by the user's hand, so each cover that comes to the front is felt.
  bool _byHand = false;
  late final void Function() _stopTicks;

  /// How far a held cover has been dragged since its last step along the shelf, in px.
  double _heldDrag = 0;
  bool _heldMoved = false;

  LibraryController({required this.stage, required this.store})
    : _shelf = Shelf(order: store.order) {
    _placeAll(at: true);
    _stopTicks = stage.onPlace((_) {
      if (_byHand) onPass?.call();
    });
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
    _byHand = true;
    // A drag that catches the drum as it coasts goes on from where it is.
    final pulled = (_pulled ?? _unbanded(stage.turn)) - dx / stepPx;
    _pulled = pulled;
    stage
      ..pull(_banded(pulled) - stage.turn)
      ..lean(dx * 0.9)
      ..look((dx / 14).clamp(-1, 1));
    _focus(stage.turn.round());
  }

  double get _last => _shelf.sparePlace.toDouble();

  /// Where the drum stands when it is pulled to [pulled]: past either end it gives like rubber.
  double _banded(double pulled) =>
      rubberBand(pulled, min: 0, max: _last, give: drumGive);

  /// How far it takes to pull the drum to stand at [turn]: [_banded] the other way round.
  double _unbanded(double turn) {
    final end = turn.clamp(0.0, _last);
    final over = math.min((turn - end).abs() / drumGive, 0.95);
    return end + (turn - end).sign * drumGive / 0.55 * (1 / (1 - over) - 1);
  }

  /// A drag let go at [velocity] px a second: a flick lets the drum coast to rest on the cover it
  /// would reach; a held cover is put down.
  void release(double velocity) {
    if (holding) {
      drop();
      return;
    }
    final speed = -velocity / stepPx;
    _focus((stage.turn + speed * flickSeconds).round());
    _settle(speed: speed);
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
    _byHand = true;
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

  /// New workout was chosen from the menu: the drum turns to the blank cover, as if it was tapped
  /// there.
  void create() {
    if (holding) drop();
    _byHand = false;
    _focus(_shelf.sparePlace);
    _turnTo(_shelf.focus);
    onCreate?.call();
  }

  /// Edit was chosen from the menu, for the workout at the front.
  void editFront() {
    if (front case final workout? when !holding) onEdit?.call(workout);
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
    _shelf = _shelf.add(workout.id);
    _byHand = false;
    _placeAll(at: true);
    stage
      ..lean(0)
      ..look(0);
    notifyListeners();
    stage.cheer(after);
  }

  /// A workout was changed in the editor: its cover and title show the change.
  void edited() => notifyListeners();

  /// A workout was played to the end: Moko cheers [after] ms from now (once it is back). The
  /// shelf keeps the user's order; Recently played shows what is new.
  void played({double after = 0}) => stage.cheer(after);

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
    if (_shelf.held case final id?) _delete(id);
  }

  /// Delete was chosen from the menu, for the workout at the front.
  void deleteFront() {
    if (front case final workout? when !holding) _delete(workout.id);
  }

  void _delete(String id) {
    final workout = store.workout(id);
    final place = _shelf.placeOf(id);
    final cover = coverOf(id);
    _shelf = _shelf.drop();
    store.remove(id);
    _shelf = _shelf.remove(id);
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
    _shelf = _shelf.restore(id, deleted.place);
    // Its cover takes its place at once, still faded out, and the others glide round to it.
    stage
      ..put(coverOf(id), deleted.place.toDouble(), front: true)
      ..gone(coverOf(id), false);
    _forget();
    _turnTo(_shelf.focus);
    stage.cheer(150);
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
    _stopTicks();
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
      _byHand = true;
      _placeAll();
      notifyListeners();
    }
  }

  /// Turns the drum to workout [id]'s cover, as a tap on it would.
  void bringToFront(String id) {
    final place = _shelf.order.indexOf(id);
    if (place < 0 || holding) return;
    _byHand = false;
    _focus(place);
    _turnTo(place);
  }

  /// The drum turns to [place]; from too far off to see where it goes, it is there at once rather
  /// than whirling past every cover between.
  void _turnTo(int place) {
    if ((place - stage.turn).abs() > drumReach) _placeAll(at: true);
    _settle();
  }

  void _focus(int place) {
    final moved = _shelf.focusOn(place);
    if (identical(moved, _shelf)) return;
    _shelf = moved;
    notifyListeners();
  }

  /// The drum turns to the front's place and stands still; with [speed], let go at that many places
  /// a second.
  void _settle({double? speed}) {
    _placeAll(speed: speed);
    stage
      ..lean(0)
      ..look(0);
  }

  /// Every cover goes to its place on a drum turned to the shelf's focus, the blank cover last.
  /// With [speed], the drum was let go at that many places a second. With [at], each is put there at
  /// once, unseen. A deleted workout's cover stays where it fell, faded out.
  void _placeAll({bool at = false, double? speed}) {
    _pulled = null;
    void go(int cover, int place) => at
        ? stage.put(cover, place.toDouble())
        : stage.place(cover, place.toDouble(), speed: speed);
    stage.turnTo(_shelf.focus.toDouble(), speed: speed, now: at);
    for (final (place, id) in _shelf.order.indexed) {
      go(coverOf(id), place);
    }
    go(blankCover, _shelf.sparePlace);
    stage.placed();
  }
}
