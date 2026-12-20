import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Keeps a frame coming every frame around [child], as a phone's screen does.
///
/// gerak-flutter's `checkScene` (at 6881245) times each frame it pumps from the last frame Flutter
/// drew. When nothing asks for a frame, as when every gerak engine on screen is asleep, the test
/// draws none, and each pump then elapses more fake time than the last: the app's clock runs tens
/// of seconds ahead. Moko's breathing used to keep a frame coming; with Moko dormant, the screens
/// can rest completely, so the checks wrap the app in this. Drop it once `checkScene` times its
/// frames from the test's fake clock.
class EveryFrame extends StatefulWidget {
  final Widget child;

  const EveryFrame({super.key, required this.child});

  @override
  State<EveryFrame> createState() => _EveryFrameState();
}

class _EveryFrameState extends State<EveryFrame>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker((_) {})..start();

  @override
  void initState() {
    super.initState();
    _ticker;
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
