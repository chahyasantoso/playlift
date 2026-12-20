import 'package:material_ui/material_ui.dart';

import '../../look/look.dart';

/// The look's main button: filled with the accent, its words in [Look.onAccent], bold and in the
/// look's case. Save, Add's Done, Edit and Back to Library are all this button, so a look styles
/// them in one place.
///
/// Without [onPressed] it is disabled: it wears the line colour and its words go quiet, with no
/// fade, so a page's motion stays its own.
class AccentButton extends StatelessWidget {
  /// What it says, before the look sets its case.
  final String text;
  final VoidCallback? onPressed;

  /// An icon before the words.
  final IconData? icon;

  /// How big its words are; the look's body size when null.
  final double? fontSize;

  /// Its padding and smallest size, where it differs from a [TextButton]'s.
  final EdgeInsetsGeometry? padding;
  final Size? minimumSize;

  /// Its corners: the button's own stadium when null.
  final OutlinedBorder? shape;

  /// What a screen reader says, when it should say more than [text].
  final String? semanticsLabel;

  const AccentButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.icon,
    this.fontSize,
    this.padding,
    this.minimumSize,
    this.shape,
    this.semanticsLabel,
  });

  /// The full-width button that ends a page, such as Back to Library: [height] tall, with the
  /// look's corners.
  factory AccentButton.wide(
    BuildContext context, {
    Key? key,
    required String text,
    required VoidCallback? onPressed,
    double height = 52,
    double fontSize = 16,
    String? semanticsLabel,
  }) => AccentButton(
    key: key,
    text: text,
    onPressed: onPressed,
    fontSize: fontSize,
    padding: EdgeInsets.zero,
    minimumSize: Size(double.infinity, height),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Look.of(context).radius),
    ),
    semanticsLabel: semanticsLabel,
  );

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final style = TextButton.styleFrom(
      backgroundColor: look.accent,
      foregroundColor: look.onAccent,
      disabledBackgroundColor: look.line,
      padding: padding,
      minimumSize: minimumSize,
      shape: shape,
    );
    final words = Text(
      look.loud(text),
      semanticsLabel: semanticsLabel,
      style: look.body.copyWith(
        color: onPressed == null ? look.dim : look.onAccent,
        fontSize: fontSize,
        fontWeight: FontWeight.w800,
      ),
    );
    final icon = this.icon;
    return icon == null
        ? TextButton(onPressed: onPressed, style: style, child: words)
        : TextButton.icon(
            onPressed: onPressed,
            style: style,
            icon: Icon(icon, size: 16),
            label: words,
          );
  }
}
