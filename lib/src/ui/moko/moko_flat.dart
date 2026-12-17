import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../../motion/moko_motion.dart';
import 'moko_art.dart';

/// The 2.5D Moko: each part's rendered picture drawn at its rig node's pose, inside the Moko box
/// (its origin in the box's middle). The eyes ride inside the body, as in 3D.
class MokoFlat extends StatelessWidget {
  final MokoArt art;

  /// The rig node for each part, by part name (`body`, `upper L`, ...).
  final GerakNode Function(String part) node;

  const MokoFlat({super.key, required this.art, required this.node});

  @override
  Widget build(BuildContext context) {
    const centre = Offset(mokoWidth / 2, mokoHeight / 2);
    final body = art.parts['body']!;
    final eyes = art.parts['eyes']!;
    final shadow = art.parts['shadow']!;
    return SizedBox(
      width: mokoWidth,
      height: mokoHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          _place(centre, shadow, atRest: true, child: _picture('shadow')),
          _place(
            centre,
            body,
            atRest: true,
            child: Moved(
              node: node('body'),
              alignment: _pivotOf(body),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  _picture('body'),
                  Positioned(
                    left: body.pivotX + eyes.atX - body.atX - eyes.pivotX,
                    top: body.pivotY + eyes.atY - body.atY - eyes.pivotY,
                    width: eyes.width,
                    height: eyes.height,
                    child: Moved(
                      node: node('eyes'),
                      alignment: _pivotOf(eyes),
                      child: _picture('eyes'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          for (final name in const [
            'upper L',
            'upper R',
            'lower L',
            'lower R',
            'bar',
            'hand L',
            'hand R',
          ])
            _bone(centre, name),
        ],
      ),
    );
  }

  /// A part whose node gives its pivot's place and its angle: its pivot sits on the box's middle,
  /// the node moves it from there, and the picture is turned back by the angle it was rendered at.
  Widget _bone(Offset centre, String name) {
    final part = art.parts[name]!;
    return _place(
      centre,
      part,
      atRest: false,
      child: Moved(
        node: node(name),
        alignment: _pivotOf(part),
        child: Transform.rotate(
          angle: -part.restDeg * math.pi / 180,
          alignment: _pivotOf(part),
          child: _picture(name),
        ),
      ),
    );
  }

  /// [part]'s picture with its pivot on the box's middle, or, [atRest], where it rests.
  Widget _place(
    Offset centre,
    MokoPart part, {
    required bool atRest,
    required Widget child,
  }) => Positioned(
    left: centre.dx + (atRest ? part.atX : 0) - part.pivotX,
    top: centre.dy + (atRest ? part.atY : 0) - part.pivotY,
    width: part.width,
    height: part.height,
    child: child,
  );

  Widget _picture(String name) {
    final part = art.parts[name]!;
    return RawImage(
      image: art.images[name],
      width: part.width,
      height: part.height,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.medium,
    );
  }
}

Alignment _pivotOf(MokoPart part) => Alignment(
  part.pivotX / part.width * 2 - 1,
  part.pivotY / part.height * 2 - 1,
);
