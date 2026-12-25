import 'package:gerak/moves.dart';

import 'actor.dart';
import 'cast.dart';

/// One scene of the artwork. A scene takes over the plate and the line when it is made, from
/// wherever they are, and knows nothing of the scene before or after it, so any scene can follow
/// any other.
abstract interface class ArtScene {
  /// Lets the scene's own actors go. The next scene is made right after.
  void leave();
}

/// A scene for a set. This is the motion module to write for a new kind of movement.
abstract interface class SetScene implements ArtScene {
  /// Plays one rep, from the middle of the last one if need be.
  void rep();
}

/// Puts the set's [number] at [place], coming in from [from].
void showNumber<N>(
  SceneLayer<N> layer,
  int number, {
  required Map<String, double> place,
  required Map<String, double> from,
  required double at,
}) => layer
    .make('number', NumberActor(number, layer.ground), 1, {
      ...from,
      'scale': 1,
      'opacity': 1,
    })
    .run(
      springTo,
      SpringToParams(to: place, stiffness: 150, damping: 18),
      at: at,
    );
