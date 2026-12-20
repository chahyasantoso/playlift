/// Moko, the ember cub that grows with each finished workout, is a dormant feature: everything it
/// needs lives in this folder and still builds and is tested, but the app runs without it.
///
/// To wake it: build with `--dart-define=PLAYLIFT_CREATURE=true` (or pass `PlayliftApp(moko: true)`),
/// and put Moko's assets back in `pubspec.yaml` (the commented `assets/moko/` lines). See README.md
/// in this folder for where Moko reaches into the rest of the app.
library;

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

/// Whether Moko is on when the app is not told otherwise: off, unless the build defines
/// `PLAYLIFT_CREATURE=true`.
const mokoOnByDefault = bool.fromEnvironment('PLAYLIFT_CREATURE');

/// Whether Moko is on in this app, provided above every screen.
final class MokoFeature {
  final bool on;

  const MokoFeature(this.on);

  /// Whether Moko is on, for the screen at [context].
  static bool of(BuildContext context) => context.read<MokoFeature>().on;
}
