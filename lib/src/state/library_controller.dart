import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../domain/shelf.dart';
import '../domain/workout.dart';
import '../motion/library_stage.dart';
import '../motion/shelf_motion.dart';

/// Turns the Library's gestures into the shelf's changes and the stage's moves: a drag turns the
/// drum under the finger and a fling carries it on; a tap on a cover beside the front brings it
/// round, a tap on the front cover opens it; a long press lifts the front cover, and dragging then
/// moves it along the shelf, the others gliding past, until it is put down.
class LibraryController extends ChangeNotifier {
  final LibraryStage stage;
  final List<Workout> workouts;

  /// Called with the workout whose front cover was tapped.
  void Function(Workout workout)? onOpen;

  Shelf _shelf;

  /// Where the drum is turned, in places: the front's place, between places while dragging.
  double _spin = 0;

  /// How far a held cover has been dragged since its last step along the shelf, in px.
  double _heldDrag = 0;
  bool _heldMoved = false;

  LibraryController({required this.stage, required this.workouts})
    : _shelf = Shelf.of(workouts) {
    _placeAll();
  }

  Shelf get shelf => _shelf;

  /// The workout at the front.
  Workout get front => workout(_shelf.front);

  /// Whether a cover is lifted to be moved.
  bool get holding => _shelf.held != null;

  Workout workout(String id) => workouts.firstWhere((w) => w.id == id);

  /// The cover (and node) of workout [id]: its place in the library as first written.
  int coverOf(String id) => workouts.indexWhere((w) => w.id == id);

  /// The workout shown at place [place] on the shelf now.
  Workout at(int place) => workout(_shelf.order[place]);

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
    final last = _shelf.order.length - 1.0;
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
      onOpen?.call(front);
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

  /// Workout [id] was played to the end: its cover goes to the start of the shelf, at the front,
  /// the drum turning round to it, and Moko cheers [after] ms from now (once it is back).
  void newest(String id, {double after = 0}) {
    final moved = _shelf.newest(id);
    if (!identical(moved, _shelf)) {
      _shelf = moved;
      _settle();
      notifyListeners();
    }
    stage.cheer(after);
  }

  /// The held cover is put down where it is.
  void drop() {
    final id = _shelf.held;
    if (id == null) return;
    _shelf = _shelf.drop();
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

  /// Puts every cover at its place on the shelf less the spin.
  void _placeAll() {
    for (final (place, id) in _shelf.order.indexed) {
      stage.place(coverOf(id), place - _spin);
    }
  }
}
