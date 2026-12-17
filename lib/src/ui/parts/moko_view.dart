import 'package:flutter/widgets.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../../domain/moko_stage.dart';
import '../../motion/moko_motion.dart';
import '../../motion/motion_stage.dart';
import '../../state/moko_growth.dart';
import '../moko/moko_3d.dart';
import '../moko/moko_art.dart';
import '../moko/moko_flat.dart';

/// Where Moko's feet meet the floor in the Moko box, as an alignment: each form grows from there.
const mokoFloor = Alignment(0, 63 / (mokoHeight / 2));

/// How long Moko takes to fade out of one form and into another, when the form it shows changes.
const mokoSwapOutMs = 140.0;
const mokoSwapInMs = 200.0;

/// Moko lifting its bar, in the form its level has reached (or [stage]), each part on its own rig
/// node (see `moko_motion.dart`). Drawn in real-time 3D where the phone can, else in 2.5D from the
/// same nodes, so the screens never know which.
///
/// When the form changes, Moko fades out on its `moko form` node, the new form is swapped in
/// while it is unseen, and it fades back in: the forms differ in size, so a swap in sight would
/// jump.
class MokoView extends StatefulWidget {
  /// The form to draw, when not Moko's own: Done shows the old one until it evolves.
  final MokoStage? stage;

  /// How far Moko has turned about its upright axis, in turns (3D only; 2.5D turns with frames).
  final double turn;

  const MokoView({super.key, this.stage, this.turn = 0});

  @override
  State<MokoView> createState() => _MokoViewState();
}

class _MokoViewState extends State<MokoView> {
  late final MotionStage _motion = context.read<MotionStage>();
  // Each Moko fades on a node of its own, so a Moko built afresh (as the one that flies between
  // screens) is never taken for one that changed its form in sight.
  final GerakNode _formNode = GerakNode(name: 'moko form');
  late final GerakElement<GerakNode> _fade = _motion.engine.element(
    _formNode,
    const {'opacity': 1},
  );
  MokoStage? _shown;
  MokoStage? _next;

  MokoStage _wanted() =>
      widget.stage ??
      MokoStage.at(Provider.of<MokoGrowth?>(context)?.level ?? 1);

  @override
  void initState() {
    super.initState();
    // The fade's element holds Moko in sight from the start, so the node is always gerak's.
    _fade;
    _formNode.addListener(_onFade);
  }

  @override
  void dispose() {
    _formNode.removeListener(_onFade);
    // The node is left to go with this Moko: the engine and the check may still read it this frame.
    _fade.remove(now: true);
    super.dispose();
  }

  /// Once Moko has faded out, the waiting form takes its place.
  void _onFade() {
    final next = _next;
    if (next == null || (_formNode.pose['opacity'] ?? 1) > 0.02) return;
    setState(() {
      _shown = next;
      _next = null;
    });
  }

  void _swapTo(MokoStage form) {
    _next = form;
    MokoArt.load(form);
    _fade
      ..cut()
      ..run(
        keyframes,
        KeyframesParams(
          stops: [
            const Keyframe(at: 0, to: {'opacity': 1}),
            Keyframe(
              at: mokoSwapOutMs,
              to: const {'opacity': 0},
              ease: Eases.cubicIn,
            ),
            Keyframe(
              at: mokoSwapOutMs + mokoSwapInMs,
              to: const {'opacity': 1},
              ease: Eases.cubicOut,
            ),
          ],
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final wanted = _wanted();
    final shown = _shown ??= wanted;
    if (wanted != shown && wanted != _next) _swapTo(wanted);
    if (wanted == shown) _next = null;
    return Semantics(
      label: 'Moko lifting',
      child: Moved(
        node: _formNode,
        child: ValueListenableBuilder<int>(
          valueListenable: MokoArt.ready,
          builder: (context, _, _) {
            final art = MokoArt.of(shown);
            if (art == null) {
              MokoArt.load(shown);
              return const SizedBox(width: mokoWidth, height: mokoHeight);
            }
            GerakNode node(String part) => _motion.node('moko $part');
            final flat = MokoFlat(art: art, node: node);
            return Transform.scale(
              scale: shown.scale,
              alignment: mokoFloor,
              child: Moko3d.on
                  ? Moko3dBody(
                      stage: shown,
                      art: art,
                      node: node,
                      turn: widget.turn,
                      fallback: flat,
                    )
                  : flat,
            );
          },
        ),
      ),
    );
  }
}
