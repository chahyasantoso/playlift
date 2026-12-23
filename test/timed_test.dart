import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart' show FrameClock;
import 'package:gerak_flutter/testing.dart'
    show SceneScript, checkScene, loadSdkFonts;
import 'package:material_ui/material_ui.dart';
import 'package:playlift/app.dart';
import 'package:playlift/src/domain/history.dart';
import 'package:playlift/src/domain/session.dart';
import 'package:playlift/src/domain/workout.dart';
import 'package:playlift/src/look/looks.dart';
import 'package:playlift/src/state/feel.dart';
import 'package:playlift/src/state/history_store.dart';
import 'package:playlift/src/state/phone.dart';
import 'package:playlift/src/state/player_controller.dart';
import 'package:playlift/src/state/playing.dart';
import 'package:playlift/src/state/workout_store.dart';
import 'package:provider/provider.dart';

import 'support/done_tests.dart';
import 'support/editor_tests.dart';
import 'support/history_tests.dart';
import 'support/library_tests.dart';
import 'support/player_tests.dart';

/// Holds short enough to walk through, the last one ending the workout.
const _core = Workout(
  id: 'holds',
  title: 'Core',
  cover: 0xFF7CF05A,
  exercises: [
    Exercise.timed(
      id: 'plank',
      name: 'Plank hold',
      sets: 2,
      seconds: 45,
      restSeconds: 20,
    ),
    Exercise(id: 'crunch', name: 'Cable crunch', sets: 1, reps: 15),
    Exercise.timed(id: 'side', name: 'Side plank', sets: 1, seconds: 10),
  ],
);

/// Only holds, the last of them soon over.
const _one = Workout(
  id: 'one',
  title: 'One hold',
  cover: 0xFF7CF05A,
  exercises: [
    Exercise.timed(id: 'plank', name: 'Plank hold', sets: 1, seconds: 10),
  ],
);

