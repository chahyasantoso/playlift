import 'package:flutter/widgets.dart';

/// A row that can be swiped sideways: [onMove] gets each step of the finger, in px (right is
/// positive), and [onLetGo] the finger's speed sideways when it lets go, in px a second. What
/// the swipe does is the owner's: it moves the row (on a node of its own) and decides, on let
/// go, whether the row goes aside or springs back.
///
/// [under] lies under the row, filling its box, and shows as the row moves off it (the queue's
/// "Later"). Without [onMove] the row can't be swiped; its own taps and long presses work either
/// way.
class SwipeAside extends StatelessWidget {
  final Widget child;
  final Widget? under;
  final VoidCallback? onStart;
  final ValueChanged<double>? onMove;
  final ValueChanged<double>? onLetGo;

  const SwipeAside({
    super.key,
    required this.child,
    this.under,
    this.onStart,
    this.onMove,
    this.onLetGo,
  });

  @override
  Widget build(BuildContext context) {
    final move = onMove;
    final letGo = onLetGo;
    final start = onStart;
    final row = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: move == null || start == null
          ? null
          : (_) => start(),
      onHorizontalDragUpdate: move == null ? null : (d) => move(d.delta.dx),
      onHorizontalDragEnd: move == null || letGo == null
          ? null
          : (d) => letGo(d.velocity.pixelsPerSecond.dx),
      child: child,
    );
    final under = this.under;
    if (under == null) return row;
    return Stack(
      children: [
        Positioned.fill(child: under),
        row,
      ],
    );
  }
}
