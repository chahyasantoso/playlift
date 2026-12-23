import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:playlift/app.dart';
import 'package:playlift/src/motion/trip_motion.dart';
import 'package:playlift/src/motion/trip_stage.dart';
import 'package:playlift/src/ui/now_playing_screen.dart';
import 'package:provider/provider.dart';

/// Opening a workout builds the whole of Now playing in one frame, which takes a phone longer
/// than a frame. The cover must not set off in it and then jump: it starts from the next frame.
void main() {
  test('only one of the two pages is drawn at a time', () {
    for (var i = 0; i < 100; i++) {
      final library = libraryPageAt(i / 100), player = playerPageAt(i / 100);
      final seen = [
        library,
        player,
      ].where((page) => page['opacity']! > 0.01).length;
      expect(seen, 1, reason: 'at $i');
      // Letters are drawn anew for every size they are seen at: the page keeps its own.
      expect(library['scale'] ?? 1, 1);
    }
    expect(libraryPageAt(0)['veil'], 0);
    expect(playerPageAt(1)['veil'], 0);
    // Each is drawn, unseen, while nothing moves yet, there and back.
    expect(playerPageAt(0.01)['opacity'], greaterThan(0));
    expect(libraryPageAt(1)['opacity'], 1);
  });

  testWidgets('the cover stands still while the page is built', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      PlayliftApp(
        clock: FrameClock(
          now: () => tester.binding.clock.now().microsecondsSinceEpoch / 1000,
        ),
        reduced: false,
      ),
    );
    Future<void> frames(int count, [int ms = 16]) async {
      for (var i = 0; i < count; i++) {
        await tester.pump(Duration(milliseconds: ms));
      }
    }

    await frames(100);
    final flow = find.byKey(const ValueKey<String>('cover flow'));
    final trip = Provider.of<TripStage>(tester.element(flow), listen: false);
    await tester.tapAt(tester.getCenter(flow));
    await tester.pump(const Duration(milliseconds: 16));
    final cover = trip.trip.value!.coverNode;
    final at = cover.pose['x']!;
    // The page took 50 ms, so the next frame comes late: the cover has gone one short step.
    await tester.pump(const Duration(milliseconds: 50));
    expect(trip.node('player page').opacity, lessThan(0.01));
    expect(cover.pose['x'], closeTo(at, 0.01));
    expect(cover.pose['rotate'], lessThan(0.01));
    await frames(70);
    expect(trip.trip.value, isNull);
    expect(trip.node('player page').opacity, 1);
    // Back again, with the first frame held up: the cover leaves the plate in one short step.
    Navigator.of(tester.element(find.byType(NowPlayingScreen))).pop();
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 180));
    expect(trip.p, closeTo(1 - 1000 / 120 / tripCloseMs, 1e-6));
    await frames(70);
    expect(trip.trip.value, isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });
}
