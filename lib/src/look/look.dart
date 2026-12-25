import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// How the Rep button is shaped.
enum ButtonShape { round, squircle }

/// Everything about how Playlift looks, in one swappable value: colours, type, corners, the plate,
/// the Rep button, the queue cards and Moko's colours. Screens take all of it from [Look.of] and
/// write no colour, font or radius of their own; motion never reads it, so a look can change
/// without touching how anything moves. `looks.dart` lists the looks.
final class Look {
  /// The look's name, as the Look menu shows it.
  final String name;

  /// The page behind everything, and a raised surface on it (the queue sheet, the bars).
  final Color page, surface;

  /// Text, and the quieter text under it.
  final Color ink, dim;

  /// The one accent colour, and text or icons drawn on it.
  final Color accent, onAccent;

  /// The accent where it is text, an icon or a thin line on the page or a card. A look whose
  /// accent is too pale to read on its paper sets a darker colour here and keeps [accent] for
  /// fills.
  final Color accentMark;

  /// Thin lines, empty set dots and the rest ring's track.
  final Color line;

  /// The status bar's and navigation bar's icons.
  final Brightness bars;

  /// The big type (titles, the rep count) and the small type (labels, lines).
  final TextStyle display, body;

  /// Whether the big type is set in capitals.
  final bool shout;

  /// How round boxes are.
  final double radius;

  /// The plate's rim, its face where there is no cover colour, its grooves and the label in its
  /// middle.
  final Color plateRim, plateFace, plateGrooves, plateLabel;

  /// Whether the plate shows the workout's cover colour on its face, or only [plateFace].
  final bool plateTinted;

  /// The Rep button's shape.
  final ButtonShape button;

  /// A queue card, its text, and the tick of a finished exercise.
  final Color card, cardInk, tick;

  /// Moko's body, its belly, its eyes and outlines, and its bar and weights.
  final Color mokoBody, mokoBelly, mokoInk, mokoBar;

  const Look({
    required this.name,
    required this.page,
    required this.surface,
    required this.ink,
    required this.dim,
    required this.accent,
    required this.onAccent,
    required this.accentMark,
    required this.line,
    required this.bars,
    required this.display,
    required this.body,
    required this.shout,
    required this.radius,
    required this.plateRim,
    required this.plateFace,
    required this.plateGrooves,
    required this.plateLabel,
    required this.plateTinted,
    required this.button,
    required this.card,
    required this.cardInk,
    required this.tick,
    required this.mokoBody,
    required this.mokoBelly,
    required this.mokoInk,
    required this.mokoBar,
  });

  /// Small quiet text: a caption under or over something ("Reps", "Playing from").
  TextStyle get caption => body.copyWith(color: dim, fontSize: 11);

  /// A small bold heading over a group or a value ("Up next", "Done").
  TextStyle get label => caption.copyWith(fontWeight: FontWeight.w700);

  /// A label spaced out, over a shelf or a page ("Recently played", "Edit workout").
  TextStyle get eyebrow => label.copyWith(letterSpacing: 1.2);

  /// Quiet text a step bigger: hints, and the line under a row ("3 × 12").
  TextStyle get note => body.copyWith(color: dim, fontSize: 12);

  /// [text] as the big type sets it.
  String loud(String text) => shout ? text.toUpperCase() : text;

  /// The look the app shows; a widget that asks builds again when it changes.
  static Look of(BuildContext context) => context.watch<LookChoice>().look;

  /// The Material theme of this look, so Material widgets (menus, the bottom sheet) wear it.
  ThemeData get theme {
    final dark = bars == Brightness.light;
    final scheme =
        ColorScheme.fromSeed(
          seedColor: accent,
          brightness: dark ? Brightness.dark : Brightness.light,
        ).copyWith(
          primary: accent,
          onPrimary: onAccent,
          surface: page,
          onSurface: ink,
          onSurfaceVariant: dim,
          surfaceContainerLow: surface,
          surfaceContainer: surface,
          surfaceContainerHigh: surface,
          outline: dim,
          outlineVariant: line,
        );
    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: page,
      textTheme: TextTheme(
        bodyMedium: body.copyWith(color: ink),
        bodyLarge: body.copyWith(color: ink),
        labelLarge: body.copyWith(color: ink, fontWeight: FontWeight.w700),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
        ),
        textStyle: body.copyWith(color: ink),
      ),
    );
  }
}

/// The look the app shows, which the Look menu changes.
class LookChoice extends ChangeNotifier {
  final List<Look> looks;
  Look _look;

  LookChoice(this.looks, {Look? initial}) : _look = initial ?? looks.first;

  Look get look => _look;

  /// The app's own choice, for what stands over a page rather than on it: Now playing's page wears
  /// the look in the colours of its artwork.
  static LookChoice ofApp(BuildContext context) =>
      Navigator.of(context).context.read<LookChoice>();

  /// Shows [look] from the next frame on.
  void choose(Look look) {
    if (identical(look, _look)) return;
    _look = look;
    notifyListeners();
  }

  /// The look after the one on show, round to the first: what the Look menu item offers.
  Look get following => looks[(looks.indexOf(_look) + 1) % looks.length];

  /// Shows the look after this one, round to the first.
  void next() => choose(following);
}
