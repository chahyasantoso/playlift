import 'package:playlift/src/domain/history.dart';
import 'package:playlift/src/state/history_store.dart';

/// The time the scene tests run at: Thursday 17 December 2026, 8 in the morning.
DateTime testNow() => DateTime(2026, 12, 17, 8);

/// A history of three past sessions (yesterday, three days ago and a week ago), with a Back squat
/// best of 5 reps that the Done walk's sets of 6 beat.
HistoryStore seededHistory() => HistoryStore(
  now: testNow,
  sessions: [
    _session(3, 'arm', 'Arm day', 0xFFFF5A1F, DateTime(2026, 12, 16, 18), 41, [
      ('curl', 'Bicep curl', [12, 12, 10]),
      ('hammer', 'Hammer curl', [12, 11, 10]),
      ('dips', 'Dips', [8, 8, 7]),
    ]),
    _session(2, 'leg', 'Leg day', 0xFFFFB21F, DateTime(2026, 12, 14, 7), 52, [
      ('squat', 'Back squat', [5, 5, 5, 4]),
      ('lunge', 'Walking lunge', [12, 12, 12]),
    ]),
    _session(1, 'push', 'Push', 0xFFE8E2D6, DateTime(2026, 12, 10, 19), 38, [
      ('bench', 'Bench press', [8, 8, 6]),
    ]),
  ],
  bests: const {
    'curl': Best(12, 38000),
    'hammer': Best(12, 40000),
    'dips': Best(8, 30000),
    'squat': Best(5, 42000),
    'lunge': Best(12, 61000),
    'bench': Best(8, 35000),
  },
);

PastSession _session(
  int serial,
  String workout,
  String title,
  int cover,
  DateTime at,
  int minutes,
  List<(String, String, List<int>)> exercises,
) => PastSession(
  serial: serial,
  workoutId: workout,
  title: title,
  cover: cover,
  finishedAt: at,
  ms: minutes * 60000,
  exercises: [
    for (final (id, name, logged) in exercises)
      PastExercise(
        id: id,
        name: name,
        logged: logged,
        times: [
          for (var i = 0; i < logged.length; i++)
            30000 + i * 4000 + id.length * 1000,
        ],
      ),
  ],
);

/// What may rest over the Library's text while a past session's details are up.
const recentOverlap = {
  'recent behind',
  'recent row 0',
  'recent row 1',
  'recent row 2',
  'recent row 3',
  'recent row 4',
  'recent row 5',
  'recent row 6',
  'recent row 7',
  'recent row 8',
  'recent row 0 in',
  'recent row 1 in',
  'recent row 2 in',
  'recent row 3 in',
  'recent row 4 in',
  'recent row 5 in',
  'recent row 6 in',
  'recent row 7 in',
  'recent row 8 in',
};
