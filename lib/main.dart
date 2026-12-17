import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'app.dart';
import 'src/state/history_store.dart';
import 'src/state/moko_growth.dart';
import 'src/ui/moko/moko_3d.dart';
import 'src/ui/moko/moko_art.dart';
import 'src/state/workout_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Playlift is made for a portrait phone.
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  // The workouts saved on the phone, or the made-up library on a first run.
  final store = await WorkoutStore.load(PrefsSaver());
  // How far Moko has grown, or its demo start on a first run.
  final growth = await MokoGrowth.load(PrefsSaver('playlift.moko'));
  // The finished sessions and each exercise's best set.
  final history = await HistoryStore.load(PrefsSaver('playlift.history'));
  // Moko is drawn in real-time 3D where the phone can; Moko3d.start says no where it can't, and
  // the 2.5D Moko built from the same pictures takes its place. Its pictures load meanwhile.
  await Future.wait([Moko3d.start(), MokoArt.loadAll()]);
  runApp(PlayliftApp(store: store, growth: growth, history: history));
}
