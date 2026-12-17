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

  /// The id of the workout at the front.
  String get front => order[focus];

  /// Where workout [id] stands in [order].
  int placeOf(String id) => order.indexOf(id);

  /// The shelf with [place] at the front, kept within the shelf. While a workout is held the front
  /// stays on it.
  Shelf focusOn(int place) {
    if (held != null) return this;
    final kept = place.clamp(0, order.length - 1);
    return kept == focus ? this : _with(focus: kept);
  }

  /// The front workout lifted, ready to move.
  Shelf hold() => held != null ? this : _with(held: front);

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
    return Shelf(order: [id, ...order.where((o) => o != id)]);
  }

  /// The held workout put down where it is.
  Shelf drop() => held == null ? this : Shelf(order: order, focus: focus);

  Shelf _with({List<String>? order, int? focus, String? held}) => Shelf(
    order: order ?? this.order,
    focus: focus ?? this.focus,
    held: held ?? this.held,
  );
}
