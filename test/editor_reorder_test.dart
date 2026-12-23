import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:playlift/app.dart';
import 'package:playlift/src/domain/workout.dart';
import 'package:playlift/src/state/editor_controller.dart';
import 'package:playlift/src/state/library_controller.dart';
import 'package:playlift/src/state/workout_store.dart';
import 'package:playlift/src/ui/editor_screen.dart';
import 'package:playlift/src/ui/parts/cover_flow.dart';
import 'package:provider/provider.dart';

import 'support/player_tests.dart';

void main() {
  late WorkoutStore store;
  late EditorController editor;

  List<String> order() => [for (final e in editor.draft.exercises) e.id];

  Finder track(String id) => find.byKey(ValueKey<String>('track $id'));

  Future<void> settle(WidgetTester tester, int ms) async {
    for (var t = 0; t < ms; t += 16) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  /// The editor, open on a workout of [count] exercises.
  Future<void> open(
    WidgetTester tester, {
    int count = 8,
    bool reduced = false,
  }) async {
    await loadAppFonts(tester);
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    store = WorkoutStore();
    final long = Workout(
      id: 'long',
      title: 'Long day',
      cover: store.workouts.first.cover,
      exercises: [for (final e in catalog.take(count)) e],
    );
    store.put(long);
    final clock = FrameClock(
      now: () => tester.binding.clock.now().microsecondsSinceEpoch / 1000,
    );
    addTearDown(clock.stop);
    await tester.pumpWidget(
      PlayliftApp(clock: clock, store: store, reduced: reduced),
    );
    await settle(tester, 600);
    final library = tester
        .element(find.byType(CoverFlow))
        .read<LibraryController>();
    library.onEdit!(long);
    await settle(tester, 1600);
    editor = tester.element(find.byType(EditorScreen)).read<EditorController>();
  }

  testWidgets('a row held at the bottom edge scrolls the list, and lands far '
      'down it', (tester) async {
    await open(tester);
    final [first, ...rest] = order();
    final scroll = tester
        .widget<SingleChildScrollView>(find.byKey(const ValueKey('tracks')))
        .controller!;
    expect(scroll.offset, 0);
    final finger = await tester.startGesture(tester.getCenter(track(first)));
    await settle(tester, 700);
    for (var i = 0; i < 30; i++) {
      await finger.moveBy(const Offset(0, 16));
      await settle(tester, 16);
    }
    await finger.moveTo(const Offset(195, 836));
    await settle(tester, 4000);
    expect(scroll.offset, scroll.position.maxScrollExtent);
    await finger.up();
    await settle(tester, 1500);
    expect(order(), [...rest, first]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the numbers follow as a held row passes the others', (
    tester,
  ) async {
    await open(tester, count: 3);
    final [a, b, c] = order();
    String numberOf(String id) => tester
        .widget<RollingCount>(
          find
              .descendant(of: track(id), matching: find.byType(RollingCount))
              .first,
        )
        .text;
    final finger = await tester.startGesture(tester.getCenter(track(a)));
    await settle(tester, 700);
    for (var i = 0; i < 12; i++) {
      await finger.moveBy(const Offset(0, 10));
      await settle(tester, 16);
    }
    await settle(tester, 100);
    expect([numberOf(a), numberOf(b), numberOf(c)], ['2', '1', '3']);
    await finger.up();
    // The list has the row in its new place at once, while it still glides there.
    for (var i = 0; i < 75; i++) {
      await settle(tester, 16);
      expect([numberOf(a), numberOf(b), numberOf(c)], ['2', '1', '3']);
    }
    expect(order(), [b, a, c]);
    expect([numberOf(a), numberOf(b), numberOf(c)], ['2', '1', '3']);
  });

  testWidgets('Save right after a row is put down keeps the move', (
    tester,
  ) async {
    await open(tester, count: 3);
    final [a, b, c] = order();
    final finger = await tester.startGesture(tester.getCenter(track(a)));
    await settle(tester, 700);
    for (var i = 0; i < 12; i++) {
      await finger.moveBy(const Offset(0, 10));
      await settle(tester, 16);
    }
    await finger.up();
    await settle(tester, 32);
    await tester.tap(find.byKey(const ValueKey('save workout')));
    await settle(tester, 2000);
    expect([for (final e in store.workout('long').exercises) e.id], [b, a, c]);
    expect(tester.takeException(), isNull);
  });

  for (final reduced in [false, true]) {
    testWidgets('a row swiped away goes, and the rows below close the gap'
        '${reduced ? ', reduced motion' : ''}', (tester) async {
      await open(tester, count: 3, reduced: reduced);
      final [a, b, c] = order();
      final top = tester.getTopLeft(track(a)).dy;
      final finger = await tester.startGesture(tester.getCenter(track(a)));
      for (var i = 0; i < 16; i++) {
        await finger.moveBy(const Offset(-14, 0));
        await settle(tester, 16);
      }
      await finger.up();
      await settle(tester, 1200);
      expect(tester.takeException(), isNull);
      expect(order(), [b, c]);
      expect(track(a), findsNothing);
      expect(tester.getTopLeft(track(b)).dy, closeTo(top, 0.5));
    });
  }

  for (final reduced in [false, true]) {
    testWidgets('a screen reader moves a row up and down'
        '${reduced ? ', reduced motion' : ''}', (tester) async {
      final semantics = tester.ensureSemantics();
      await open(tester, count: 3, reduced: reduced);
      final [a, b, c] = order();
      final name = editor.draft.exercises.first.name;
      final down = CustomSemanticsAction(label: 'Move $name down');
      final node = find.semantics.byPredicate(
        (node) =>
            node.getSemanticsData().customSemanticsActionIds?.contains(
              CustomSemanticsAction.getIdentifier(down),
            ) ??
            false,
      );
      tester.semantics.customAction(node, down);
      await settle(tester, 1200);
      expect(order(), [b, a, c]);
      expect(
        tester.getTopLeft(track(b)).dy,
        lessThan(tester.getTopLeft(track(a)).dy),
      );
      expect(
        tester.getTopLeft(track(a)).dy - tester.getTopLeft(track(b)).dy,
        closeTo(104, 0.5),
      );
      semantics.dispose();
    });
  }
}
