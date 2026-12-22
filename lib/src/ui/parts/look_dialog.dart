import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../look/look.dart';

/// One answer to a question asked with [askInLook]: its button's key and text, and what it
/// gives. A [strong] one is in the accent.
typedef Answer<T> = ({String key, String text, T? value, bool strong});

/// Asks a question in a dialog worn in the look, and returns the answer's value; null when it is
/// closed without one.
Future<T?> askInLook<T>(
  BuildContext context, {
  required String title,
  required String text,
  required List<Answer<T>> answers,
}) {
  // Read, not watched: this runs from a tap.
  final look = context.read<LookChoice>().look;
  return showDialog<T>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: look.surface,
      title: Text(
        title,
        style: look.display.copyWith(color: look.ink, fontSize: 24),
      ),
      content: Text(text, style: look.body.copyWith(color: look.dim)),
      actions: [
        for (final answer in answers)
          TextButton(
            key: ValueKey<String>(answer.key),
            onPressed: () => Navigator.of(context).pop(answer.value),
            child: Text(
              answer.text,
              style: answer.strong
                  ? look.body.copyWith(
                      color: look.accentMark,
                      fontWeight: FontWeight.w800,
                    )
                  : look.body.copyWith(color: look.dim),
            ),
          ),
      ],
    ),
  );
}
