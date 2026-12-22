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
import 'package:playlift/src/state/phone.dart';
import 'package:playlift/src/state/player_controller.dart';
import 'package:playlift/src/state/playing.dart';
import 'package:playlift/src/state/workout_store.dart';
import 'package:provider/provider.dart';

import 'support/done_tests.dart';
import 'support/library_tests.dart';
import 'support/player_tests.dart';

/// Two exercises of one set each, so the workout's last set comes quickly.
const _short = Workout(
  id: 'short',
  title: 'Short day',
  cover: 0xFF3D7DFF,
  exercises: [
    Exercise(id: 'curl', name: 'Bicep curl', sets: 1, reps: 12),
    Exercise(id: 'dips', name: 'Dips', sets: 2, reps: 8),
  ],
);

/// No single tap (or lock of the phone) loses a set: ending asks, the last Done and a switch
/// mid-set can be undone, a rest carries over, and the phone stands in while the app is away.
void main() {
  late RecordedPhone phone;
  late RecordedFeel felt;
  late Feel feel;
  late HistoryStore history;
  late MemorySaver session;

  setUp(() {
    phone = RecordedPhone();
    felt = RecordedFeel();
    feel = Feel(out: felt, guided: true);
    history = HistoryStore();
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

  Future<void> open(WidgetTester tester, {bool short = false}) async {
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
    final store = WorkoutStore();
    if (short) store.put(_short);
    await tester.pumpWidget(
      PlayliftApp(
        clock: FrameClock(
          now: () =>
              tester.binding.clock.now().millisecondsSinceEpoch.toDouble(),
        ),
        reduced: true,
        open: short ? 'short' : 'arm',
        store: store,
        history: history,
        feel: feel,
        phone: phone,
        session: session,
      ),
    );
    await frames(tester, 1600);
  }

  Playing playing(WidgetTester tester) => Provider.of<Playing>(
    tester.element(find.byType(Navigator).first),
    listen: false,
  );
  PlayerController player(WidgetTester tester) => playing(tester).current!;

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

  group('End workout', () {
    testWidgets('asks, saying what is left, and can be put off', (
      tester,
    ) async {
      await open(tester);
      await tap(tester, 'log');
      await tap(tester, 'menu');
      await tap(tester, 'menu end');
      expect(find.textContaining('4 exercises left'), findsOneWidget);
      await tap(tester, 'keep going');
      expect(player(tester).finished, isFalse);
      await tap(tester, 'menu');
      await tap(tester, 'menu end');
      await tap(tester, 'end workout');
      expect(player(tester).finished, isTrue);
      expect(history.sessions, hasLength(1), reason: 'kept at once');
    });

    testWidgets('with nothing logged goes straight back, keeping nothing', (
      tester,
    ) async {
      await open(tester);
      await tap(tester, 'play');
      await tap(tester, 'menu');
      await tap(tester, 'menu end');
      expect(find.text('Discard'), findsOneWidget);
      await tap(tester, 'end workout', after: 1500);
      expect(playing(tester).current, isNull);
      expect(history.sessions, isEmpty);
      expect(session.written, '');
      expect(key('cover flow').hitTestable(), findsOneWidget);
      expect(key('mini player'), findsNothing);
    });
  });

  group('The last Done', () {
    Future<void> finish(WidgetTester tester) async {
      await open(tester, short: true);
      final p = player(tester);
      p
        ..log()
        ..send(const Picked('dips'))
        ..send(RestOver(p.now()))
        ..log()
        ..send(RestOver(p.now()));
      await frames(tester, 3000);
      expect(p.lastSet, isTrue);
      // Reached from the Library, as on a phone, so it goes back to its shelf.
      await tap(tester, 'back', after: 1500);
      await tap(tester, 'mini player', after: 1500);
      await tap(tester, 'done', after: 2500);
      expect(p.finished, isTrue);
    }

    testWidgets('can be undone: the set plays on, and nothing is kept', (
      tester,
    ) async {
      await finish(tester);
      expect(history.sessions, isEmpty);
      expect(
        session.written,
        contains('"phase":"working"'),
        reason: 'should the app stop now, the last set is still there',
      );
      await tap(tester, 'undo end', after: 1200);
      final p = player(tester);
      expect(p.session.phase, Phase.working);
      expect(p.setMs, greaterThan(6000), reason: 'from its start');
      expect(key('done back'), findsNothing);
      await frames(tester, 8000);
      expect(history.sessions, isEmpty);
      // Done again, and this time it stays.
      await tap(tester, 'done', after: 7000);
      expect(history.sessions, hasLength(1));
      expect(history.sessions.first.exercises.last.logged, [8, 8]);
    });

    testWidgets('is kept once Undo has gone', (tester) async {
      await finish(tester);
      await frames(tester, 4500);
      expect(history.sessions, hasLength(1));
      expect(session.written, '');
      expect(key('undo end').hitTestable(), findsNothing);
      await tap(tester, 'done back', after: 1500);
      expect(history.sessions, hasLength(1));
    });

    testWidgets('is kept on Back to Library, which keeps its order', (
      tester,
    ) async {
      await finish(tester);
      final store = Provider.of<WorkoutStore>(
        tester.element(find.byType(Navigator).first),
        listen: false,
      );
      final order = [...store.order];
      await tap(tester, 'done back', after: 2000);
      expect(history.sessions, hasLength(1));
      expect(history.shelf, hasLength(1));
      expect(store.order, order);
      expect(playing(tester).current, isNull);
    });

    testWidgets('is kept as the phone is locked', (tester) async {
      await finish(tester);
      go(tester, away);
      expect(history.sessions, hasLength(1));
      expect(phone.notice, isNull, reason: 'no workout is in progress');
      go(tester, back);
    });
  });

  group('Another exercise', () {
    testWidgets('picked mid-set can be undone, the set running on', (
      tester,
    ) async {
      await open(tester);
      await tap(tester, 'play', after: 3000);
      await tap(tester, 'up next', after: 1000);
      await tap(tester, 'queue card hammer', after: 1200);
      expect(player(tester).session.playing, 'hammer');
      expect(find.text('Switched to Hammer curl'), findsOneWidget);
      await tap(tester, 'undo switch', after: 1000);
      final p = player(tester);
      expect(p.session.playing, 'curl');
      expect(p.session.phase, Phase.working);
      expect(p.setMs, greaterThan(6000));
      expect(p.switchedTo, isNull);
    });

    testWidgets('its Undo goes by itself, and with the next tap', (
      tester,
    ) async {
      await open(tester);
      await tap(tester, 'play');
      final p = player(tester)..send(const Picked('hammer'));
      await frames(tester, 5200);
      expect(p.switchedTo, isNull);
      await tap(tester, 'play');
      p.send(const Picked('curl'));
      await frames(tester, 300);
      expect(p.switchedTo, 'Bicep curl');
      await tap(tester, 'play');
      expect(p.switchedTo, isNull);
    });

    testWidgets('picked during a rest: the rest runs on over it', (
      tester,
    ) async {
      await open(tester);
      await tap(tester, 'log', after: 5000);
      await tap(tester, 'up next', after: 1000);
      await tap(tester, 'queue card hammer', after: 1200);
      final p = player(tester);
      expect(p.session.phase, Phase.resting);
      expect(p.restLeftMs, inInclusiveRange(20000, 24000));
      expect(p.stage!.restLeft, closeTo(p.restLeftMs! / 30000, 0.02));
      expect(p.switchedTo, isNull, reason: 'no set was lost');
      await frames(tester, 24000);
      expect(p.session.playing, 'hammer');
      expect(p.session.phase, Phase.ready);
    });
  });

  group('Later', () {
    testWidgets('by swiping the plate, with Undo', (tester) async {
      await open(tester);
      await tester.timedDrag(
        key('swipe later'),
        const Offset(-140, 0),
        const Duration(milliseconds: 260),
      );
      await frames(tester, 1000);
      final p = player(tester);
      expect(p.session.playing, 'hammer');
      expect(p.session.queue.last, 'curl');
      await tap(tester, 'undo switch', after: 1000);
      expect(p.session.playing, 'curl');
      expect(p.session.queue.first, 'curl');
    });

    testWidgets('a short swipe springs back', (tester) async {
      await open(tester);
      await tester.timedDrag(
        key('swipe later'),
        const Offset(50, 0),
        const Duration(milliseconds: 400),
      );
      await frames(tester, 1000);
      expect(player(tester).session.playing, 'curl');
    });

    testWidgets('by swiping its queue row', (tester) async {
      await open(tester);
      await tap(tester, 'up next', after: 1000);
      await tester.timedDrag(
        key('queue card curl'),
        const Offset(140, 0),
        const Duration(milliseconds: 260),
      );
      await frames(tester, 1000);
      expect(player(tester).session.playing, 'hammer');
      expect(player(tester).session.queue.last, 'curl');
    });
  });

  group('Autoplay', () {
    testWidgets('the menu shows each switch as it is, right after a tap', (
      tester,
    ) async {
      await open(tester);
      for (final (item, name) in [
        ('menu autoplay', 'Autoplay next set'),
        ('menu sound', 'Click sound'),
      ]) {
        await tap(tester, 'menu');
        expect(find.text('$name: On'), findsOneWidget);
        await tap(tester, item);
        await tap(tester, 'menu');
        expect(find.text('$name: Off'), findsOneWidget);
        await tap(tester, item);
        await tap(tester, 'menu');
        expect(find.text('$name: On'), findsOneWidget);
        await tap(tester, item);
      }
    });

    testWidgets('off: a rest ends with a buzz, and waits on Play', (
      tester,
    ) async {
      await open(tester);
      await tap(tester, 'menu');
      await tap(tester, 'menu autoplay');
      expect(feel.autoplay, isFalse);
      await tap(tester, 'log');
      felt.heard.clear();
      await frames(tester, 31000);
      expect(player(tester).session.phase, Phase.ready);
      expect(felt.heard, [
        for (var i = 0; i < 3; i++) ...['buzz countdown', 'tick'],
        'buzz restOver',
      ]);
    });

    testWidgets('on: three ticks, then the next set plays', (tester) async {
      await open(tester);
      await tap(tester, 'log');
      felt.heard.clear();
      await frames(tester, 31000);
      expect(player(tester).session.phase, Phase.working);
      expect(felt.heard.where((h) => h == 'tick'), hasLength(3));
      expect(felt.heard.last, 'click up');
    });
  });

  group('The phone', () {
    testWidgets('keeps the screen on for a set or a rest on Now playing', (
      tester,
    ) async {
      await open(tester);
      expect(phone.awake, isFalse);
      await tap(tester, 'play');
      expect(phone.awake, isTrue);
      await tap(tester, 'done');
      expect(phone.awake, isTrue);
      await tap(tester, 'back', after: 1500);
      expect(phone.awake, isFalse);
      await tap(tester, 'mini player', after: 1500);
      expect(phone.awake, isTrue);
    });

    testWidgets('is asked about notifications once, at the first rest', (
      tester,
    ) async {
      await open(tester);
      await tap(tester, 'play');
      expect(phone.asked, 0);
      await tap(tester, 'done');
      expect(phone.asked, 1);
      await tap(tester, 'undo');
      await tap(tester, 'done');
      expect(phone.asked, 1);
    });

    testWidgets('stands in while it is locked, and stops when it is back', (
      tester,
    ) async {
      await open(tester);
      go(tester, away);
      expect(phone.notice, isNull, reason: 'not begun yet');
      go(tester, back);
      await tap(tester, 'play');
      final p = player(tester);
      go(tester, away);
      expect(phone.notice!.title, 'Arm day · Bicep curl');
      expect(phone.notice!.text, 'Set 1 of 3');
      expect(phone.notice!.since, p.session.startedAt);
      expect(phone.notice!.restEnds, isNull);
      go(tester, back);
      expect(phone.notice, isNull);

      await tap(tester, 'done', after: 1000);
      go(tester, away);
      final notice = phone.notice!;
      expect(notice.text, 'Rest, then set 2 of 3');
      expect(notice.next, 'Bicep curl, set 2 of 3');
      expect(notice.since, isNull);
      expect(notice.restEnds! - p.now(), inInclusiveRange(28000, 29500));
      go(tester, back);
      expect(phone.notice, isNull);
    });

    testWidgets('names the next exercise after a last set', (tester) async {
      await open(tester, short: true);
      await tap(tester, 'log');
      go(tester, away);
      expect(phone.notice!.text, 'Rest, then Dips');
      expect(phone.notice!.next, 'Dips');
      go(tester, back);
    });
  });

  // Swiping the plate aside, the bar with Undo, and Done undone and done again: nothing jumps.
  for (final look in looks) {
    testWidgets('nothing lost, in ${look.name}', (tester) async {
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
        size: phones[1].size,
        padding: EdgeInsets.only(top: phones[1].top, bottom: phones[1].bottom),
        allowOverlap: {
          ...libraryOverlap,
          ...playOverlap,
          ...tripOverlap,
          ...doneOverlap,
        },
        sheet: sheetPath('no_set_lost_${look.name.toLowerCase()}'),
      );
      expect(report.errors, isEmpty, reason: '$report');
      expect(report.clean, isTrue, reason: '$report');
    });
  }
}

final _walk = SceneScript.parse('''{"steps": [
  {"wait": 1600},
  {"tap": {"key": "play"}},
  {"wait": 1500},
  {"drag": {"key": "swipe later"}, "by": [-60, 0], "ms": 300},
  {"wait": 600},
  {"drag": {"key": "swipe later"}, "by": [150, 0], "ms": 300},
  {"wait": 200},
  {"frame": "swiped aside"},
  {"wait": 1000},
  {"frame": "switched, with undo"},
  {"tap": {"key": "undo switch"}},
  {"wait": 1200},
  {"frame": "switched back"},
  {"tap": {"key": "done"}},
  {"wait": 1000},
  $skipRest,
  {"wait": 1500},
  {"tap": {"key": "log"}},
  {"wait": 1000},
  $skipRest,
  {"wait": 1500},
  {"tap": {"key": "done"}},
  {"wait": 2500},
  {"frame": "done, with undo"},
  {"tap": {"key": "undo end"}},
  {"wait": 150},
  {"frame": "done sinking away"},
  {"wait": 1200},
  {"frame": "last set plays on"},
  {"tap": {"key": "done"}},
  {"wait": 8000},
  {"frame": "done and kept"},
  {"tap": {"key": "done back"}},
  {"wait": 2500},
  {"frame": "in its own place"}
]}''');
