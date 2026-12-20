import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../look/look.dart';
import '../../../motion/player_stage.dart';
import '../../../state/player_controller.dart';
import '../../../ui/parts/rolling_number.dart';
import '../state/moko_growth.dart';

/// Moko's level badge and its bar, filling with the workout's points. When the bar fills, the
/// level goes up: the number rolls on and the badge pops in a glow.
class MokoLevelRow extends StatelessWidget {
  const MokoLevelRow({super.key});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final stage = context.read<PlayerStage>();
    final gain = context.read<PlayerController>().gain;
    if (gain == null) return const SizedBox.shrink();
    final earned = gain.levelledUp
        ? (gain.toLevel - gain.fromLevel) * pointsPerLevel +
              gain.toPoints -
              gain.fromPoints
        : gain.toPoints - gain.fromPoints;
    return Moved(
      node: stage.node('level bar'),
      builder: (context, pose, _) {
        final fill = (pose['fill'] ?? gain.fromFill).clamp(0.0, gain.toFill);
        final level = gain.fromLevel + fill.floor();
        final part = fill - fill.floor();
        final points = (part * pointsPerLevel).round();
        return Row(
          children: [
            SizedBox(
              width: 64,
              height: 64,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Moved(
                    node: stage.node('level glow'),
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: look.accent, width: 3),
                      ),
                    ),
                  ),
                  Moved(
                    node: stage.node('level badge'),
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: look.accent,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            look.loud('Lv'),
                            style: look.body.copyWith(
                              color: look.onAccent,
                              fontSize: 9,
                              height: 1,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          RollingNumber(
                            level,
                            style: look.display.copyWith(
                              color: look.onAccent,
                              fontSize: 22,
                              height: 1.05,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Text(
                        look.loud(
                          level > gain.fromLevel ? 'Moko levelled up' : 'Moko',
                        ),
                        style: look.body.copyWith(
                          color: look.ink,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '+$earned',
                        style: look.body.copyWith(
                          color: look.ink,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: SizedBox(
                      height: 10,
                      child: Stack(
                        children: [
                          Positioned.fill(child: ColoredBox(color: look.line)),
                          FractionallySizedBox(
                            widthFactor: part,
                            heightFactor: 1,
                            child: ColoredBox(color: look.accent),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '$points / $pointsPerLevel to level ${level + 1}',
                    style: look.body.copyWith(color: look.dim, fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// A glow behind Moko as it reaches a new level.
class MokoGlow extends StatelessWidget {
  final double size;

  const MokoGlow({super.key, required this.size});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Moved(
      node: context.read<PlayerStage>().node('moko glow'),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              look.accent.withValues(alpha: 0.55),
              look.accent.withValues(alpha: 0),
            ],
          ),
        ),
      ),
    );
  }
}
