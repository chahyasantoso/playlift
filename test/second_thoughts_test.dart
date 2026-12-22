import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart' show FrameClock;
import 'package:gerak_flutter/testing.dart'
    show SceneScript, checkScene, loadSdkFonts;
import 'package:material_ui/material_ui.dart';
import 'package:playlift/app.dart';
import 'package:playlift/src/domain/session.dart';
import 'package:playlift/src/domain/workout.dart';
import 'package:playlift/src/look/looks.dart';
import 'package:playlift/src/state/feel.dart';
import 'package:playlift/src/state/history_store.dart';
import 'package:playlift/src/state/player_controller.dart';
import 'package:playlift/src/state/playing.dart';
import 'package:playlift/src/state/workout_store.dart';
import 'package:provider/provider.dart';

import 'support/done_tests.dart';
import 'support/history_tests.dart';
import 'support/library_tests.dart';
import 'support/player_tests.dart';

/// Two exercises of one set each, so the workout is over quickly.
const _short = Workout(
  id: 'short',
  title: 'Short day',
  cover: 0xFF3D7DFF,
  exercises: [
    Exercise(id: 'curl', name: 'Bicep curl', sets: 1, reps: 12),
    Exercise(id: 'dips', name: 'Dips', sets: 1, reps: 8),
  ],
);

