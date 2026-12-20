import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../../motion/motion_stage.dart';

/// A count whose digits roll like an odometer's when it changes: gerak's [RollingCount] on the
/// screen's engine ([MotionStage]), still with reduced motion.
///
/// Room for [digits] digits is kept, the number sitting at its right, so nothing beside it shifts
/// as the number changes; a number with more digits takes more room. With [pad] the number is
/// shown with leading zeros up to [digits] (a clock's seconds). A new style (a look switch) draws
/// the number afresh rather than rolling it.
class RollingNumber extends StatelessWidget {
  final int count;
  final TextStyle style;
  final int digits;
  final bool pad;

  const RollingNumber(
    this.count, {
    super.key,
    required this.style,
    this.digits = 1,
    this.pad = false,
  });

  @override
  Widget build(BuildContext context) {
    final stage = context.read<MotionStage>();
    final text = pad ? '$count'.padLeft(digits, '0') : '$count';
    final merged = DefaultTextStyle.of(context).style.merge(style);
    final digit = _digitWidth(merged, MediaQuery.textScalerOf(context));
    return SizedBox(
      width: digit * math.max(digits, text.length),
      child: Align(
        alignment: Alignment.centerRight,
        child: RollingCount(
          text,
          key: ValueKey<TextStyle>(style),
          engine: stage.engine,
          style: style,
          reduced: stage.reduced,
        ),
      ),
    );
  }
}

final _widths = <(TextStyle, TextScaler), double>{};

/// The widest digit in [style], rounded up: every digit's room, as [RollingCount] gives it.
double _digitWidth(TextStyle style, TextScaler scaler) =>
    _widths.putIfAbsent((style, scaler), () {
      var widest = 0.0;
      for (var d = 0; d < 10; d++) {
        final painter = TextPainter(
          text: TextSpan(text: '$d', style: style),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
        )..layout();
        widest = math.max(widest, painter.width);
        painter.dispose();
      }
      return widest.ceilToDouble();
    });
