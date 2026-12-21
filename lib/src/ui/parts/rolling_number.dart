import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../../motion/motion_stage.dart';

/// A count whose digits roll like an odometer's when it changes: gerak's [RollingCount] on the
/// screen's engine ([MotionStage]), still with reduced motion. Room for [digits] digits is kept,
/// filled with leading zeros with [pad] (gerak's `minDigits` and `pad`).
///
/// With [after], it shows 0 until that many ms after it is built, then rolls up to [count] (the
/// Done screen's stats counting up as they land). With reduced motion it shows [count] at once.
class RollingNumber extends StatefulWidget {
  final int count;
  final TextStyle style;
  final int digits;
  final bool pad;
  final double? after;

  const RollingNumber(
    this.count, {
    super.key,
    required this.style,
    this.digits = 1,
    this.pad = false,
    this.after,
  });

  @override
  State<RollingNumber> createState() => _RollingNumberState();
}

class _RollingNumberState extends State<RollingNumber> {
  late final MotionStage _stage = context.read<MotionStage>();
  late int _shown;
  Timer? _wait;

  @override
  void initState() {
    super.initState();
    final after = widget.after;
    if (after == null || _stage.reduced) {
      _shown = widget.count;
      return;
    }
    _shown = 0;
    _wait = Timer(Duration(milliseconds: after.round()), () {
      if (mounted) setState(() => _shown = widget.count);
    });
  }

  @override
  void didUpdateWidget(RollingNumber old) {
    super.didUpdateWidget(old);
    if (_wait?.isActive != true) _shown = widget.count;
  }

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RollingCount(
    '$_shown',
    engine: _stage.engine,
    style: widget.style,
    reduced: _stage.reduced,
    minDigits: widget.digits,
    pad: widget.pad,
  );
}

/// [seconds] as a clock, minutes and seconds ("1:05"), each part rolling as it changes. Room is
/// kept for two digits of seconds, padded with a zero; [after] delays it as [RollingNumber]'s
/// does. With [semanticsLabel] a screen reader says that instead of the digits.
class RollingClock extends StatelessWidget {
  final int seconds;
  final TextStyle style;
  final double? after;
  final String? semanticsLabel;

  const RollingClock(
    this.seconds, {
    super.key,
    required this.style,
    this.after,
    this.semanticsLabel,
  });

  @override
  Widget build(BuildContext context) {
    final clock = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        RollingNumber(seconds ~/ 60, style: style, after: after),
        Text(':', style: style),
        RollingNumber(
          seconds % 60,
          digits: 2,
          pad: true,
          style: style,
          after: after,
        ),
      ],
    );
    final label = semanticsLabel;
    if (label == null) return clock;
    return Semantics(label: label, excludeSemantics: true, child: clock);
  }
}

/// [seconds] as a clock in plain text: "0:41".
String clockText(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
