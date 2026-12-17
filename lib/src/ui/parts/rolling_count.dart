import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../../motion/motion_stage.dart';

/// How long one digit takes to roll, and how much later each next one to the left starts, in ms.
const rollMs = 300.0;
const rollStaggerMs = 45.0;

/// A number whose digits roll like an odometer's when it changes: each digit that changes slides
/// up and out as the new one slides up in, the right-hand end first (as the shop example's
/// rolling price does).
///
/// Each digit has the same room, and [digits] digits' room is kept (the number sits at its
/// right), so the digits stay put as the number changes; a number with more digits takes more
/// room. With [pad] the number is shown with leading zeros up to [digits] (a clock's seconds).
/// A new style (a look switch) draws the number afresh rather than sliding it.
class RollingCount extends StatelessWidget {
  final int count;
  final TextStyle style;
  final int digits;
  final bool pad;

  const RollingCount(
    this.count, {
    super.key,
    required this.style,
    this.digits = 1,
    this.pad = false,
  });

  @override
  Widget build(BuildContext context) {
    final text = pad ? '$count'.padLeft(digits, '0') : '$count';
    final chars = text.characters.toList();
    final last = chars.length - 1;
    final width = _digitWidth(style);
    return Semantics(
      label: '$count',
      excludeSemantics: true,
      child: SizedBox(
        width: width * math.max(digits, chars.length),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            for (final (i, char) in chars.indexed)
              _RollingDigit(
                // Counted from the right, so the ones stay the ones when the number grows a digit.
                key: ValueKey<(int, TextStyle)>((last - i, style)),
                char: char,
                style: style,
                width: width,
                delay: (last - i) * rollStaggerMs,
              ),
          ],
        ),
      ),
    );
  }
}

final _widths = <TextStyle, double>{};

/// The widest digit in [style]: every digit gets this much room, so the number keeps its width
/// as its digits change and nothing beside it shifts.
double _digitWidth(TextStyle style) => _widths.putIfAbsent(style, () {
  var widest = 0.0;
  for (var d = 0; d < 10; d++) {
    final painter = TextPainter(
      text: TextSpan(text: '$d', style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    widest = math.max(widest, painter.width);
    painter.dispose();
  }
  return widest.ceilToDouble();
});

class _RollingDigit extends StatefulWidget {
  final String char;
  final TextStyle style;
  final double width;
  final double delay;

  const _RollingDigit({
    super.key,
    required this.char,
    required this.style,
    required this.width,
    required this.delay,
  });

  @override
  State<_RollingDigit> createState() => _RollingDigitState();
}

class _RollingDigitState extends State<_RollingDigit>
    with GerakOwner<_RollingDigit> {
  late final MotionStage _stage;
  late final GerakElement<GerakNode> _outElement;
  late final GerakElement<GerakNode> _inElement;
  String? _old;

  @override
  void initState() {
    super.initState();
    _stage = context.read<MotionStage>();
    _outElement = own(_stage.engine, const {'opacity': 0}, name: 'roll out');
    _inElement = own(_stage.engine, const {}, name: 'roll in');
  }

  _Roll get _params => (
    height: (widget.style.fontSize ?? 14) * 1.1,
    delay: widget.delay,
    fromY: 0,
    fromOpacity: 1,
  );

  @override
  void didUpdateWidget(_RollingDigit old) {
    super.didUpdateWidget(old);
    if (old.char == widget.char || _stage.reduced) return;
    _old = old.char;
    // The old digit leaves from where it is now: still rolling in when the count changes again,
    // it goes up and out from part way, at once.
    final now = _inElement.gerakNode.pose;
    final fromY = (now['y'] ?? 0).toDouble();
    final midway = fromY.abs() > 0.5;
    // Started while the frame builds, so both rolls are drawn in this frame: the new digit
    // never shows at rest before the old one goes.
    _outElement
      ..cut()
      ..run(_rollOut, (
        height: _params.height,
        delay: midway ? 0.0 : widget.delay,
        fromY: fromY,
        fromOpacity: (now['opacity'] ?? 1).toDouble(),
      ));
    _inElement
      ..cut()
      ..run(_rollIn, _params);
  }

  @override
  Widget build(BuildContext context) {
    final old = _old;
    return ClipRect(
      child: SizedBox(
        width: widget.width,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Moved(
              node: _inElement.gerakNode,
              child: Text(widget.char, style: widget.style),
            ),
            if (old != null)
              Positioned.fill(
                child: Moved(
                  node: _outElement.gerakNode,
                  child: Center(child: Text(old, style: widget.style)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A roll: how far a digit travels, when it starts, and (for the leaving digit) where it is and
/// how visible when it starts.
typedef _Roll = ({
  double height,
  double delay,
  double fromY,
  double fromOpacity,
});

double _rolled(double t, _Roll roll) {
  final u = ((t - roll.delay) / rollMs).clamp(0.0, 1.0);
  return 1 - math.pow(1 - u, 3).toDouble();
}

/// The old digit: where it is until its turn, then up and out. It is gone well before the roll
/// ends, so a quick second change never catches it in sight.
final _rollOut = Move<_Roll>((t, _, roll, _) {
  if (t >= roll.delay + rollMs + 1) return null;
  final e = _rolled(t, roll);
  return {
    'y': roll.fromY + (-roll.height - roll.fromY) * e,
    'opacity': roll.fromOpacity * (1 - e / 0.6).clamp(0.0, 1.0),
  };
}, name: 'roll out');

/// The new digit: below, unseen, until its turn, then up into place.
final _rollIn = Move<_Roll>((t, _, roll, _) {
  if (t >= roll.delay + rollMs + 1) return null;
  final e = _rolled(t, roll);
  return {
    'y': roll.height * (1 - e),
    'opacity': ((e - 0.15) / 0.85).clamp(0.0, 1.0),
  };
}, name: 'roll in');
