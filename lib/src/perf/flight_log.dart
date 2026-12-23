import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../motion/trip_stage.dart';

/// Whether each flight between the Library and a page over it is written to the phone's log, with
/// its slow frames: only in a build made with `--dart-define=FLIGHTS=true`, to look for stutter
/// that comes and goes. Read it with `adb logcat -s flutter`, lines starting `FRAMES`.
const flightLog = bool.fromEnvironment('FLIGHTS');

/// Gerak's log of slow frames, off but in a [flightLog] build. `flights.note` says what happened.
final flights = FrameLog();

TripStage? _followed;
int _count = 0;

/// Makes the app's binding, one that times each part of a frame in a [flightLog] build, and starts
/// [flights] there.
void startFlightLog() {
  if (!flightLog) {
    WidgetsFlutterBinding.ensureInitialized();
    return;
  }
  FrameLogBinding.ensureInitialized();
  flights.start();
}

/// Has [flights] follow [trip]: a flight is on from when the cover sets off until it lands.
void followFlights(TripStage trip) {
  if (!flights.isOn || identical(_followed, trip)) return;
  _followed = trip;
  trip.trip.addListener(() {
    final on = trip.trip.value;
    if (on == null) return flights.end();
    final way = trip.p < 0.5 ? 'open' : 'back from';
    flights.begin(
      '${++_count} $way ${on.kind.name} "${on.workout.title}"',
      progress: () => trip.p,
    );
  });
}
