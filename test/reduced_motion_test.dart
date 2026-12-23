import 'dart:typed_data';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:playlift/app.dart';
import 'package:playlift/src/motion/library_stage.dart';
import 'package:playlift/src/motion/moves.dart';
import 'package:playlift/src/motion/queue_motion.dart';
import 'package:playlift/src/motion/shelf_motion.dart';
import 'package:playlift/src/motion/trip_motion.dart';
import 'package:playlift/src/motion/trip_stage.dart';
import 'package:playlift/src/state/library_controller.dart';
import 'package:playlift/src/ui/parts/cover_flow.dart';
import 'package:provider/provider.dart';

import 'support/history_tests.dart';
import 'support/library_tests.dart';
import 'support/player_tests.dart';

void main() {
  testWidgets('the phone turning reduced motion on is followed at once', (
    tester,
  ) async {
    await loadAppFonts(tester);
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final clock = FrameClock(
      now: () => tester.binding.clock.now().microsecondsSinceEpoch / 1000,
    );
    addTearDown(clock.stop);
    await tester.pumpWidget(PlayliftApp(clock: clock));
    await tester.pump(const Duration(seconds: 1));

    final flow = tester.element(find.byType(CoverFlow));
    final library = flow.read<LibraryStage>();
    final trip = flow.read<TripStage>();
    double turn() => library.cover(1)!.pose['rotateY'] ?? 0;
    expect(library.reduced, isFalse);
    expect(turn(), isNot(0), reason: 'the next cover stands round the drum');

    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(library.reduced, isTrue);
    expect(trip.reduced, isTrue);
    expect(turn(), 0, reason: 'the covers stand in a flat row');

    tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(library.reduced, isFalse);
    expect(turn(), isNot(0));
  });

  // The second switch falls between two ticks of the set's clock: a digit already rolling when
  // the setting is switched on still rolls to its end (docs/gerak-feedback.md).
  testWidgets('a walk with animations removed and back on the way is clean', (
    tester,
  ) async {
    await loadAppFonts(tester);
    final phone = phones[1];
    final report = await checkScene(
      tester,
      () => PlayliftApp(history: seededHistory()),
      SceneScript.parse('''{"steps": [
        {"wait": 1500},
        {"calm": true},
        {"drag": {"key": "cover flow"}, "by": [-190, 0], "ms": 420},
        {"wait": 1200},
        {"tap": {"key": "cover flow"}},
        {"wait": 1200},
        {"calm": false},
        {"wait": 400},
        {"tap": {"key": "play"}},
        {"wait": 1700},
        {"calm": true},
        {"wait": 400},
        {"tap": {"key": "back"}},
        {"wait": 1200},
        {"calm": false},
        {"wait": 400},
        {"tap": {"key": "mini status"}},
        {"wait": 1600},
        {"tap": {"key": "back"}},
        {"wait": 1600}
      ]}'''),
      size: phone.size,
      padding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
      idle: runsOn,
      allowOverlap: {
        ...libraryOverlap,
        ...playOverlap,
        ...tripOverlap,
        ...recentOverlap,
      },
    );
    expect(report.errors, isEmpty, reason: '$report');
    expect(report.clean, isTrue, reason: '$report');
  });

  // gerak keeps a key that a pose leaves out at its last number, so a calm pose that leaves one out
  // can be stuck halfway through the full motion: a page stayed under its veil this way.
  test('a calm pose sets everything the full one does', () {
    for (final (name, pose) in [
      ('library page', libraryPageAt),
      ('player page', playerPageAt),
      ('editor page', editorPageAt),
      ('cover', coverPose),
      ('cover lifted', coverLifted),
      ('cover gone', coverGone),
      ('undo bar', undoBarShown),
      ('mini bar', miniBarShown),
      ('behind a sheet', queueBehindPose),
    ]) {
      for (final t in [0.0, 0.01, 0.1, 0.5, 1.0]) {
        expect(
          pose(t, calm: true).keys,
          containsAll(pose(t).keys),
          reason: '$name at $t',
        );
      }
    }
  });

  group('with animations removed on the phone, every page shows', () {
    final screen = GlobalKey();

    void remove(WidgetTester tester) =>
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    Future<void> open(WidgetTester tester) async {
      await loadAppFonts(tester);
      // Wider than a phone, as the body text is drawn in the tests' own wide font.
      await tester.binding.setSurfaceSize(const Size(480, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final clock = FrameClock(
        now: () => tester.binding.clock.now().microsecondsSinceEpoch / 1000,
      );
      addTearDown(clock.stop);
      await tester.pumpWidget(
        RepaintBoundary(
          key: screen,
          child: PlayliftApp(clock: clock),
        ),
      );
      await settle(tester);
    }

    /// How much of the screen is anything but its most common colour, as it is really drawn.
    Future<double> drawn(WidgetTester tester) async {
      final boundary =
          screen.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final data = await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 0.5);
        final data = await image.toByteData();
        image.dispose();
        return data;
      });
      final pixels = Uint32List.view(data!.buffer);
      final counts = <int, int>{};
      for (final pixel in pixels) {
        counts[pixel] = (counts[pixel] ?? 0) + 1;
      }
      final most = counts.values.reduce((a, b) => a > b ? a : b);
      return 1 - most / pixels.length;
    }

    Future<void> shows(WidgetTester tester, String page) async {
      expect(await drawn(tester), greaterThan(0.04), reason: page);
      expect(tester.takeException(), isNull, reason: page);
    }

    Future<void> tap(WidgetTester tester, String key) async {
      await tester.tap(find.byKey(ValueKey<String>(key)).first);
      await settle(tester);
    }

    Future<void> everyPage(WidgetTester tester) async {
      await shows(tester, 'Library');
      await tap(tester, 'cover flow');
      await shows(tester, 'Now playing');
      await tap(tester, 'up next');
      await shows(tester, 'the queue');
      await tester.binding.handlePopRoute();
      await settle(tester);
      await tester.binding.handlePopRoute();
      await settle(tester);
      await shows(tester, 'Library again');
      final library = tester
          .element(find.byType(CoverFlow))
          .read<LibraryController>();
      library.editFront();
      await settle(tester);
      await shows(tester, 'the editor');
      await tap(tester, 'add exercise');
      await shows(tester, 'Add');
      await tester.binding.handlePopRoute();
      await settle(tester);
      await tap(tester, 'editor back');
      await shows(tester, 'Library after the editor');
    }

    testWidgets('from the start', (tester) async {
      remove(tester);
      await open(tester);
      await everyPage(tester);
    });

    testWidgets('switched while the app is open', (tester) async {
      await open(tester);
      remove(tester);
      await settle(tester);
      await everyPage(tester);
    });

    testWidgets('switched there and back on Now playing', (tester) async {
      await open(tester);
      await tap(tester, 'cover flow');
      remove(tester);
      await settle(tester);
      await shows(tester, 'Now playing');
      await tester.binding.handlePopRoute();
      await settle(tester);
      await everyPage(tester);
      tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
      await settle(tester);
      await everyPage(tester);
    });
  });
}
