import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart' show FrameClock;
import 'package:gerak_flutter/testing.dart' show loadSdkFonts;
import 'package:material_ui/material_ui.dart';
import 'package:playlift/app.dart';
import 'package:playlift/src/look/looks.dart';
import 'package:playlift/src/state/workout_store.dart';

import 'support/player_tests.dart';

/// Making exercises of your own in Add's sheet, and changing and removing them, as a finger does
/// it: on the smallest phone, where anything that doesn't fit fails the test.
void main() {
  late WorkoutStore store;

  setUp(() => store = WorkoutStore());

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

  Future<void> type(WidgetTester tester, String field, String text) async {
    await tester.enterText(key(field), text);
    await frames(tester, 800);
  }

  /// Opens the app on a new workout called Glutes, with Add's sheet up.
  Future<void> start(WidgetTester tester, {int look = 0}) async {
    await loadAppFonts(tester);
    await loadSdkFonts(tester);
    tester.view
      ..physicalSize = phones[0].size
      ..devicePixelRatio = 1
      ..padding = FakeViewPadding(top: phones[0].top, bottom: phones[0].bottom);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      PlayliftApp(
        clock: FrameClock(
          now: () =>
              tester.binding.clock.now().millisecondsSinceEpoch.toDouble(),
        ),
        look: looks[look],
        reduced: true,
        store: store,
      ),
    );
    await frames(tester, 1600);
    for (var i = 0; i < 3; i++) {
      await tester.drag(key('cover flow'), const Offset(-900, 0));
      await frames(tester, 900);
    }
    await frames(tester, 1200);
    await tap(tester, 'cover flow', after: 1500);
    await type(tester, 'workout name', 'Glutes');
    await tap(tester, 'add exercise');
  }

  bool enabled(WidgetTester tester, String button) =>
      tester
          .widget<ButtonStyleButton>(
            find.descendant(
              of: key(button),
              matching: find.bySubtype<ButtonStyleButton>(),
              matchRoot: true,
            ),
          )
          .onPressed !=
      null;

  for (final look in [0, 1]) {
    testWidgets('one is made and saved, ${looks[look].name}', (tester) async {
      await start(tester, look: look);
      await tap(tester, 'new exercise');
      expect(enabled(tester, 'form keep'), isFalse);
      // As long a name as it takes, with the keyboard up.
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      await type(tester, 'exercise name', 'Single leg hip thrusts on a bench');
      await tap(tester, 'form sets +');
      await tap(tester, 'form rest +');
      tester.view.resetViewInsets();
      await frames(tester, 300);
      await tap(tester, 'form keep');

      final made = store.own.single;
      expect(made.name, 'Single leg hip thrusts o');
      expect((made.sets, made.reps), (4, 10));
      expect(key('edit own1'), findsOneWidget);
      await tap(tester, 'add bench');
      await tap(tester, 'add done');
      await tap(tester, 'save workout', after: 2500);
      expect(store.workout(store.order.first).exercises.map((e) => e.id), [
        'own1',
        'bench',
      ]);
    });
  }

  testWidgets('a name on the list adds that one, and only once', (
    tester,
  ) async {
    await start(tester);
    await tap(tester, 'new exercise');
    await type(tester, 'exercise name', 'bench PRESS');
    expect(find.textContaining('You already have Bench press'), findsOneWidget);
    await tap(tester, 'form keep');
    expect(store.own, isEmpty);
    expect(key('add bench'), findsNothing);

    await tap(tester, 'new exercise');
    await type(tester, 'exercise name', 'bench press');
    expect(find.textContaining('already in this workout'), findsOneWidget);
    expect(enabled(tester, 'form keep'), isFalse);
  });

  testWidgets('names near the one typed can be picked', (tester) async {
    await start(tester);
    await tap(tester, 'new exercise');
    await type(tester, 'exercise name', 'pul');
    await tap(tester, 'near pullup');
    await tap(tester, 'form keep');
    expect(key('add pullup'), findsNothing);
    expect(store.own, isEmpty);
  });

  testWidgets('one typed half way waits: after back, and a pull down', (
    tester,
  ) async {
    await start(tester);
    await tap(tester, 'new exercise');
    await type(tester, 'exercise name', 'Hip thr');
    await tester.binding.handlePopRoute();
    await frames(tester, 800);
    expect(key('add done'), findsOneWidget, reason: 'back goes to the list');

    await tap(tester, 'new exercise');
    expect(enabled(tester, 'form keep'), isTrue, reason: 'still named');
    await tester.fling(key('form keep'), const Offset(0, 400), 1500);
    await frames(tester, 1200);
    expect(key('form keep'), findsNothing);
    expect(key('add done'), findsNothing, reason: 'the sheet has gone');

    await tap(tester, 'add exercise');
    expect(key('add done'), findsOneWidget, reason: 'it opens on the list');
    await tap(tester, 'new exercise');
    expect(enabled(tester, 'form keep'), isTrue, reason: 'still named');
    expect(store.own, isEmpty);
    await tap(tester, 'form keep');
    expect(store.own.single.name, 'Hip thr');
  });

  testWidgets('a new name shows in the tracks, and one taken is refused', (
    tester,
  ) async {
    final made = store.makeOwn(
      'Hip thrust',
      sets: 3,
      reps: 10,
      restSeconds: 30,
    );
    await start(tester);
    await tap(tester, 'add ${made.id}');
    await tap(tester, 'edit ${made.id}');
    await type(tester, 'exercise name', 'Dips');
    expect(find.textContaining('already on your list'), findsOneWidget);
    expect(enabled(tester, 'form keep'), isFalse);
    await type(tester, 'exercise name', 'Glute drive');
    await tap(tester, 'form keep');
    expect(store.own.single.name, 'Glute drive');
    await tap(tester, 'add done');
    expect(
      find.byWidgetPredicate(
        (w) => w is Text && w.data?.toLowerCase() == 'glute drive',
      ),
      findsOneWidget,
    );
  });

  testWidgets('one removed comes back with Undo, which goes by itself', (
    tester,
  ) async {
    final made = store.makeOwn(
      'Hip thrust',
      sets: 3,
      reps: 10,
      restSeconds: 30,
    );
    await start(tester);
    await tap(tester, 'edit ${made.id}');
    await tap(tester, 'remove exercise');
    expect(store.own, isEmpty);
    expect(find.text('Hip thrust removed'), findsOneWidget);
    expect(key('undo remove exercise').hitTestable(), findsOneWidget);
    await tap(tester, 'undo remove exercise');
    expect(store.own, [made]);
    expect(key('edit ${made.id}'), findsOneWidget);

    await tap(tester, 'edit ${made.id}');
    await tap(tester, 'remove exercise');
    await frames(tester, 6000);
    expect(key('undo remove exercise').hitTestable(), findsNothing);
    expect(store.own, isEmpty);
  });

  testWidgets('exercises of the starting workouts can be added back', (
    tester,
  ) async {
    await start(tester);
    for (final id in ['dips', 'hammer', 'legcurl']) {
      await tester.ensureVisible(key('add $id'));
      await frames(tester, 100);
      await tap(tester, 'add $id');
      expect(key('add $id'), findsNothing);
    }
  });
}
