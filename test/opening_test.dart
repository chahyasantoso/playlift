import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:playlift/app.dart';
import 'package:playlift/src/motion/trip_motion.dart';
import 'package:playlift/src/motion/trip_stage.dart';
import 'package:playlift/src/ui/now_playing_screen.dart';
import 'package:playlift/src/ui/steady_route.dart';
import 'package:provider/provider.dart';

/// Opening a workout builds the whole of Now playing in one frame, which takes a phone longer
/// than a frame. The cover must not set off in it and then jump: it starts from the next frame.
void main() {
  test('an opening starts evenly, however long its page took to build', () {
    final open = SteadyFlight(1);
    expect(open.x(0), 0);
    const built = 0.05;
    expect(open.x(built), closeTo(1 / 120, 1e-9));
    expect(open.x(built + 0.02), closeTo(1 / 120 + 0.02, 1e-9));
    expect(open.isDone(built + 0.02), isFalse);
  });

  test('the way back starts evenly too', () {
    final back = SteadyFlight.back(1);
    expect(back.x(0), 1);
    expect(back.x(0.18), closeTo(1 - 1 / 120, 1e-9));
    expect(back.x(0.2), closeTo(1 - 1 / 120 - 0.02, 1e-9));
    expect(back.dx(0.2), -1);
  });

  test('a frame held up on the way holds the flight up', () {
    final open = SteadyFlight(1)..x(0);
    final before = open.x(0.01);
    expect(open.x(0.135), closeTo(before + 1 / 30, 1e-9));
    // Asked again for the same frame, it has not moved on.
    expect(open.x(0.135), closeTo(before + 1 / 30, 1e-9));
  });

  test('a phone slow throughout still lands', () {
    final open = SteadyFlight(1)..x(0);
    var frames = 0;
    while (!open.isDone(frames * 0.1)) {
      frames++;
    }
    expect(open.x(frames * 0.1), 1);
    expect(frames * 0.1, lessThan(1.45));
  });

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