/// Second thoughts: a logged set put right, one more set, what to keep of it, and a set left
/// running.
void main() {
  late HistoryStore history;
  late WorkoutStore store;

  setUp(() {
    history = HistoryStore();
    store = WorkoutStore()..put(_short);
  });

  Finder key(String key) => find.byKey(ValueKey<String>(key));

  Future<void> frames(WidgetTester tester, int ms) async {
    for (var t = 0; t < ms; t += 50) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> tap(WidgetTester tester, String on, {int after = 800}) async {
    await tester.tap(key(on));
    await frames(tester, after);
  }

  Future<void> start(WidgetTester tester, {String? open = 'short'}) async {
    await loadAppFonts(tester);
    await loadSdkFonts(tester);
    tester.view
      ..physicalSize = phones[1].size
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
        open: open,
        store: store,
        history: history,
        feel: Feel(guided: true),
      ),
    );
    await frames(tester, 1600);
  }

  PlayerController player(WidgetTester tester) => Provider.of<Playing>(
    tester.element(find.byType(Navigator).first),
    listen: false,
  ).current!;

  void leaveAndReturn(WidgetTester tester) => const [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ].forEach(tester.binding.handleAppLifecycleStateChanged);

  testWidgets('a logged set is put right from its dots', (tester) async {
    await start(tester, open: 'arm');
    await tap(tester, 'fix sets');
    expect(key('fix save'), findsNothing, reason: 'nothing logged yet');
    await tap(tester, 'log');
    await tap(tester, 'fix sets');
    expect(find.text('Set 1'), findsOneWidget);
    expect(find.text('Set 2'), findsNothing);
    await tap(tester, 'fix 0 -');
    await tap(tester, 'fix 0 -');
    await tap(tester, 'fix cancel');
    expect(player(tester).session.progressOf('curl').logged, [12]);
    await tap(tester, 'fix sets');
    await tap(tester, 'fix 0 -');
    await tap(tester, 'fix save');
    final p = player(tester);
    expect(p.session.progressOf('curl').logged, [11]);
    expect(p.session.phase, Phase.resting, reason: 'the rest runs on');
  });

  testWidgets('a past set is put right from its details', (tester) async {
    history = seededHistory();
    await start(tester, open: null);
    await tap(tester, 'recent 3', after: 1200);
    await tap(tester, 'fix past dips');
    await tap(tester, 'fix 2 +');
    await tap(tester, 'fix save');
    expect(history.session(3)!.exercises.last.logged, [8, 8, 8]);
    expect(find.textContaining('min · 9 sets · 91 reps'), findsOneWidget);
  });

  testWidgets('one more set, from the queue, and taken back', (tester) async {
    await start(tester);
    await tap(tester, 'log', after: 1000);
    player(tester).send(RestOver(player(tester).now()));
    await frames(tester, 1000);
    await tap(tester, 'up next', after: 1000);
    await tap(tester, 'add set curl', after: 1000);
    final p = player(tester);
    expect(p.session.isDone('curl'), isFalse);
    expect(find.text('1 of 2 sets'), findsOneWidget);
    await tap(tester, 'drop set curl', after: 1000);
    expect(p.session.isDone('curl'), isTrue);
    // The one playing can have one too, so the workout's last exercise can.
    await tap(tester, 'add set dips', after: 1000);
    expect(p.session.exercise('dips').sets, 2);
  });

  group('on Done', () {
    Future<PlayerController> finish(
      WidgetTester tester, {
      bool extra = false,
    }) async {
      await start(tester);
      final p = player(tester);
      p.log();
      if (extra) {
        p
          ..send(const SetAdded('curl'))
          ..send(RestOver(p.now()))
          ..done();
      }
      p
        ..send(RestOver(p.now()))
        ..log();
      await frames(tester, 2500);
      expect(p.finished, isTrue);
      return p;
    }

    testWidgets('an extra set is offered once, and Keep adds it', (
      tester,
    ) async {
      final p = await finish(tester, extra: true);
      expect(find.text('Keep the extra set in Short day?'), findsOneWidget);
      expect(store.workout('short').exercises.first.sets, 1);
      await tap(tester, 'keep extras');
      expect(store.workout('short').exercises.first.sets, 2);
      expect(store.workout('short').exercises.last.sets, 1);
      expect(find.text('Saved in Short day'), findsOneWidget);
      p.keepExtras();
      expect(store.workout('short').exercises.first.sets, 2, reason: 'once');
    });

    testWidgets('kept, the Library shows it as its cover comes home', (
      tester,
    ) async {
      await start(tester, open: null);
      // On the cover and under it.
      expect(find.text('2 EXERCISES · 2 SETS'), findsNWidgets(2));
      await tap(tester, 'cover flow', after: 1500);
      final p = player(tester)
        ..log()
        ..send(const SetAdded('curl'));
      p
        ..send(RestOver(p.now()))
        ..done()
        ..send(RestOver(p.now()))
        ..log();
      await frames(tester, 2500);
      await tap(tester, 'keep extras');
      await tap(tester, 'done back', after: 2000);
      expect(find.text('2 EXERCISES · 3 SETS'), findsNWidgets(2));
      expect(history.shelf.single.sets, 3);
    });

    testWidgets('left alone, the workout stays as it was', (tester) async {
      await finish(tester, extra: true);
      await tap(tester, 'done back', after: 1500);
      expect(store.workout('short').exercises.first.sets, 1);
      expect(history.sessions.first.exercises.first.logged, [12, 12]);
    });

    testWidgets('with no extra set nothing is asked', (tester) async {
      await finish(tester);
      expect(key('extra sets'), findsNothing);
    });

    testWidgets('See details opens it, and a set put right shows on Done', (
      tester,
    ) async {
      final p = await finish(tester);
      expect(history.sessions, isEmpty);
      await tap(tester, 'done details', after: 1200);
      expect(history.sessions, hasLength(1), reason: 'kept as it opens');
      expect(p.canUndoEnd, isFalse);
      expect(find.textContaining('2 sets · 20 reps'), findsOneWidget);
      await tap(tester, 'fix past curl');
      await tap(tester, 'fix 0 +');
      await tap(tester, 'fix save');
      expect(find.textContaining('2 sets · 21 reps'), findsOneWidget);
      await tap(tester, 'recent close', after: 1200);
      await tap(tester, 'done back', after: 1500);
      expect(history.sessions, hasLength(1));
      expect(history.sessions.single.reps, 21);
    });
  });

  testWidgets('− and + say by how much during a rest', (tester) async {
    await start(tester, open: 'arm');
    expect(find.text('REPS'), findsNWidgets(2));
    await tap(tester, 'log');
    expect(find.text('−10s'), findsOneWidget);
    expect(find.text('+10s'), findsOneWidget);
  });

  group('the Library menu', () {
    testWidgets('edits and deletes the workout at the front', (tester) async {
      await start(tester, open: null);
      await tap(tester, 'menu');
      expect(find.text('Edit Short day'), findsOneWidget);
      await tap(tester, 'menu delete', after: 1200);
      expect(store.isRemoved('short'), isTrue);
      expect(find.text('Deleted Short day'), findsOneWidget);
      await tap(tester, 'undo delete', after: 1200);
      expect(store.isRemoved('short'), isFalse);
      await tap(tester, 'menu');
      await tap(tester, 'menu edit', after: 1500);
      expect(key('save workout'), findsOneWidget);
    });

    testWidgets('waits to delete the workout in progress', (tester) async {
      await start(tester);
      await tap(tester, 'log');
      await tap(tester, 'back', after: 1500);
      await tap(tester, 'menu');
      expect(find.text('Short day is playing now'), findsOneWidget);
      await tap(tester, 'menu delete');
      expect(store.isRemoved('short'), isFalse);
    });
  });

  group('Still on set 1?', () {
    Future<PlayerController> away(WidgetTester tester, Duration time) async {
      await start(tester, open: 'arm');
      await tap(tester, 'play');
      await tester.pump(time);
      leaveAndReturn(tester);
      await frames(tester, 800);
      return player(tester);
    }

    testWidgets('is not asked after a short while', (tester) async {
      await away(tester, const Duration(minutes: 4));
      expect(key('set going'), findsNothing);
    });

    testWidgets('is asked once: still going', (tester) async {
      final p = await away(tester, const Duration(minutes: 42));
      expect(find.text('Still on set 1?'), findsOneWidget);
      expect(
        find.text('Bicep curl has been going for 42 minutes.'),
        findsOneWidget,
      );
      await tap(tester, 'set going');
      expect(p.session.phase, Phase.working);
      leaveAndReturn(tester);
      await frames(tester, 800);
      expect(key('set going'), findsNothing);
    });

    testWidgets('done: logged with no time', (tester) async {
      final p = await away(tester, const Duration(minutes: 42));
      await tap(tester, 'set done');
      expect(p.session.progressOf('curl'), const Progress([12], [null]));
      expect(p.session.phase, Phase.resting);
    });

    testWidgets('not started: waits on Play again', (tester) async {
      final p = await away(tester, const Duration(minutes: 42));
      await tap(tester, 'set not started');
      expect(p.session.phase, Phase.ready);
      expect(p.session.progressOf('curl').sets, 0);
    });

    testWidgets('is asked as Now playing opens on it, too', (tester) async {
      await start(tester, open: 'arm');
      await tap(tester, 'play');
      await tap(tester, 'back', after: 1500);
      await tester.pump(const Duration(minutes: 12));
      expect(key('set going'), findsNothing);
      await tap(tester, 'mini player', after: 2000);
      expect(key('set going'), findsOneWidget);
    });
  });

  // Each new part comes and goes on every phone, in both looks: nothing jumps, overlaps or runs off.
  for (final look in looks) {
    for (final phone in phones) {
      testWidgets('second thoughts, in ${look.name} on ${phone.name}', (
        tester,
      ) async {
        await loadAppFonts(tester);
        final report = await checkScene(
          tester,
          () => PlayliftApp(
            look: look,
            reduced: false,
            open: 'short',
            store: WorkoutStore()..put(_short),
          ),
          _walk,
          size: phone.size,
          padding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
          allowOverlap: {
            ...libraryOverlap,
            ...playOverlap,
            ...tripOverlap,
            ...doneOverlap,
            ...recentOverlap,
          },
          sheet: sheetPath(
            'second_thoughts_${look.name.toLowerCase()}_${phone.name}',
          ),
        );
        expect(report.errors, isEmpty, reason: '$report');
        expect(report.clean, isTrue, reason: '$report');
      });
    }
  }
}

