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

  const Shelf({required this.order, this.focus = 0, this.held});

  /// A shelf of [workouts] in their own order, the first at the front.
  factory Shelf.of(List<Workout> workouts) =>
      Shelf(order: [for (final workout in workouts) workout.id]);

  /// The id of the workout at the front; not to be asked while the spare place is there
  /// ([onSpare]).
  String get front => order[focus];

  /// Whether the spare place, the blank cover, is at the front.
  bool get onSpare => focus >= order.length;

  /// The spare place, after the last workout: the blank cover that makes a new one. It can come to
  /// the front, but it is no workout and is never held.
  int get sparePlace => order.length;

  /// Where workout [id] stands in [order].
  int placeOf(String id) => order.indexOf(id);

  /// The shelf with [place] at the front, kept within the shelf. While a workout is held the front
  /// stays on it.
  Shelf focusOn(int place) {
    if (held != null) return this;
    final kept = place.clamp(0, sparePlace);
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

  /// A new workout [id] put at the start of the shelf, at the front.
  Shelf add(String id) => Shelf(order: [id, ...order.where((o) => o != id)]);

  /// Workout [id] taken off the shelf: the next one, or the spare place at the end, comes forward
  /// to its place.
  Shelf remove(String id) {
    if (!order.contains(id)) return this;
    final left = [...order]..remove(id);
    return Shelf(order: left, focus: focus.clamp(0, left.length));
  }

  /// Workout [id] put back on the shelf at place [at], at the front.
  Shelf restore(String id, int at) {
    if (order.contains(id)) return this;
    final place = at.clamp(0, order.length);
    return Shelf(order: [...order]..insert(place, id), focus: place);
  }

  /// The held workout put down where it is.
  Shelf drop() => held == null ? this : Shelf(order: order, focus: focus);

  Shelf _with({List<String>? order, int? focus, String? held}) => Shelf(
    order: order ?? this.order,
    focus: focus ?? this.focus,
    held: held ?? this.held,
  );
}
