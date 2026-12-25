import 'package:gerak/gerak.dart';
import 'package:gerak/tools.dart';

import '../domain/movement.dart';
import '../domain/shot.dart';
import 'actor.dart';
import 'cast.dart';
import 'cover_scene.dart';
import 'hold_scene.dart';
import 'press_scene.dart';
import 'pull_scene.dart';
import 'rest_scene.dart';
import 'scene.dart';

/// The artwork on a motion scene: one scene at a time, each taking the plate and the line over from
/// the last.
final class Artwork<N> {
  final Cast<N> _cast;

  /// The share of the rest used up, 0 to 1.
  final Value gone;
  ArtScene? _current;

  Artwork(MotionScene<N> scene)
    : _cast = Cast(scene),
      gone = scene.engine.value(0);

  /// Plays the scene for [shot] on [ground]; a rest's line goes round the big button at [ring].
  void show(Shot shot, {required Ground ground, required RingPlace ring}) {
    _current?.leave();
    _current = switch (shot) {
      CoverShot() || FinishedShot() => CoverScene(_cast, ground: ground),
      RestShot() => RestScene(_cast, ring: ring, gone: gone),
      SetShot(:final movement, :final set) => switch (movement) {
        Movement.press => PressScene(_cast, ground: ground, set: set),
        Movement.pullUp => PullScene(_cast, Pull.up, ground: ground, set: set),
        Movement.pullIn => PullScene(
          _cast,
          Pull.side,
          ground: ground,
          set: set,
        ),
        Movement.pullDown => PullScene(
          _cast,
          Pull.down,
          ground: ground,
          set: set,
        ),
        Movement.hold => HoldScene(_cast, ground: ground, set: set),
      },
    };
  }

  /// Plays one rep, when a set plays.
  void rep() {
    if (_current case final SetScene scene) scene.rep();
  }
}
