import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../domain/moko_stage.dart';
import '../../../look/look.dart';
import '../motion/moko_motion.dart';
import '../../../motion/motion_stage.dart';
import 'moko_view.dart';
import 'moko_3d.dart';
import 'moko_art.dart';

/// Moko on Now playing, ready to evolve on Done from [from] into [to] as the `moko evolve` node
/// says: the old form until the flash peaks (`form` 0), then the new one, turning round once into
/// place (`turn` 0 to 1). With no [to], it is Moko in its own form, at rest.
///
/// The flash, the rigged Moko and the 2.5D turn frames each fade on their own node (`evolve
/// flash`, `evolve rig`, `evolve turn`), so the rigged Moko is out of sight while the form swaps.
/// The 3D Moko turns itself, so it keeps its rigged body in sight and shows no frames. The tree is
/// the same before Done and during it, so the rigged Moko is never built afresh in sight.
class EvolvingMoko extends StatelessWidget {
  final MokoStage? from;
  final MokoStage? to;

  const EvolvingMoko({super.key, this.from, this.to});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final motion = context.read<MotionStage>();
    final node = motion.node('moko evolve');
    return ListenableBuilder(
      listenable: node,
      builder: (context, _) {
        final to = this.to;
        final pose = node.pose;
        final form = to == null
            ? null
            : (pose['form'] ?? 0) >= 0.5
            ? to
            : from;
        final turn = (pose['turn'] ?? 0).clamp(0.0, 1.0);
        final turning = to != null && form == to && turn > 0 && turn < 1;
        final art = to == null ? null : MokoArt.of(to);
        final frames = art?.turnFrames;
        const flashSize = mokoWidth * 1.4;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Moved(
              node: motion.node('evolve rig'),
              child: MokoView(stage: form, turn: turning ? turn : 0),
            ),
            if (!Moko3d.on)
              Positioned.fill(
                child: Moved(
                  node: motion.node('evolve turn'),
                  child: art != null && frames != null
                      ? _TurnFrame(art: art, frames: frames, turn: turn)
                      : const SizedBox.shrink(),
                ),
              ),
            Positioned(
              left: (mokoWidth - flashSize) / 2,
              top: (mokoHeight - flashSize) / 2,
              width: flashSize,
              height: flashSize,
              child: IgnorePointer(
                child: Moved(
                  node: motion.node('evolve flash'),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          const Color(0xFFFFF4E0),
                          look.accent.withValues(alpha: 0.85),
                          look.accent.withValues(alpha: 0),
                        ],
                        stops: const [0, 0.45, 1],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// One of the 2.5D Moko's turn frames, the one nearest [turn], its pivot on Moko's floor and
/// grown to its form's size, like the rigged parts it stands in for.
class _TurnFrame extends StatelessWidget {
  final MokoArt art;
  final List<ui.Image> frames;
  final double turn;

  const _TurnFrame({
    required this.art,
    required this.frames,
    required this.turn,
  });

  @override
  Widget build(BuildContext context) {
    final t = art.turn;
    final k = (turn * t.frames).round() % t.frames;
    // Sized by layout, not by a transform, about the point under Moko's middle on its floor.
    final scale = art.stage.scale;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: mokoWidth / 2 - t.pivotX * scale,
          top: mokoHeight / 2 + 63 - t.pivotY * scale,
          width: t.width * scale,
          height: t.height * scale,
          child: RawImage(image: frames[k], fit: BoxFit.fill),
        ),
      ],
    );
  }
}

/// The new form's name above Moko once it has evolved, its letters dropping in as it shows.
class EvolveName extends StatefulWidget {
  /// What it says, such as "Moko evolved: Young" or "New best: Bicep curl 14".
  final String text;

  /// How tall the line is; the name is fitted into it.
  final double height;

  const EvolveName({super.key, required this.text, this.height = 34});

  @override
  State<EvolveName> createState() => _EvolveNameState();
}

class _EvolveNameState extends State<EvolveName> {
  bool _shown = false;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final node = context.read<MotionStage>().node('evolve name');
    return Moved(
      node: node,
      child: ListenableBuilder(
        listenable: node,
        builder: (context, _) {
          // The letters drop in when the name first shows, not when Done starts.
          _shown = _shown || (node.pose['opacity'] ?? 0) > 0;
          if (!_shown) return SizedBox(height: widget.height);
          return SizedBox(
            height: widget.height,
            child: SwapText(
              look.loud(widget.text),
              engine: context.read<MotionStage>().engine,
              reduced: context.read<MotionStage>().reduced,
              name: 'evolve letter',
              style: look.display.copyWith(fontSize: 18, color: look.accentMark),
            ),
          );
        },
      ),
    );
  }
}
