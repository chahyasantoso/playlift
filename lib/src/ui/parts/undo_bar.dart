import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../look/look.dart';

/// A bar along the bottom that says what was just done, with Undo beside it, for a few seconds.
/// It rises and goes on [node]. With no [text] it takes no touch, and says what it last said
/// while it fades.
class UndoBar extends StatefulWidget {
  final GerakNode node;
  final String? text;
  final VoidCallback onUndo;

  /// The Undo button's key.
  final String undoKey;

  /// As low as a bar can be with its button easy to hit, to lie over Now playing's Up next and
  /// nothing above it.
  final bool low;

  const UndoBar({
    super.key,
    required this.node,
    required this.text,
    required this.onUndo,
    required this.undoKey,
    this.low = false,
  });

  @override
  State<UndoBar> createState() => _UndoBarState();
}

class _UndoBarState extends State<UndoBar> {
  String _said = '';

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final shown = widget.text != null;
    _said = widget.text ?? _said;
    final bar = Container(
      margin: EdgeInsets.fromLTRB(16, 0, 16, widget.low ? 8 : 12),
      padding: EdgeInsets.fromLTRB(
        18,
        widget.low ? 0 : 6,
        6,
        widget.low ? 0 : 6,
      ),
      decoration: BoxDecoration(
        color: look.ink,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(
                _said,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: look.body.copyWith(
                  color: look.page,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          TextButton(
            key: ValueKey<String>(widget.undoKey),
            onPressed: widget.onUndo,
            // The accent itself: the bar is in the ink, where a look's accentMark may be the ink too.
            style: TextButton.styleFrom(foregroundColor: look.accent),
            child: Text(
              look.loud('Undo'),
              style: look.body.copyWith(
                color: look.accent,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
    return Moved(
      node: widget.node,
      child: IgnorePointer(
        ignoring: !shown,
        child: ExcludeSemantics(excluding: !shown, child: bar),
      ),
    );
  }
}
