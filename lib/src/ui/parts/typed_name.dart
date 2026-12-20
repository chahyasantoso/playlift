import 'package:flutter/services.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../motion/editor_motion.dart';
import '../../motion/motion_stage.dart';

/// The workout's name as it is typed: each new letter drops in from above and lands with a
/// bounce, and a deleted letter tips over and falls away. An unseen text field over it takes the
/// typing, so the phone's keyboard, its cursor keys and pasting all work as usual; the letters
/// show what it holds.
class TypedName extends StatefulWidget {
  final String text;
  final ValueChanged<String> onChanged;
  final TextStyle style;
  final Color caret;

  /// What shows while the name is empty.
  final String hint;
  final TextStyle hintStyle;

  /// Whether the field takes the keyboard as soon as it shows.
  final bool autofocus;

  const TypedName({
    super.key,
    required this.text,
    required this.onChanged,
    required this.style,
    required this.caret,
    required this.hint,
    required this.hintStyle,
    this.autofocus = false,
  });

  @override
  State<TypedName> createState() => _TypedNameState();
}

/// One letter on show: its character, its node and the element moving it.
typedef _Letter = ({
  String char,
  GerakNode node,
  GerakElement<GerakNode> moving,
});

class _TypedNameState extends State<TypedName> {
  late final MotionStage _stage = context.read<MotionStage>();
  late final TextEditingController _field = TextEditingController(
    text: widget.text,
  );
  final FocusNode _focus = FocusNode(debugLabel: 'workout name');
  final List<_Letter> _letters = [];
  final List<_Letter> _falling = [];
  var _made = 0;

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
    final node = GerakNode(name: 'name letter ${_made++}');
    final calm = _stage.reduced;
    final moving = _stage.engine.element(
      node,
      dropping
          ? (calm ? const {'opacity': 0} : const {'y': -46, 'opacity': 0})
          : const {'opacity': 1},
    );
    if (dropping) moving.run(typedIn, calm);
    return (char: char, node: node, moving: moving);
  }

  @override
  void didUpdateWidget(TypedName old) {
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
    final gone = _letters.sublist(same);
    _letters.removeRange(same, _letters.length);
    for (final letter in gone) {
      _fall(letter);
    }
    for (final char in chars.skip(same)) {
      _letters.add(_letter(char, dropping: true));
    }
  }

  void _fall(_Letter letter) {
    _falling.add(letter);
    final stand = GerakNode(
      name: '${letter.node.name} out',
      onRemoved: (node) {
        node.dispose();
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => letter.node.dispose(),
        );
        if (!mounted) return;
        setState(() => _falling.remove(letter));
      },
    );
    letter.moving.removeWith(typedOut, _stage.reduced);
    _stage.engine
        .element(stand, const {'opacity': 1})
        .removeWith(typedOut, _stage.reduced);
  }

  @override
  void dispose() {
    for (final letter in [..._letters, ..._falling]) {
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
        // The letters, then the falling ones laid over the end, where they were. A name too long
        // for the field shrinks to fit it.
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (empty && _falling.isEmpty)
                Text(widget.hint, style: widget.hintStyle),
              for (final letter in _letters) _drawn(letter),
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [for (final letter in _falling) _drawn(letter)],
                  ),
                ],
              ),
              if (_focus.hasFocus)
                _Caret(
                  color: widget.caret,
                  height: (widget.style.fontSize ?? 30) * 0.9,
                ),
            ],
          ),
        ),
        Positioned.fill(
          child: Opacity(
            opacity: 0,
            child: TextField(
              key: const ValueKey<String>('workout name'),
              controller: _field,
              focusNode: _focus,
              autofocus: widget.autofocus,
              onChanged: widget.onChanged,
              maxLength: 18,
              maxLengthEnforcement: MaxLengthEnforcement.enforced,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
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

/// A blinking bar at the end of the name, standing in for the hidden field's own cursor.
class _Caret extends StatefulWidget {
  final Color color;
  final double height;

  const _Caret({required this.color, required this.height});

  @override
  State<_Caret> createState() => _CaretState();
}

class _CaretState extends State<_Caret> with SingleTickerProviderStateMixin {
  late final AnimationController _blink = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  )..repeat();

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
