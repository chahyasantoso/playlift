import 'package:flutter/services.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../motion/typed_motion.dart';

/// Text as it is typed, each letter moved on its own: by default a new letter drops in from above
/// and lands with a bounce, and a deleted one tips over and falls away ([moves]). An unseen text
/// field over it takes the typing, so the phone's keyboard, its cursor keys and pasting all work
/// as usual; the letters show what it holds, with a caret of their own.
///
/// The letters move on [engine], the screen's own, and only fade when [reduced]. Text too long for
/// the room shrinks to fit it ([fit]). Nothing in it is Playlift's: the look, the field's key and
/// its rules all come from the caller.
class TypedText extends StatefulWidget {
  final String text;
  final ValueChanged<String> onChanged;
  final TextStyle style;

  /// The caret's colour.
  final Color caret;

  /// What shows while the text is empty.
  final String hint;
  final TextStyle hintStyle;

  /// The engine the letters move on, and whether motion is reduced.
  final Engine<GerakNode> engine;
  final bool reduced;

  /// How the letters come and go.
  final TypedMoves moves;

  /// What each letter's node is called, numbered: `<letterName> 0`, `<letterName> 1`, and on.
  final String letterName;

  /// The unseen field's key, for tests and scripts that type into it.
  final Key? fieldKey;

  /// Whether the field takes the keyboard as soon as it shows.
  final bool autofocus;

  /// The most characters it takes; null for no limit.
  final int? maxLength;
  final TextCapitalization textCapitalization;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;

  /// Whether text too long for the room shrinks to fit; if not, it runs on past the edge.
  final bool fit;

  TypedText({
    super.key,
    required this.text,
    required this.onChanged,
    required this.style,
    required this.caret,
    required this.engine,
    this.reduced = false,
    TypedMoves? moves,
    this.hint = '',
    this.hintStyle = const TextStyle(),
    this.letterName = 'letter',
    this.fieldKey,
    this.autofocus = false,
    this.maxLength,
    this.textCapitalization = TextCapitalization.none,
    this.textInputAction = TextInputAction.done,
    this.onSubmitted,
    this.fit = true,
  }) : moves = moves ?? typedMoves;

  @override
  State<TypedText> createState() => _TypedTextState();
}

/// One letter on show: its character, its node and the element moving it.
typedef _Letter = ({
  String char,
  GerakNode node,
  GerakElement<GerakNode> moving,
});

class _TypedTextState extends State<TypedText> {
  late final TextEditingController _field = TextEditingController(
    text: widget.text,
  );
  final FocusNode _focus = FocusNode(debugLabel: 'typed text');
  final List<_Letter> _letters = [];

  /// Letters falling away, each with how far from the start of the text it was, in px.
  final List<({_Letter letter, double x})> _falling = [];
  var _made = 0;

  /// How many times the text has changed, so the caret steadies at each.
  var _changes = 0;

  @override
  void initState() {
    super.initState();
    // The letters already there when it opens stand still.
    for (final char in widget.text.characters) {
      _letters.add(_letter(char, dropping: false));
    }
    _focus.addListener(() => setState(() {}));
  }

  _Letter _letter(String char, {required bool dropping}) {
    final node = GerakNode(name: '${widget.letterName} ${_made++}');
    final calm = widget.reduced;
    final moving = widget.engine.element(
      node,
      dropping ? widget.moves.from(calm: calm) : const {'opacity': 1},
    );
    if (dropping) moving.run(widget.moves.letterIn, calm);
    return (char: char, node: node, moving: moving);
  }

  @override
  void didUpdateWidget(TypedText old) {
    super.didUpdateWidget(old);
    if (widget.text != _field.text) {
      _field.value = TextEditingValue(
        text: widget.text,
        selection: TextSelection.collapsed(offset: widget.text.length),
      );
    }
    _show(widget.text);
  }

  /// Shows [text]: the letters it shares with what is on show from the start stay, the rest of
  /// the old ones fall away and the new ones drop in.
  void _show(String text) {
    final chars = text.characters.toList();
    var same = 0;
    while (same < chars.length &&
        same < _letters.length &&
        _letters[same].char == chars[same]) {
      same++;
    }
    if (same == chars.length && same == _letters.length) return;
    _changes++;
    final gone = _letters.sublist(same);
    final before = _letters.map((letter) => letter.char).toList();
    _letters.removeRange(same, _letters.length);
    for (final (i, letter) in gone.indexed) {
      _fall(letter, before.take(same + i).fold(0.0, (x, c) => x + _widthOf(c)));
    }
    for (final char in chars.skip(same)) {
      _letters.add(_letter(char, dropping: true));
    }
  }

