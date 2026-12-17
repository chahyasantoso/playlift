import 'workout.dart';

/// The Library's shelf: the workouts in the user's order, which one is at the front, and the one
/// being moved, if any. Pure: each change returns a new shelf.
final class Shelf {
  /// The workouts' ids, first to last, as the cover flow shows them.
  final List<String> order;

  /// The place in [order] of the workout at the front.
  final int focus;

  /// The workout lifted to be moved, or null.
  final String? held;

  /// Whether the shelf ends with a spare place after its last workout: the blank cover that makes
  /// a new one. It can come to the front, but it is no workout and is never held.
  final bool spare;

  const Shelf({
    required this.order,
    this.focus = 0,
    this.held,
    this.spare = false,
  });

  /// A shelf of [workouts] in their own order, the first at the front.
  factory Shelf.of(List<Workout> workouts, {bool spare = false}) =>
      Shelf(order: [for (final workout in workouts) workout.id], spare: spare);

  /// The id of the workout at the front; not to be asked while the spare place is there
  /// ([onSpare]).
  String get front => order[focus];

  /// Whether the spare place, the blank cover, is at the front.
  bool get onSpare => focus >= order.length;

  /// The spare place's place on the shelf, after the last workout, or null without one.
  int? get sparePlace => spare ? order.length : null;

  /// The last place the front can come to.
  int get lastPlace => order.length - (spare ? 0 : 1);

  /// Where workout [id] stands in [order].
  int placeOf(String id) => order.indexOf(id);

  /// The shelf with [place] at the front, kept within the shelf. While a workout is held the front
  /// stays on it.
  Shelf focusOn(int place) {
    if (held != null) return this;
    final kept = place.clamp(0, lastPlace);
    return kept == focus ? this : _with(focus: kept);
  }

  /// The front workout lifted, ready to move.
  Shelf hold() => held != null || onSpare ? this : _with(held: front);

  /// The held workout moved [by] places, one step at a time, stopping at either end; the front
  /// follows it. Without a held workout it is the same shelf.
  Shelf shift(int by) {
    final id = held;
    if (id == null || by == 0) return this;
    final from = placeOf(id);
    final to = (from + by).clamp(0, order.length - 1);
    if (to == from) return this;
    final moved = [...order]
      ..removeAt(from)
      ..insert(to, id);
    return _with(order: moved, focus: to);
  }

  /// Workout [id] moved to the start of the shelf and to the front: the newest album, after it
  /// was played to the end.
  Shelf newest(String id) {
    if (!order.contains(id)) return this;
    return Shelf(order: [id, ...order.where((o) => o != id)], spare: spare);
  }

  /// A new workout [id] put at the start of the shelf, at the front; [spare] says whether the
  /// spare place stays (the library is not full yet).
  Shelf add(String id, {required bool spare}) =>
      Shelf(order: [id, ...order.where((o) => o != id)], spare: spare);

  /// Workout [id] taken off the shelf: the next one comes forward to its place (or the one
  /// before, at the end). [spare] says whether the spare place stays.
  Shelf remove(String id, {required bool spare}) {
    if (!order.contains(id)) return this;
    final left = [...order]..remove(id);
    final last = left.length - (spare ? 0 : 1);
    return Shelf(
      order: left,
      focus: focus.clamp(0, last < 0 ? 0 : last),
      spare: spare,
    );
  }

  /// Workout [id] put back on the shelf at place [at], at the front.
  Shelf restore(String id, int at, {required bool spare}) {
    if (order.contains(id)) return this;
    final place = at.clamp(0, order.length);
    return Shelf(
      order: [...order]..insert(place, id),
      focus: place,
      spare: spare,
    );
  }

  /// The held workout put down where it is.
  Shelf drop() =>
      held == null ? this : Shelf(order: order, focus: focus, spare: spare);

  Shelf _with({List<String>? order, int? focus, String? held}) => Shelf(
    order: order ?? this.order,
    focus: focus ?? this.focus,
    held: held ?? this.held,
    spare: spare,
  );
}
