import 'package:gerak_flutter/gerak_flutter.dart';

/// What a screen's motion offers the parts it shares with other screens (Moko, a split title, a
/// rolling count): its engine, whether motion is reduced, and its nodes by name. Now playing's
/// [PlayerStage] and the Library's [LibraryStage] are both one; each screen provides its own as a
/// `MotionStage`, so a shared part moves on the engine of the screen it is on.
abstract interface class MotionStage {
  /// The engine every move on this screen runs on.
  Engine<GerakNode> get engine;

  /// Whether motion is reduced, by the engine's policy (`MotionPolicy`), which each page keeps in
  /// step with the phone's setting.
  bool get reduced;

  /// The node named [name], made the first time it is asked for.
  GerakNode node(String name);
}
