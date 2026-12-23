import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:playlift/app.dart';
import 'package:playlift/src/motion/trip_stage.dart';
import 'package:playlift/src/ui/starts_once_built.dart';
import 'package:provider/provider.dart';

/// Opening a workout builds the whole of Now playing in one frame, which takes a phone longer
/// than a frame. The cover must not set off in it and then jump: it starts from the next frame.
void main() {
  test('an opening starts evenly, however long its page took to build', () {
    final open = OpenOnceBuilt(1);
    expect(open.x(0), 0);
    const built = 0.05;
    expect(open.x(built), closeTo(1 / 120, 1e-9));
    expect(open.x(built + 0.1), closeTo(1 / 120 + 0.1, 1e-9));
    expect(open.isDone(1), isFalse);
    expect(open.isDone(built + 1), isTrue);
    expect(open.x(built + 1), 1);
  });

  test('an opening held up for long catches up', () {
    final open = OpenOnceBuilt(1);
    expect(open.x(0), 0);
    expect(open.x(0.8), closeTo(0.65, 1e-9));
    expect(OpenOnceBuilt(1).isDone(5), isTrue);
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
    expect(trip.node('player page').opacity, 0);
    expect(cover.pose['x'], closeTo(at, 0.01));
    expect(cover.pose['rotate'], lessThan(0.01));
    await frames(70);
    expect(trip.trip.value, isNull);
    expect(trip.node('player page').opacity, 1);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });
}