/// A workout with holds: Play counts down to get in place, the hold counts itself down and is logged
/// at zero, and it goes on with the app out of sight.
void main() {
  late RecordedPhone phone;
  late RecordedFeel felt;
  late HistoryStore history;
  late WorkoutStore store;
  late MemorySaver session;

  // How long the phone has slept: the time of day goes on, and no other clock does.
  late int slept;

  setUp(() {
    slept = 0;
    phone = RecordedPhone();
    felt = RecordedFeel();
    history = HistoryStore(bests: const {'plank': Best(1, 40000)});
    store = WorkoutStore()
      ..put(_core)
      ..put(_one);
    session = MemorySaver();
  });

  Future<void> frames(WidgetTester tester, int ms) async {
    for (var t = 0; t < ms; t += 50) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Finder key(String key) => find.byKey(ValueKey<String>(key));

  Future<void> tap(WidgetTester tester, String on, {int after = 600}) async {
    await tester.tap(key(on));
    await frames(tester, after);
  }

  Future<void> open(WidgetTester tester, {String workout = 'holds'}) async {
    await loadAppFonts(tester);
    await loadSdkFonts(tester);
    tester.view
      ..physicalSize = phones[0].size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );
    await tester.pumpWidget(
      PlayliftApp(
        clock: FrameClock(
          now: () =>
              tester.binding.clock.now().millisecondsSinceEpoch.toDouble(),
        ),
        reduced: true,
        open: workout,
        store: store,
        history: history,
        feel: Feel(out: felt, guided: true),
        phone: phone,
        session: session,
        now: () => tester.binding.clock.now().millisecondsSinceEpoch + slept,
      ),
    );
    await frames(tester, 1600);
  }

  PlayerController player(WidgetTester tester) => Provider.of<Playing>(
    tester.element(find.byType(Navigator).first),
    listen: false,
  ).current!;

  void go(WidgetTester tester, List<AppLifecycleState> states) =>
      states.forEach(tester.binding.handleAppLifecycleStateChanged);
  const away = [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ];
  const back = [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ];

  testWidgets('counts down, logs itself, rests, and the next hold plays', (
    tester,
  ) async {
    await open(tester);
    final p = player(tester);
    expect(find.text('Log 0:45'.toUpperCase()), findsOneWidget);
    expect(find.textContaining('BEST'), findsNothing, reason: 'that was a rep');

    await tap(tester, 'play');
    expect(p.gettingReady, isTrue);
    expect(find.text('GET READY'), findsOneWidget);
    expect(find.text('TAP TO START'), findsOneWidget);
    expect(key('start'), findsOneWidget);
    expect(felt.heard, ['buzz ready']);
    await frames(tester, 4600);
    expect(p.gettingReady, isFalse);
    expect(felt.heard.where((h) => h == 'tick'), hasLength(3));
    expect(felt.heard.last, 'click up');
    expect(find.text('LEFT'), findsOneWidget);
    expect(find.text('45'), findsOneWidget);

    await frames(tester, 13000);
    expect(find.text('32'), findsOneWidget);
    await tap(tester, 'plus', after: 100);
    expect(p.session.goalFor('plank'), 50);
    expect(find.text('37'), findsOneWidget);
    felt.heard.clear();
    await frames(tester, 37200);
    expect(p.session.phase, Phase.resting);
    expect(p.session.progressOf('plank'), const Progress([50], [50000]));
    expect(
      felt.heard,
      containsAllInOrder(['tick', 'buzz timeUp', 'click down']),
    );
    expect(find.text(' HELD  ·  '), findsOneWidget);
    expect(find.textContaining('REPS'), findsNothing);

    await frames(tester, 20000);
    expect(p.session.phase, Phase.working, reason: 'it played by itself');
    expect(p.gettingReady, isFalse, reason: 'the rest was for that');
    await tap(tester, 'done');
    expect(p.session.progressOf('plank').logged.first, 50);
    expect(p.session.progressOf('plank').logged.last, lessThan(3));
  });

  testWidgets('a tap starts the hold at once, and Undo waits on Play', (
    tester,
  ) async {
    await open(tester);
    final p = player(tester);
    await tap(tester, 'play');
    await tap(tester, 'start');
    expect(p.gettingReady, isFalse);
    expect(p.setMs, inInclusiveRange(500, 700));
    await tap(tester, 'undo');
    expect(p.session.phase, Phase.ready);
    // The hold taken back never ends.
    await frames(tester, 52000);
    expect(p.session.phase, Phase.ready);
    expect(p.session.totals.sets, 0);
  });

  testWidgets('the last hold ends the workout, and sets its best', (
    tester,
  ) async {
    await open(tester, workout: 'one');
    final p = player(tester);
    await tap(tester, 'play');
    await frames(tester, 17000);
    expect(p.finished, isTrue);
    expect(find.text('HELD'), findsOneWidget);
    expect(find.text('REPS'), findsNothing);
    expect(p.beaten, isEmpty, reason: 'its best was a rep');
    await tap(tester, 'undo end');
    expect(p.session.phase, Phase.ready, reason: 'a hold starts over');
    await tap(tester, 'log', after: 9000);
    expect(history.bestOf('plank'), const Best.held(10));
    expect(history.sessions.single.held, 10);

    await tap(tester, 'done details');
    expect(find.textContaining('1 sets · 0:10 held'), findsOneWidget);
    await tap(tester, 'fix past plank');
    await tap(tester, 'fix 0 +');
    await tap(tester, 'fix save');
    expect(history.sessions.single.held, 15);
    expect(history.bestOf('plank'), const Best.held(15));
  });

  testWidgets('the first hold asks for leave to buzz, once', (tester) async {
    await open(tester);
    expect(phone.asked, 0);
    await tap(tester, 'play');
    expect(phone.asked, 1, reason: 'the phone may be locked before any rest');
    await tap(tester, 'start', after: 2000);
    await tap(tester, 'done', after: 1500);
    expect(player(tester).session.phase, Phase.resting);
    expect(phone.asked, 1);
  });

  testWidgets('the locked phone counts it down, and the rest has run since', (
    tester,
  ) async {
    await open(tester);
    final p = player(tester);
    await tap(tester, 'play');
    go(tester, away);
    final notice = phone.notice!;
    expect(notice.text, 'Set 1 of 2, 0:45');
    expect(notice.holdEnds, p.session.holdEnds);
    expect(notice.after, 'Rest, then set 2 of 2');
    expect(notice.restEnds, notice.holdEnds! + 20000);
    expect(notice.next, 'Plank hold, set 2 of 2');
    expect(notice.since, isNull);
    felt.heard.clear();
    await tester.pump(const Duration(seconds: 58));
    go(tester, back);
    await frames(tester, 300);
    expect(p.session.phase, Phase.resting);
    expect(p.session.progressOf('plank').logged, [45]);
    expect(p.restLeftMs, inInclusiveRange(10500, 12500));
    expect(felt.heard, isEmpty, reason: 'the notification buzzed');
  });

  group('The phone slept while it was locked', () {
    Future<void> sleep(WidgetTester tester, int ms) async {
      go(tester, away);
      await tester.pump(const Duration(seconds: 1));
      slept += ms - 1000;
      felt.heard.clear();
      go(tester, back);
      await frames(tester, 200);
    }

    double held(WidgetTester tester) =>
        player(tester).stage!.node('hold time').pose['ms']!;

    testWidgets('through part of a hold: it goes on from where it is', (
      tester,
    ) async {
      await open(tester);
      final p = player(tester);
      await tap(tester, 'play', after: 10000);
      expect(held(tester), closeTo(5000, 200));
      await sleep(tester, 20000);
      expect(held(tester), closeTo(p.setMs!, 100));
      expect(held(tester), closeTo(25200, 300));
      await frames(tester, 21000);
      expect(p.session.phase, Phase.resting);
      expect(p.session.progressOf('plank').logged, [45]);
    });

    testWidgets('through the time to get in place: the hold runs', (
      tester,
    ) async {
      await open(tester);
      final p = player(tester);
      await tap(tester, 'play', after: 1000);
      await sleep(tester, 10000);
      expect(p.gettingReady, isFalse);
      expect(held(tester), closeTo(6200, 300));
    });

    testWidgets('past the end of a hold: it is logged, and its rest has run', (
      tester,
    ) async {
      await open(tester);
      final p = player(tester);
      await tap(tester, 'play', after: 10000);
      await sleep(tester, 50000);
      expect(p.session.phase, Phase.resting);
      expect(p.session.progressOf('plank').logged, [45]);
      expect(p.restLeftMs, closeTo(9800, 300));
      expect(p.stage!.restLeft! * 20000, closeTo(p.restLeftMs!, 100));
      expect(felt.heard, isEmpty, reason: 'the notification buzzed');
    });

    testWidgets('through part of a rest, then past its end', (tester) async {
      await open(tester);
      final p = player(tester);
      await tap(tester, 'play', after: 10000);
      await tap(tester, 'done', after: 1000);
      expect(p.session.phase, Phase.resting);
      await sleep(tester, 9000);
      expect(p.stage!.restLeft! * 20000, closeTo(p.restLeftMs!, 100));
      expect(p.restLeftMs, closeTo(9800, 400));
      await sleep(tester, 30000);
      expect(p.session.phase, Phase.ready);
      expect(felt.heard, isEmpty);
    });

    testWidgets('through a set counted in reps: its clock has run on', (
      tester,
    ) async {
      await open(tester);
      final p = player(tester)..send(const Picked('crunch'));
      await frames(tester, 800);
      await tap(tester, 'play', after: 5000);
      await sleep(tester, 40000);
      expect(p.setMs, closeTo(45200, 300));
      expect(p.stage!.node('set time').pose['ms'], closeTo(p.setMs!, 100));
    });

    testWidgets('in the Library, past the end of a hold and its rest', (
      tester,
    ) async {
      await open(tester);
      final p = player(tester);
      await tap(tester, 'play', after: 6000);
      await tap(tester, 'back', after: 1500);
      await sleep(tester, 50000);
      expect(p.session.phase, Phase.resting);
      expect(p.session.progressOf('plank').logged, [45]);
      await sleep(tester, 30000);
      expect(p.session.phase, Phase.ready);
      expect(felt.heard, isEmpty);
    });
  });

  testWidgets('found after the rest too, the next hold waits on Play', (
    tester,
  ) async {
    await open(tester);
    final p = player(tester);
    await tap(tester, 'play');
    go(tester, away);
    await tester.pump(const Duration(minutes: 3));
    go(tester, back);
    await frames(tester, 400);
    expect(p.session.phase, Phase.ready);
    expect(p.session.progressOf('plank').logged, [45]);
    expect(key('set going'), findsNothing);
  });

  testWidgets('in the Library the mini player counts it down', (tester) async {
    await open(tester);
    final p = player(tester);
    await tap(tester, 'play');
    await tap(tester, 'back', after: 1500);
    String status() => tester.widget<Text>(key('mini status')).data!;
    expect(status(), 'SET 1 OF 2 · GET READY');
    await tap(tester, 'mini play', after: 2000);
    expect(status(), contains('LEFT'));
    await frames(tester, 44000);
    expect(p.session.phase, Phase.resting);
    expect(p.session.progressOf('plank').logged, [45]);
  });

  testWidgets(
    'away, a phone that keeps it running leaves the buzz to the notice',
    (tester) async {
      await open(tester);
      final p = player(tester);
      await tap(tester, 'play', after: 6000);
      await tap(tester, 'back', after: 1500);
      felt.heard.clear();
      go(tester, away);
      await tester.pump(const Duration(seconds: 45));
      expect(p.session.phase, Phase.resting);
      expect(p.session.progressOf('plank').logged, [45]);
      await tester.pump(const Duration(seconds: 30));
      expect(p.session.phase, Phase.ready);
      go(tester, back);
    await frames(tester, 400);
    expect(felt.heard, isEmpty);
    },
  );

  testWidgets('the hold that ends the workout waits for Now playing', (
    tester,
  ) async {
    await open(tester, workout: 'one');
    final p = player(tester);
    await tap(tester, 'play');
    await tap(tester, 'back', after: 1500);
    await frames(tester, 20000);
    expect(p.finished, isFalse);
    expect(felt.heard, contains('buzz timeUp'));
    expect(find.text('SET 1 OF 1 · 0:00 LEFT'), findsOneWidget);
    await tap(tester, 'mini done', after: 3500);
    expect(p.finished, isTrue);
    expect(p.session.progressOf('plank'), const Progress([10], [10000]));
    expect(p.workoutMs, lessThan(16000), reason: 'not the time it waited');
    expect(key('done back'), findsOneWidget);
  });

  testWidgets('one of your own is made in time, and stays so', (tester) async {
    await open(tester);
    await tap(tester, 'back', after: 1500);
    for (var i = 0; i < 3; i++) {
      await tester.drag(key('cover flow'), const Offset(-900, 0));
      await frames(tester, 900);
    }
    await tap(tester, 'cover flow', after: 1500);
    await tap(tester, 'add exercise', after: 1000);
    await tap(tester, 'new exercise');
    await tap(tester, 'count in time');
    expect(key('form time +'), findsOneWidget);
    await tap(tester, 'exercise idea Side plank', after: 1500);
    await tap(tester, 'form time +');
    await tap(tester, 'form keep', after: 1200);
    expect(store.own.single.seconds, 50);
    expect(find.textContaining('3 × 0:50'), findsOneWidget);

    await tap(tester, 'edit own1');
    expect(key('form time +'), findsOneWidget);
    expect(key('count in reps'), findsNothing);
    await tap(tester, 'form back');

    // Named like one on the list, it is counted as that one is.
    await tap(tester, 'new exercise');
    await tester.enterText(key('exercise name'), 'Bicep curl');
    await frames(tester, 800);
    await tap(tester, 'count in time');
    expect(key('form reps +'), findsOneWidget);
  });

  final walk = SceneScript.parse('''{"steps": [
    {"wait": 1600},
    {"frame": "waiting on play"},
    {"tap": {"key": "play"}},
    {"wait": 2300},
    {"frame": "get ready"},
    {"wait": 3000},
    {"frame": "just started"},
    {"wait": 12700},
    {"frame": "32 left"},
    {"tap": {"key": "plus"}},
    {"wait": 500},
    {"frame": "five more"},
    {"wait": 36600},
    {"frame": "logged itself"},
    {"wait": 1500},
    $skipRest,
    {"wait": 5000},
    {"frame": "next hold plays"},
    {"tap": {"key": "done"}},
    {"wait": 1500},
    {"frame": "stopped early"},
    $skipRest,
    {"wait": 2500},
    {"tap": {"key": "log"}},
    {"wait": 1500},
    {"frame": "reps too"},
    {"tap": {"key": "up next"}},
    {"wait": 1200},
    {"frame": "queue"},
    {"tap": {"key": "queue close"}},
    {"wait": 1200},
    $skipRest,
    {"wait": 2500},
    {"tap": {"key": "play"}},
    {"wait": 1200},
    {"tap": {"key": "start"}},
    {"wait": 9300},
    {"frame": "nearly"},
    {"wait": 1000},
    {"frame": "over"},
    {"wait": 5500},
    {"frame": "done"},
    {"tap": {"key": "done details"}},
    {"wait": 1200},
    {"frame": "details"}
  ]}''');

  for (final (name, look, calm) in [
    for (final look in looks) (look.name.toLowerCase(), look, false),
    ('calm', looks.first, true),
  ]) {
    testWidgets('a workout with holds, $name', (tester) async {
      await loadAppFonts(tester);
      final report = await checkScene(
        tester,
        () => PlayliftApp(
          look: look,
          reduced: calm,
          open: 'holds',
          store: WorkoutStore()..put(_core),
          history: HistoryStore(bests: const {'plank': Best.held(40)}),
        ),
        walk,
        size: phones[1].size,
        padding: EdgeInsets.only(top: phones[1].top, bottom: phones[1].bottom),
        checkCost: !calm,
        allowResizedText: smallTexts,
        allowCostlyOpacity: pageFades,
        idle: runsOn,
        allowOverlap: {
          ...libraryOverlap,
          ...playOverlap,
          ...tripOverlap,
          ...doneOverlap,
          ...recentOverlap,
        },
        sheet: sheetPath('timed_$name'),
      );
      expect(report.errors, isEmpty, reason: '$report');
      expect(report.clean, isTrue, reason: '$report');
    });

    testWidgets('making one held for a time, $name', (tester) async {
      await loadAppFonts(tester);
      final report = await checkScene(
        tester,
        () => PlayliftApp(look: look, reduced: calm),
        timedWalk,
        size: phones[1].size,
        padding: EdgeInsets.only(top: phones[1].top, bottom: phones[1].bottom),
        checkCost: !calm,
        allowResizedText: smallTexts,
        allowCostlyOpacity: editorFades,
        idle: runsOn,
        allowOverlap: const {
          ...libraryOverlap,
          ...tripOverlap,
          ...editorOverlap,
          ...recentOverlap,
        },
        sheet: sheetPath('timed_form_$name'),
      );
      expect(report.errors, isEmpty, reason: '$report');
      expect(report.clean, isTrue, reason: '$report');
    });
  }
}
