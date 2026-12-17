import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../../motion/motion_stage.dart';

/// How much later each next letter of a title starts, and how long one takes, in ms.
const letterStaggerMs = 26.0;
const letterMs = 420.0;
const letterOutMs = 260.0;

/// A title that changes letter by letter: the old letters lift and fade out, the new ones rise
/// in one after another, tipping up as they come.
class SplitTitle extends StatefulWidget {
  final String text;
  final TextStyle style;
  final TextAlign textAlign;

  /// What each letter's node is called, with its place after it.
  final String name;

  const SplitTitle(
    this.text, {
    super.key,
    required this.style,
    this.textAlign = TextAlign.center,
    this.name = 'title letter',
  });

  @override
  State<SplitTitle> createState() => _SplitTitleState();
}

class _SplitTitleState extends State<SplitTitle> {
  late final MotionStage _stage;
  late _Shown _shown;
  final List<_Shown> _leaving = [];
  final List<GerakElement<GerakNode>> _outs = [];
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _stage = context.read<MotionStage>();
    _shown = _enter(widget.text);
  }

  /// How long the old letters of a title of [length] take to clear.
  double _outMs(int length) => _stage.reduced
      ? 0
      : letterOutMs * 0.6 + length * letterStaggerMs * 0.5 * 0.4;

  _Shown _enter(String text, {double after = 0}) {
    final split = splitText(text, name: widget.name);
    final calm = _stage.reduced;
    final elements = [
      for (final (i, piece) in split.pieces.indexed)
        _stage.engine.element(
          piece.node,
          calm
              ? const {'opacity': 0}
              : const {'y': 30, 'rotateX': -80, 'opacity': 0},
        )..run(_letterIn, (delay: after + i * letterStaggerMs, calm: calm)),
    ];
    return (split: split, style: widget.style, elements: elements);
  }

  @override
  void didUpdateWidget(SplitTitle old) {
    super.didUpdateWidget(old);
    // A new look brings new letter widths, so the same title comes in afresh in it too.
    if (old.text == widget.text && old.style == widget.style) return;
    final calm = _stage.reduced;
    final leaving = _shown;
    var last = 0.0;
    for (final (i, element) in leaving.elements.indexed) {
      last = i * letterStaggerMs * 0.5;
      element.removeWith(_letterOut, (delay: last, calm: calm));
    }
    // A stand-in leaves with the last letter; once it is gone the old title is taken out of the
    // tree, so its letters never show again at rest, and its nodes go the frame after.
    GerakElement<GerakNode>? stand;
    final out = GerakNode(
      name: 'title out',
      onRemoved: (node) {
        node.dispose();
        _outs.remove(stand);
        if (_closing || !mounted) return;
        setState(() => _leaving.remove(leaving));
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => leaving.split.dispose(),
        );
      },
    );
    stand = _stage.engine.element(out, const {'opacity': 1})
      ..removeWith(_letterOut, (delay: last, calm: calm));
    _outs.add(stand);
    _leaving.add(leaving);
    _shown = _enter(widget.text, after: _outMs(old.text.length));
  }

  @override
  void dispose() {
    _closing = true;
    for (final stand in [..._outs]) {
      stand.remove(now: true);
    }
    for (final shown in [..._leaving, _shown]) {
      for (final element in shown.elements) {
        element.remove(now: true);
      }
      shown.split.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      for (final shown in [..._leaving, _shown])
        FittedBox(
          key: ObjectKey(shown.split),
          fit: BoxFit.scaleDown,
          child: SplitText(
            shown.split,
            // Each title keeps the look it came in with, so a leaving title never reflows.
            style: shown.style,
            textAlign: widget.textAlign,
            maxLines: 1,
          ),
        ),
    ],
  );
}

typedef _Shown = ({
  TextSplit split,
  TextStyle style,
  List<GerakElement<GerakNode>> elements,
});

typedef _Letter = ({double delay, bool calm});

/// A new letter: after its delay, it rises into place and tips up; calm, it only fades in.
final _letterIn = Move<_Letter>((t, _, letter, _) {
  final ms = letter.calm ? 200.0 : letterMs;
  final delay = letter.calm ? 0.0 : letter.delay;
  if (t >= delay + ms + 1) return null;
  final u = ((t - delay) / ms).clamp(0.0, 1.0);
  if (letter.calm) return {'opacity': u};
  final e = 1 - (1 - u) * (1 - u) * (1 - u);
  return {
    'y': 30 * (1 - e),
    'rotateX': -80 * (1 - e),
    'opacity': (u * 2.5).clamp(0.0, 1.0),
  };
}, name: 'letter in');

/// An old letter: lifts and fades out; calm, it only fades.
final _letterOut = Move<_Letter>((t, start, letter, _) {
  final ms = letter.calm ? 160.0 : letterOutMs;
  final delay = letter.calm ? 0.0 : letter.delay;
  if (t >= delay + ms + 1) return null;
  final u = ((t - delay) / ms).clamp(0.0, 1.0);
  final from = start.pose['y'] ?? 0;
  if (letter.calm) return {'opacity': 1 - u};
  return {'y': from - 22 * u * u, 'opacity': 1 - u};
}, name: 'letter out');
