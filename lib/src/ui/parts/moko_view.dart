import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../../look/look.dart';
import '../../motion/moko_motion.dart';
import '../../motion/motion_stage.dart';

/// Moko lifting its bar: the body, the two arms on their rigs, the bar and the hands, each on its
/// own node (see `moko_motion.dart`). A placeholder of flat shapes until the real 3D Moko.
class MokoView extends StatelessWidget {
  const MokoView({super.key});

  @override
  Widget build(BuildContext context) {
    final stage = context.read<MotionStage>();
    final look = Look.of(context);
    Widget at(
      String name,
      Size size,
      Widget child, {
      Alignment alignment = Alignment.center,
    }) => Positioned(
      left: mokoWidth / 2 - size.width / 2,
      top: mokoHeight / 2 - size.height / 2,
      width: size.width,
      height: size.height,
      child: Moved(node: stage.node(name), alignment: alignment, child: child),
    );

    Widget bone(String name) =>
        at(name, const Size(boneLength * 2, 13), _Bone(look: look));

    return Semantics(
      label: 'Moko lifting',
      child: SizedBox(
        width: mokoWidth,
        height: mokoHeight,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            at(
              'moko body',
              const Size(_bodyWidth, _bodyHeight),
              _Body(look: look, eyes: stage.node('moko eyes')),
              alignment: Alignment.bottomCenter,
            ),
            for (final side in ['L', 'R']) ...[
              bone('moko upper $side'),
              bone('moko lower $side'),
            ],
            at('moko bar', const Size(150, 34), _Bar(look: look)),
            for (final side in ['L', 'R'])
              at('moko hand $side', const Size(17, 17), _Hand(look: look)),
          ],
        ),
      ),
    );
  }
}

const _bodyWidth = 118.0;
const _bodyHeight = 126.0;

/// Moko's body: a round blob with a belly, two ears, a face and two stubby legs. Its middle is the
/// body node's origin, a little below the blob's middle; it squashes from its feet.
class _Body extends StatelessWidget {
  final Look look;
  final GerakNode eyes;

  const _Body({required this.look, required this.eyes});

  @override
  Widget build(BuildContext context) {
    final outline = Border.all(color: look.mokoInk, width: 2.5);
    Widget leg() => Container(
      width: 24,
      height: 26,
      decoration: BoxDecoration(
        color: look.mokoBody,
        border: outline,
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(10),
          top: Radius.circular(4),
        ),
      ),
    );
    Widget ear(double turn) => Transform.rotate(
      angle: turn,
      child: Container(
        width: 26,
        height: 30,
        decoration: BoxDecoration(
          color: look.mokoBody,
          border: outline,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(14),
            bottom: Radius.circular(6),
          ),
        ),
      ),
    );
    Widget eye() => Container(
      width: 13,
      height: 17,
      decoration: BoxDecoration(
        color: look.mokoInk,
        borderRadius: BorderRadius.circular(8),
      ),
      alignment: const Alignment(0.4, -0.5),
      child: Container(
        width: 4,
        height: 4,
        decoration: const BoxDecoration(
          color: Color(0xFFFFFFFF),
          shape: BoxShape.circle,
        ),
      ),
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(left: 26, bottom: 0, child: leg()),
        Positioned(right: 26, bottom: 0, child: leg()),
        Positioned(left: 14, top: -4, child: ear(-0.35)),
        Positioned(right: 14, top: -4, child: ear(0.35)),
        Positioned(
          left: 0,
          right: 0,
          top: 8,
          height: 104,
          child: Container(
            decoration: BoxDecoration(
              color: look.mokoBody,
              border: outline,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(56),
                bottom: Radius.circular(44),
              ),
            ),
          ),
        ),
        Positioned(
          left: 28,
          right: 28,
          top: 52,
          height: 54,
          child: Container(
            decoration: BoxDecoration(
              color: look.mokoBelly,
              borderRadius: BorderRadius.circular(30),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 28,
          child: Moved(
            node: eyes,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [eye(), const SizedBox(width: 22), eye()],
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 50,
          child: Center(
            child: Container(
              width: 14,
              height: 7,
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: look.mokoInk, width: 2.5),
                ),
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(7),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// One bone of an arm: drawn from the joint's start to its end, which is the node's origin (the
/// box's middle), so only the box's left half is filled.
class _Bone extends StatelessWidget {
  final Look look;

  const _Bone({required this.look});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Container(
          decoration: BoxDecoration(
            color: look.mokoBody,
            border: Border.all(color: look.mokoInk, width: 2.5),
            borderRadius: BorderRadius.circular(7),
          ),
        ),
      ),
      const Spacer(),
    ],
  );
}

class _Hand extends StatelessWidget {
  final Look look;

  const _Hand({required this.look});

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: look.mokoBody,
      shape: BoxShape.circle,
      border: Border.all(color: look.mokoInk, width: 2.5),
    ),
  );
}

/// The bar: a rod with a weight on each end.
class _Bar extends StatelessWidget {
  final Look look;

  const _Bar({required this.look});

  @override
  Widget build(BuildContext context) {
    Widget weight() => Container(
      width: 14,
      decoration: BoxDecoration(
        color: look.mokoBar,
        border: Border.all(color: look.mokoInk, width: 2),
        borderRadius: BorderRadius.circular(4),
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        weight(),
        Expanded(
          child: Center(
            child: Container(
              height: 6,
              decoration: BoxDecoration(
                color: look.mokoBar,
                border: Border.all(color: look.mokoInk, width: 1.5),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ),
        weight(),
      ],
    );
  }
}
