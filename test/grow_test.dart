import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/testing.dart' show loadSdkFonts;
import 'package:material_ui/material_ui.dart';
import 'package:playlift/app.dart';
import 'package:playlift/src/motion/grow_motion.dart';
import 'package:playlift/src/motion/trip_motion.dart' show Box;
import 'package:playlift/src/motion/trip_stage.dart';
import 'package:playlift/src/state/library_controller.dart';
import 'package:playlift/src/state/playing.dart';
import 'package:playlift/src/ui/now_playing_screen.dart';
import 'package:provider/provider.dart';

import 'support/history_tests.dart';
import 'support/player_tests.dart';

/// The mini player grows into Now playing when tapped, and Now playing shrinks back into it. The
/// page is only clipped and moved, never resized: a phone draws every letter again at each new
/// size, which held the flights up (Dec 23).
void main() {
  Future<void> frames(WidgetTester tester, int ms, [VoidCallback? each]) async {
    for (var t = 0; t < ms; t += 16) {
      await tester.pump(const Duration(milliseconds: 16));
      each?.call();
    }
  }

  final flow = find.byKey(
    const ValueKey<String>('cover flow'),
    skipOffstage: false,
  );
  final mini = find.byKey(const ValueKey<String>('mini player'));
  final page = find.byType(NowPlayingScreen);

  TripStage trip(WidgetTester tester) =>
      Provider.of<TripStage>(tester.element(flow), listen: false);

  void back(WidgetTester tester) =>
      tester.state<NavigatorState>(find.byType(Navigator).first).maybePop();

  /// The app on the Library, a workout begun and its mini player up.
  Future<void> open(WidgetTester tester, {bool? reduced = false}) async {
    await loadAppFonts(tester);
    await loadSdkFonts(tester);
    final phone = phones[1];
    tester.view
      ..physicalSize = phone.size
      ..devicePixelRatio = 1
      ..padding = FakeViewPadding(top: phone.top, bottom: phone.bottom);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      PlayliftApp(
        clock: FrameClock(
          now: () => tester.binding.clock.now().microsecondsSinceEpoch / 1000,
        ),
        reduced: reduced,
        history: seededHistory(),
      ),
    );
    await frames(tester, 1600);
    Provider.of<LibraryController>(tester.element(flow), listen: false).tap(0);
    await frames(tester, 1600);
    await tester.tap(find.byKey(const ValueKey<String>('play')));
    await frames(tester, 600);
    back(tester);
    await frames(tester, 1600);
    expect(mini.hitTestable(), findsOneWidget);
  }

  Future<void> tapBar(WidgetTester tester) =>
      tester.tap(find.byKey(const ValueKey<String>('mini status')));

  /// Where the panel is on screen now.
  Rect panel(WidgetTester tester) {
    final stage = trip(tester);
    final box = stage.node('player box').pose;
    final moved = stage.node('player page').pose;
    final screen = tester.view.physicalSize;
    return Rect.fromLTWH(
      (screen.width - box['width']!) / 2 + moved['x']!,
      moved['y']!,
      box['width']!,
      box['height']!,
    );
  }

  Matcher near(Rect rect) => isA<Rect>()
      .having((r) => r.left, 'left', moreOrLessEquals(rect.left, epsilon: 1))
      .having((r) => r.top, 'top', moreOrLessEquals(rect.top, epsilon: 1))
      .having((r) => r.width, 'width', moreOrLessEquals(rect.width, epsilon: 1))
      .having(
        (r) => r.height,
        'height',
        moreOrLessEquals(rect.height, epsilon: 1),
      );

  testWidgets('it grows from the bar to the screen, and shrinks back', (
    tester,
  ) async {
    await open(tester);
    final stage = trip(tester);
    final bar = tester.getRect(find.byKey(stage.miniBar));
    final screen = Offset.zero & tester.view.physicalSize;
    var pictures = 0;
    final covers = find.byType(Snapshot, skipOffstage: false);
    for (final cover in tester.widgetList<Snapshot>(covers)) {
      cover.image.addListener(() => pictures++);
    }

    final seen = <Rect>[];
    void look() {
      // Until the route moves the page is not there to see.
      if (stage.trip.value == null || stage.p == 0) return;
      expect(stage.trip.value!.kind, TripKind.grow);
      // At its own size all the way.
      expect(stage.node('player page').pose['scale'] ?? 1, 1);
      seen.add(panel(tester));
    }

    await tapBar(tester);
    await frames(tester, 1000, look);
    expect(seen.first, near(bar));
    for (var i = 1; i < seen.length; i++) {
      expect(seen[i].height, greaterThanOrEqualTo(seen[i - 1].height - 0.01));
    }
    expect(stage.trip.value, isNull);
    expect(seen.last, near(screen));
    expect(page.hitTestable(), findsOneWidget);

    seen.clear();
    back(tester);
    await frames(tester, 1000, look);
    expect(seen.first, near(screen));
    expect(seen.last, near(bar));
    expect(stage.trip.value, isNull);
    expect(page, findsNothing);
    expect(mini.hitTestable(), findsOneWidget);
    expect(stage.node('mini words').pose['veil'], 0);
    expect(pictures, 0, reason: 'the covers stay as they are');
  });

  testWidgets('back while it still grows turns it round', (tester) async {
    await open(tester);
    await tapBar(tester);
    await frames(tester, 260);
    expect(trip(tester).trip.value?.kind, TripKind.grow);
    back(tester);
    await frames(tester, 1000);
    expect(trip(tester).trip.value, isNull);
    expect(page, findsNothing);
    expect(mini.hitTestable(), findsOneWidget);
  });

  testWidgets('opened from the shelf, the cover flies as before', (
    tester,
  ) async {
    await open(tester);
    Provider.of<LibraryController>(tester.element(flow), listen: false).tap(0);
    await frames(tester, 200);
    expect(trip(tester).trip.value?.kind, TripKind.play);
    await frames(tester, 1400);
    back(tester);
    await frames(tester, 200);
    expect(trip(tester).trip.value?.kind, TripKind.play);
    await frames(tester, 1400);
    expect(mini.hitTestable(), findsOneWidget);
  });

  testWidgets('with the workout over, the cover flies home instead', (
    tester,
  ) async {
    await open(tester);
    await tapBar(tester);
    await frames(tester, 1000);
    final playing = Provider.of<Playing>(tester.element(flow), listen: false);
    playing.live!.endQuietly();
    expect(playing.live, isNull);
    back(tester);
    await frames(tester, 200);
    expect(trip(tester).trip.value?.kind, TripKind.play);
    await frames(tester, 1600);
    expect(trip(tester).trip.value, isNull);
    expect(mini, findsNothing);
  });

  testWidgets('with reduced motion it only fades', (tester) async {
    await open(tester, reduced: true);
    await tapBar(tester);
    await frames(tester, 600, () {
      expect(trip(tester).trip.value?.kind, isNot(TripKind.grow));
      expect(panel(tester).left, lessThanOrEqualTo(0));
    });
    expect(page.hitTestable(), findsOneWidget);
    back(tester);
    await frames(tester, 1000);
    expect(mini.hitTestable(), findsOneWidget);
  });

  testWidgets('animations removed on the phone meanwhile, both pages show', (
    tester,
  ) async {
    await open(tester, reduced: null);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tapBar(tester);
    await frames(tester, 1000);
    for (final off in [true, false]) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: off);
      await frames(tester, 300);
      final stage = trip(tester);
      expect(panel(tester).topLeft.dy, 0);
      expect(stage.node('player page').pose['opacity'], 1);
      expect(stage.node('player veil').pose['veil'], 0);
      expect(page.hitTestable(), findsOneWidget);

      back(tester);
      await frames(tester, 1000);
      expect(stage.node('library page').pose['opacity'], 1);
      expect(stage.node('library page').pose['veil'], 0);
      expect(stage.node('mini words').pose['veil'], 0);
      expect(mini.hitTestable(), findsOneWidget);

      await tapBar(tester);
      await frames(tester, 1000);
      expect(stage.node('player page').pose['opacity'], 1);
      expect(stage.node('player veil').pose['veil'], 0);
      expect(page.hitTestable(), findsOneWidget);
    }
  });

  test('the panel starts over the bar and ends as the screen', () {
    const ScreenSize screen = (width: 390, height: 844);
    const Box bar = (left: 16, top: 734, width: 358, height: 64);
    final first = growBoxAt(0, bar, screen, 18);
    expect(first, {'width': 358, 'height': 64, 'radius': 18});
    expect(grownPageAt(0, bar, screen)['y'], 734);
    expect(growBoxAt(1, bar, screen, 18), {
      'width': 390,
      'height': 844,
      'radius': 0,
    });
    final last = grownPageAt(1, bar, screen);
    expect([last['x'], last['y'], last['veil'], last['opacity']], [0, 0, 0, 1]);
    expect(barWordsAt(0)['veil'], 0);
    expect(libraryUnderAt(0)['veil'], 0);
  });
}
