import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../look/look.dart';
import '../motion/player_stage.dart';
import '../state/player_controller.dart';
import 'parts/set_controls.dart';

/// What each caption of the first-run guide says, in turn.
const guideCaptions = [
  'Tap Play as you start a set.',
  'Tap Done when you put the weight down.',
  'Rest runs, then the next set plays by itself.',
  "That's it. Tap anywhere to start.",
];

/// The first-run guide over Now playing: a dim veil, a caption card, and a ghost button with a
/// ghost finger over the real big button, tapping Play and then Done while Moko lifts behind
/// it. Any tap closes it. Its poses come from `guide_motion.dart` through the player's stage.
class GuideLayer extends StatefulWidget {
  const GuideLayer({super.key});

  @override
  State<GuideLayer> createState() => _GuideLayerState();
}

class _GuideLayerState extends State<GuideLayer> {
  /// Where the real big button sits in this layer, once it has been laid out.
  Rect? _button;

  void _measure() {
    if (!mounted) return;
    final stage = context.read<PlayerStage>();
    final target = stage.buttonKey.currentContext?.findRenderObject();
    final me = context.findRenderObject();
    if (target is! RenderBox || me is! RenderBox || !target.hasSize) return;
    final topLeft = target.localToGlobal(Offset.zero, ancestor: me);
    final rect = topLeft & target.size;
    if (rect != _button) setState(() => _button = rect);
  }

  @override
  Widget build(BuildContext context) {
    final guiding = context.select<PlayerController, bool>((p) => p.guiding);
    final stage = context.read<PlayerStage>();
    if (guiding) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    }
    final look = Look.of(context);
    final button = _button;

    // The layer's own node carries its fade; while it is hidden it lets every tap through.
    return IgnorePointer(
      ignoring: !guiding,
      child: Moved(
        node: stage.node('guide layer'),
        child: GestureDetector(
          key: const ValueKey<String>('guide'),
          behavior: HitTestBehavior.opaque,
          onTap: context.read<PlayerController>().closeGuide,
          child: Stack(
            children: [
              Positioned.fill(
                child: ColoredBox(color: Colors.black.withValues(alpha: 0.6)),
              ),
              Positioned(
                left: 24,
                right: 24,
                top: MediaQuery.paddingOf(context).top + 72,
                child: _Caption(stage: stage, look: look),
              ),
              if (button != null) ...[
                Positioned.fromRect(
                  rect: button,
                  child: _Ghost(stage: stage, look: look),
                ),
                Positioned(
                  left: button.center.dx - 22,
                  top: button.center.dy - 22,
                  child: _Finger(stage: stage, look: look),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Caption extends StatelessWidget {
  final PlayerStage stage;
  final Look look;

  const _Caption({required this.stage, required this.look});

  @override
  Widget build(BuildContext context) {
    return Moved(
      node: stage.node('guide caption'),
      builder: (context, pose, _) {
        final step = (pose['step'] ?? 0).round().clamp(0, 3);
        return Transform.translate(
          offset: Offset(0, pose['y'] ?? 0),
          child: Opacity(
            opacity: (pose['opacity'] ?? 1).clamp(0.0, 1.0),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: look.surface,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      look.loud('How a set goes'),
                      style: look.body.copyWith(
                        color: look.accentMark,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      guideCaptions[step],
                      key: ValueKey<String>('guide caption $step'),
                      style: look.display.copyWith(
                        color: look.ink,
                        fontSize: 22,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        for (var i = 0; i < guideCaptions.length; i++)
                          Container(
                            width: i == step ? 18 : 6,
                            height: 6,
                            margin: const EdgeInsets.only(right: 4),
                            decoration: BoxDecoration(
                              color: i == step ? look.accent : look.line,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The ghost button over the real one: Play, Done, then the rest ring filling.
class _Ghost extends StatelessWidget {
  final PlayerStage stage;
  final Look look;

  const _Ghost({required this.stage, required this.look});

  @override
  Widget build(BuildContext context) {
    final label = look.body.copyWith(
      color: look.onAccent,
      fontSize: 11,
      fontWeight: FontWeight.w700,
    );
    final shape = switch (look.button) {
      ButtonShape.round => const CircleBorder(),
      ButtonShape.squircle => RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(doneButtonSize * 0.36),
      ),
    };
    return Moved(
      node: stage.node('guide ghost'),
      builder: (context, pose, _) {
        final face = (pose['face'] ?? 0).round();
        final fill = pose['fill'] ?? 0;
        final resting = face == 2;
        return Stack(
          alignment: Alignment.center,
          children: [
            if (resting)
              Positioned.fill(
                child: CustomPaint(
                  painter: RestRingPainter(left: 1 - fill, look: look),
                ),
              ),
            Transform.scale(
              scale: pose['scale'] ?? 1,
              child: Container(
                width: doneButtonSize,
                height: doneButtonSize,
                alignment: Alignment.center,
                decoration: ShapeDecoration(
                  shape: shape,
                  color: resting ? look.surface : look.accent,
                ),
                child: switch (face) {
                  0 => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.play_arrow_rounded,
                        size: 48,
                        color: look.onAccent,
                      ),
                      Text(look.loud('Play'), style: label),
                    ],
                  ),
                  1 => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(look.loud('Done'), style: label),
                      Text(
                        '12',
                        style: look.display.copyWith(
                          fontSize: 40,
                          color: look.onAccent,
                        ),
                      ),
                    ],
                  ),
                  _ => Text(
                    '${(30 * (1 - fill)).ceil()}',
                    style: look.display.copyWith(fontSize: 34, color: look.ink),
                  ),
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The ghost fingertip: a soft round mark with a ring, pressing in on each tap.
class _Finger extends StatelessWidget {
  final PlayerStage stage;
  final Look look;

  const _Finger({required this.stage, required this.look});

  @override
  Widget build(BuildContext context) {
    return Moved(
      node: stage.node('guide finger'),
      builder: (context, pose, _) => Transform.translate(
        offset: Offset(pose['x'] ?? 0, pose['y'] ?? 0),
        child: Opacity(
          opacity: (pose['opacity'] ?? 0).clamp(0.0, 1.0),
          child: Transform.scale(
            scale: pose['scale'] ?? 1,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.85),
                border: Border.all(color: look.accent, width: 3),
                boxShadow: const [
                  BoxShadow(color: Color(0x66000000), blurRadius: 12),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
