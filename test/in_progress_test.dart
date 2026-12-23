import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart' show FrameClock;
import 'package:gerak_flutter/testing.dart'
    show SceneScript, checkScene, loadSdkFonts;
import 'package:playlift/src/look/looks.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playlift/app.dart';
import 'package:playlift/src/domain/session.dart';
import 'package:playlift/src/state/history_store.dart';
import 'package:playlift/src/state/playing.dart';
import 'package:playlift/src/state/workout_store.dart';
import 'package:provider/provider.dart';

import 'support/library_tests.dart';
import 'support/player_tests.dart';

/// A workout in progress outlives Now playing: back leaves it running in the Library's mini
/// player, it comes back where it was, another workout asks first, and it is still there after
/// the app starts again.
void main() {
  Future<void> frames(WidgetTester tester, int ms) async {
    for (var t = 0; t < ms; t += 50) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> tap(WidgetTester tester, String key, {int after = 600}) async {
    await tester.tap(find.byKey(ValueKey<String>(key)));
    await frames(tester, after);
  }

  /// The app on the test's own time, calm, on the regular phone.
  Future<void> open(
    WidgetTester tester, {
    String? workout = 'arm',
    WorkoutSaver? session,
    String? inProgress,
    HistoryStore? history,
  }) async {
    await loadAppFonts(tester);
    await loadSdkFonts(tester);
    final phone = phones[1];
    tester.view
      ..physicalSize = phone.size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final clock = FrameClock(
      now: () => tester.binding.clock.now().millisecondsSinceEpoch.toDouble(),
    );
    await tester.pumpWidget(
      PlayliftApp(
        clock: clock,
        reduced: true,
        open: workout,
        session: session,
        inProgress: inProgress,
        history: history,
      ),
    );
    await frames(tester, 1600);
  }

  /// Turns the drum one place along, and taps the cover now at the front.
  Future<void> otherCover(WidgetTester tester) async {
    final flow = find.byKey(const ValueKey<String>('cover flow'));
    await tester.timedDrag(
      flow,
      const Offset(-190, 0),
      const Duration(milliseconds: 320),
    );
    await frames(tester, 1500);
    await tester.tap(flow);
    await frames(tester, 600);
  }

  Playing playing(WidgetTester tester) => Provider.of<Playing>(
    tester.element(find.byType(Navigator).first),
    listen: false,
  );

  testWidgets('back leaves the workout running, and it comes back mid-set', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, 'play', after: 3000);
    await tap(tester, 'back', after: 1500);

    expect(find.byKey(const ValueKey<String>('mini player')), findsOneWidget);
    expect(find.textContaining(_text('Bicep curl')), findsWidgets);
    expect(playing(tester).live!.session.phase, Phase.working);

    await frames(tester, 2000);
    await tap(tester, 'mini player', after: 1500);
    final player = playing(tester).live!;
    expect(player.session.phase, Phase.working);
    expect(player.setMs, greaterThan(6000), reason: 'the set ran on meanwhile');
    expect(find.byKey(const ValueKey<String>('done')), findsOneWidget);
  });

  testWidgets('an exercise with a new name has it in the workout running', (
    tester,
  ) async {
    final saver = MemorySaver();
    await open(tester, session: saver);
    await tap(tester, 'play', after: 3000);
    await tap(tester, 'back', after: 1500);
    playing(tester).live!.rename('curl', 'Slow curl');
    await frames(tester, 500);

    expect(find.textContaining(_text('Slow curl')), findsWidgets);
    expect(playing(tester).live!.session.phase, Phase.working);
    expect(saver.written, contains('Slow curl'));
    expect(saver.written, isNot(contains('Bicep curl')));
  });

  testWidgets('one only opened, not begun, leaves nothing in progress', (
    tester,
  ) async {
    final saver = MemorySaver();
    await open(tester, session: saver);
    expect(playing(tester).live, isNull);
    await tap(tester, 'plus');
    expect(saver.written, '', reason: 'nothing to resume');
    await tap(tester, 'back', after: 1500);
    expect(playing(tester).current, isNull);
    expect(find.byKey(const ValueKey<String>('mini player')), findsNothing);

    // Another one opens with no question.
    await otherCover(tester);
    await frames(tester, 900);
    expect(find.textContaining(_text('is in progress')), findsNothing);
    expect(playing(tester).current!.session.workout.id, isNot('arm'));

    // From Play on it is in progress, until the Play is taken back.
    await tap(tester, 'play');
    expect(playing(tester).live, isNotNull);
    expect(saver.written, contains('"phase":"working"'));
    await tap(tester, 'undo');
    expect(playing(tester).live, isNull);
    await tap(tester, 'play');
    await tap(tester, 'back', after: 1500);
    expect(find.byKey(const ValueKey<String>('mini player')), findsOneWidget);
  });

  testWidgets('a rest that ends on the Library waits on Play', (tester) async {
    await open(tester);
    await tap(tester, 'play', after: 2000);
    await tap(tester, 'done', after: 800);
    expect(playing(tester).live!.session.phase, Phase.resting);
    await tap(tester, 'back', after: 1500);
    expect(find.textContaining(_text('Rest')), findsWidgets);

    await frames(tester, 31000);
    final player = playing(tester).live!;
    expect(player.session.phase, Phase.ready);
    expect(player.session.progressOf('curl').sets, 1);
    expect(find.textContaining(_text('Ready')), findsOneWidget);

    // The mini player's Play starts the next set without opening Now playing.
    await tap(tester, 'mini play', after: 1000);
    expect(player.session.phase, Phase.working);
    expect(find.byKey(const ValueKey<String>('mini done')), findsOneWidget);
  });

  testWidgets('another workout asks first: end it and start keeps its sets', (
    tester,
  ) async {
    final history = HistoryStore();
    await open(tester, history: history);
    await tap(tester, 'log', after: 800);
    await tap(tester, 'back', after: 1500);

    // Leg day comes to the front, and a tap opens it.
    await otherCover(tester);
    expect(find.textContaining(_text('is in progress')), findsOneWidget);

    await tap(tester, 'end and start', after: 1500);
    expect(history.sessions, hasLength(1));
    expect(history.sessions.first.exercises.first.logged, [12]);
    final player = playing(tester).current!;
    expect(player.session.workout.id, isNot('arm'));
    expect(player.session.phase, Phase.ready);
  });

  testWidgets('another workout asks first: resume opens the one in progress', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, 'play', after: 1000);
    await tap(tester, 'back', after: 1500);
    await otherCover(tester);
    await tap(tester, 'resume workout', after: 1500);
    final player = playing(tester).live!;
    expect(player.session.workout.id, 'arm');
    expect(player.session.phase, Phase.working);
    expect(find.byKey(const ValueKey<String>('done')), findsOneWidget);
  });

  testWidgets('the workout in progress is there after the app starts again', (
    tester,
  ) async {
    final saver = MemorySaver();
    await open(tester, session: saver);
    await tap(tester, 'log', after: 800);
    await tap(tester, 'plus', after: 400);
    final written = saver.written!;
    expect(written, contains('"phase":"resting"'));

    // A new run, as after the app was closed: it opens on the Library.
    await tester.pumpWidget(const SizedBox());
    await open(tester, workout: null, session: saver, inProgress: written);
    expect(find.byKey(const ValueKey<String>('mini player')), findsOneWidget);
    final player = playing(tester).live!;
    expect(player.session.progressOf('curl').sets, 1);
    expect(player.session.restFor('curl'), 40);
  });

  testWidgets('Done and back leave no workout in progress', (tester) async {
    final saver = MemorySaver();
    await open(tester, session: saver);
    await tap(tester, 'log', after: 800);
    await tap(tester, 'menu', after: 500);
    await tap(tester, 'menu end', after: 500);
    await tap(tester, 'end workout', after: 1500);
    await tap(tester, 'back', after: 1500);
    expect(playing(tester).current, isNull);
    expect(find.byKey(const ValueKey<String>('mini player')), findsNothing);
    expect(saver.written, '');
  });

  // The mini player grows in as Now playing flies home, and its Play and Done work from the
  // Library: the scene stays clean (nothing jumps) in both looks.
  for (final look in looks) {
    testWidgets('the mini player in ${look.name}', (tester) async {
      await loadAppFonts(tester);
      final phone = phones[1];
      final report = await checkScene(
        tester,
        () => PlayliftApp(look: look, reduced: false, open: 'arm'),
        _miniWalk,
        size: phone.size,
        padding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
        allowOverlap: {...libraryOverlap, ...playOverlap, ...tripOverlap},
        sheet: sheetPath('mini_player_${look.name.toLowerCase()}'),
      );
      expect(report.errors, isEmpty, reason: '$report');
      expect(report.clean, isTrue, reason: '$report');
    });
  }
}

/// Play, then back to the Library mid-set; Done from the mini player starts the rest; the
/// mini player opens Now playing again, mid-rest.
final _miniWalk = SceneScript.parse('''{"steps": [
  {"wait": 1600},
  {"tap": {"key": "play"}},
  {"wait": 2500},
  {"frame": "lifting"},
  {"tap": {"key": "back"}},
  {"wait": 400},
  {"frame": "flying home"},
  {"wait": 1600},
  {"frame": "mini player, set running"},
  {"tap": {"key": "mini done"}},
  {"wait": 1200},
  {"frame": "mini player, resting"},
  {"tap": {"key": "mini player"}},
  {"wait": 2000},
  {"frame": "back on Now playing, resting"}
]}''');

/// [text] in any letter case, as a look may write it in capitals.
RegExp _text(String text) => RegExp(RegExp.escape(text), caseSensitive: false);
