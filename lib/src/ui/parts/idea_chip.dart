import 'package:material_ui/material_ui.dart';

import '../../look/look.dart';

/// A name to pick instead of typing it, under a name field.
class IdeaChip extends StatelessWidget {
  final String text;
  final VoidCallback onPressed;

  const IdeaChip(this.text, {super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return ActionChip(
      label: Text(text),
      labelStyle: look.body.copyWith(color: look.ink, fontSize: 12),
      backgroundColor: look.surface,
      side: BorderSide(color: look.line),
      visualDensity: VisualDensity.compact,
      onPressed: onPressed,
    );
  }
}
