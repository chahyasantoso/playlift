import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../look/look.dart';

/// Moves a whole page by [node], fading it with a veil: the pages' own colour, drawn over the page
/// as strongly as the node's `veil` says, from 0 to 1. Every page lies on that colour, so it looks
/// like a fade, and a phone draws it as one plain rectangle. Fading the page itself has the phone
/// draw all of it to the side first, on every frame.
class PageVeil extends StatelessWidget {
  final GerakNode node;
  final Widget child;

  const PageVeil({super.key, required this.node, required this.child});

  @override
  Widget build(BuildContext context) => Moved(
    node: node,
    child: CustomPaint(
      foregroundPainter: _Veil(node, Look.of(context).page),
      child: RepaintBoundary(child: child),
    ),
  );
}

class _Veil extends CustomPainter {
  final GerakNode node;
  final Color color;

  _Veil(this.node, this.color) : super(repaint: node);

  @override
  void paint(Canvas canvas, Size size) {
    final veil = (node.pose['veil'] ?? 0).clamp(0.0, 1.0);
    if (veil == 0) return;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = color.withValues(alpha: veil),
    );
  }

  @override
  bool shouldRepaint(_Veil old) => old.node != node || old.color != color;
}