final _walk = SceneScript.parse('''{"steps": [
  {"wait": 1600},
  {"tap": {"key": "log"}},
  {"wait": 1000},
  {"frame": "rest, with units"},
  {"tap": {"key": "fix sets"}},
  {"wait": 600},
  {"tap": {"key": "fix 0 -"}},
  {"wait": 600},
  {"frame": "a set put right"},
  {"tap": {"key": "fix save"}},
  {"wait": 600},
  {"tap": {"key": "up next"}},
  {"wait": 1000},
  {"tap": {"key": "add set curl"}},
  {"wait": 900},
  {"frame": "one more set"},
  {"tap": {"key": "queue close"}},
  {"wait": 800},
  $skipRest,
  {"wait": 1500},
  {"tap": {"key": "done"}},
  {"wait": 1000},
  $skipRest,
  {"wait": 1800},
  {"tap": {"key": "log"}},
  {"wait": 3500},
  {"frame": "keep the extra set?"},
  {"tap": {"key": "keep extras"}},
  {"wait": 500},
  {"frame": "kept"},
  {"tap": {"key": "done details"}},
  {"wait": 1500},
  {"frame": "details over Done"},
  {"tap": {"key": "recent close"}},
  {"wait": 900},
  {"tap": {"key": "done back"}},
  {"wait": 2500},
  {"tap": {"key": "menu"}},
  {"wait": 600},
  {"frame": "library menu"}
]}''');
