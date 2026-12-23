import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:playlift/app.dart';
import 'package:playlift/src/motion/library_stage.dart';
import 'package:playlift/src/motion/trip_stage.dart';
import 'package:playlift/src/ui/parts/cover_flow.dart';
import 'package:provider/provider.dart';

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
}