  /// How wide [text] is drawn in the text's style: a letter stands on its own, so the text's
  /// width is the sum of its letters'.
  double _widthOf(String text) {
    if (text.isEmpty) return 0;
    final painter = TextPainter(
      text: TextSpan(text: text, style: widget.style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  /// [letter] falls away from where it stood, [x] px from the start of the text.
  void _fall(_Letter letter, double x) {
    final falling = (letter: letter, x: x);
    _falling.add(falling);
    final stand = GerakNode(
      name: '${letter.node.name} out',
      onRemoved: (node) {
        node.dispose();
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => letter.node.dispose(),
        );
        if (!mounted) return;
        setState(() => _falling.remove(falling));
      },
    );
    letter.moving.removeWith(widget.moves.letterOut, widget.reduced);
    widget.engine
        .element(stand, const {'opacity': 1})
        .removeWith(widget.moves.letterOut, widget.reduced);
  }

  @override
  void dispose() {
    for (final letter in [..._letters, for (final f in _falling) f.letter]) {
      letter.moving.remove(now: true);
    }
    _field.dispose();
    _focus.dispose();
    super.dispose();
  }

  Widget _drawn(_Letter letter) => Moved(
    node: letter.node,
    alignment: Alignment.bottomCenter,
    child: Text(letter.char, style: widget.style),
  );

  @override
  Widget build(BuildContext context) {
    final empty = _letters.isEmpty;
    return Stack(
      alignment: Alignment.centerLeft,
      children: [
        // The falling letters hang where they stood, taking no room, so the caret and the next
        // letter move up at once; then the letters. Empty, the caret stands before the hint, as
        // in a plain field. With [fit], text too long for the room shrinks to fit it.
        FittedBox(
          fit: widget.fit ? BoxFit.scaleDown : BoxFit.none,
          alignment: Alignment.centerLeft,
          clipBehavior: Clip.none,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.shrink(
                child: OverflowBox(
                  alignment: Alignment.centerLeft,
                  maxWidth: double.infinity,
                  maxHeight: double.infinity,
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    clipBehavior: Clip.none,
                    children: [
                      for (final f in _falling)
                        Transform.translate(
                          offset: Offset(f.x, 0),
                          child: _drawn(f.letter),
                        ),
                    ],
                  ),
                ),
              ),
              for (final letter in _letters) _drawn(letter),
              if (_focus.hasFocus)
                _Caret(
                  color: widget.caret,
                  height: (widget.style.fontSize ?? 30) * 0.9,
                  typed: _changes,
                ),
              if (empty) Text(widget.hint, style: widget.hintStyle),
            ],
          ),
        ),
        Positioned.fill(
          child: Opacity(
            opacity: 0,
            child: TextField(
              key: widget.fieldKey,
              controller: _field,
              focusNode: _focus,
              autofocus: widget.autofocus,
              onChanged: widget.onChanged,
              onSubmitted: widget.onSubmitted,
              maxLength: widget.maxLength,
              maxLengthEnforcement: MaxLengthEnforcement.enforced,
              textCapitalization: widget.textCapitalization,
              textInputAction: widget.textInputAction,
              decoration: const InputDecoration(
                border: InputBorder.none,
                counterText: '',
                isCollapsed: true,
              ),
              style: widget.style,
            ),
          ),
        ),
      ],
    );
  }
}

/// A blinking bar at the end of the text, standing in for the hidden field's own cursor. It shows
/// steady the moment a letter comes or goes ([typed] changes), and blinks again after.
class _Caret extends StatefulWidget {
  final Color color;
  final double height;
  final int typed;

  const _Caret({
    required this.color,
    required this.height,
    required this.typed,
  });

  @override
  State<_Caret> createState() => _CaretState();
}

class _CaretState extends State<_Caret> with SingleTickerProviderStateMixin {
  late final AnimationController _blink = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  )..repeat();

  @override
  void didUpdateWidget(_Caret old) {
    super.didUpdateWidget(old);
    if (old.typed != widget.typed) {
      _blink
        ..value = 0
        ..repeat();
    }
  }

  @override
  void dispose() {
    _blink.dispose();
    super.dispose();
  }

  @override
  // The blink changes the caret's colour, not its opacity, so the page's motion stays its own.
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _blink,
    builder: (context, _) => Container(
      margin: const EdgeInsets.only(left: 3),
      width: 3,
      height: widget.height,
      color: _blink.value < 0.5 ? widget.color : widget.color.withAlpha(0),
    ),
  );
}
