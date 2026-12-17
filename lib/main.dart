import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'app.dart';
import 'src/state/workout_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Playlift is made for a portrait phone.
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  // The workouts saved on the phone, or the made-up library on a first run.
  final store = await WorkoutStore.load(PrefsSaver());
  runApp(PlayliftApp(store: store));
}
