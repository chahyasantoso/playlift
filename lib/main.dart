import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'app.dart';
import 'src/features/moko/moko_feature.dart';
import 'src/features/moko/state/moko_growth.dart';
import 'src/features/moko/ui/moko_3d.dart';
import 'src/features/moko/ui/moko_art.dart';
import 'src/perf/flight_log.dart';
import 'src/state/feel.dart';
import 'src/state/history_store.dart';
import 'src/state/phone.dart';
import 'src/state/workout_store.dart';

Future<void> main() async {
  flightLog
      ? FlightBinding.ensureInitialized()
      : WidgetsFlutterBinding.ensureInitialized();
  // Playlift is made for a portrait phone.
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  // The workouts saved on the phone, or the made-up library on a first run.
  final store = await WorkoutStore.load(PrefsSaver());
  // The finished sessions and each exercise's best set.
  final history = await HistoryStore.load(PrefsSaver('playlift.history'));
  // The phone's buzz and the plate's click, whether the click is on, and the first-run guide.
  final feel = await Feel.load(PrefsSaver('playlift.feel'));
  // The workout left in progress last time, if any: the Library opens with it ready to resume.
  final session = PrefsSaver('playlift.session');
  final inProgress = await session.read();
  // Moko is dormant (lib/src/features/moko): with it off, its growth is neither read nor
  // written, and its models and pictures are not loaded.
  MokoGrowth? growth;
  if (mokoOnByDefault) {
    // How far Moko has grown, or its demo start on a first run.
    growth = await MokoGrowth.load(PrefsSaver('playlift.moko'));
    // Moko is drawn in real-time 3D where the phone can; Moko3d.start says no where it can't,
    // and the 2.5D Moko built from the same pictures takes its place. Its pictures load
    // meanwhile.
    await Future.wait([Moko3d.start(), MokoArt.loadAll()]);
  }
  runApp(
    PlayliftApp(
      store: store,
      growth: growth,
      history: history,
      feel: feel,
      phone: RealPhone(),
      session: session,
      inProgress: inProgress,
    ),
  );
}
