import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:playlift/src/domain/workout.dart';
import 'package:playlift/src/motion/library_stage.dart';
import 'package:playlift/src/state/library_controller.dart';
import 'package:playlift/src/state/workout_store.dart';

void main() {
  late double now;
  late FrameClock clock;
  late LibraryStage stage;
  late LibraryController library;
  late int ticks;

  /// A test of the drum alone; it is put away before the test ends, with no frame left asked for.
  void drum(String description, Future<void> Function(WidgetTester) body) =>
      testWidgets(description, (tester) async {
        now = 0;
        clock = FrameClock(now: () => now);
        stage = LibraryStage(clock: clock);
        library = LibraryController(stage: stage, store: WorkoutStore());
        ticks = 0;
        library.onPass = () => ticks += 1;
        try {
          await body(tester);
        } finally {
          library.dispose();
          stage.dispose();
          clock.stop();
        }
      });

  /// Lets [ms] go by, 60 frames a second, and returns where the drum was at each frame.
  Future<List<double>> run(WidgetTester tester, double ms) async {
    final turns = <double>[];
    for (var t = 0.0; t < ms; t += 1000 / 60) {
      now += 1000 / 60;
      await tester.pump(const Duration(microseconds: 16667));
      turns.add(stage.turn);
    }
    return turns;
  }

  /// Pulls the drum on by [places] over [ms], a frame at a time.
  Future<void> pull(WidgetTester tester, double places, double ms) async {
    final frames = (ms * 60 / 1000).round();
    for (var i = 0; i < frames; i++) {
      library.dragBy(-places * library.stepPx / frames);
      await run(tester, 1);
    }
  }

  /// The place cover [cover] is drawn at, from how far round it is turned.
  double placeOf(int cover) => (stage.cover(cover)!.pose['rotateY'] ?? 0) / 36;

  drum('a flick coasts on, only slowing, and rests on a cover', (tester) async {
    await run(tester, 50);
    await pull(tester, 0.6, 120);
    library.release(-5 * library.stepPx);
    final turns = await run(tester, 3000);
    final steps = [
      for (var i = 1; i < turns.length; i++) turns[i] - turns[i - 1],
    ];
    expect(steps.first, greaterThan(0.05), reason: 'it goes on as it was');
    for (var i = 1; i < steps.length; i++) {
      expect(steps[i], lessThanOrEqualTo(steps[i - 1] + 0.004));
    }
    expect(library.shelf.focus, 2);
    expect(turns.last, closeTo(2, 0.001));
    expect(ticks, 2, reason: 'one for each cover that came to the front');
    expect(tester.binding.hasScheduledFrame, isFalse, reason: 'it sleeps');
  });

  drum('past the first cover it gives like rubber, and comes back', (
    tester,
  ) async {
    await run(tester, 50);
    await pull(tester, -1, 200);
    final once = stage.turn;
    expect(once, inExclusiveRange(-0.5, -0.2));
    await pull(tester, -1, 200);
    expect(stage.turn, lessThan(once));
    expect(once - stage.turn, lessThan(-once), reason: 'it gives less');
    library.release(0);
    await run(tester, 1500);
    expect(stage.turn, closeTo(0, 0.001));
    expect(library.shelf.focus, 0);
  });

  drum('a drag catches the drum where it is as it coasts', (tester) async {
    await run(tester, 50);
    await pull(tester, 0.6, 120);
    library.release(-5 * library.stepPx);
    await run(tester, 100);
    final caught = stage.turn;
    library.dragBy(-1);
    expect(stage.turn, closeTo(caught + 1 / library.stepPx, 0.001));
    await run(tester, 300);
    expect(stage.turn, closeTo(caught, 0.01), reason: 'the finger holds it');
  });

  drum('the covers turn together, and only the user is ticked', (tester) async {
    await run(tester, 50);
    library.tap(1);
    await run(tester, 1500);
    expect(ticks, 1);
    final order = library.shelf.order;
    for (final (place, id) in order.indexed.take(3)) {
      expect(placeOf(library.coverOf(id)), closeTo(place - 1, 0.01));
    }
    library.bringToFront(order[0]);
    await run(tester, 1500);
    expect(library.shelf.focus, 0);
    expect(ticks, 1);
  });

  drum('a held cover ticks as it is moved past another', (tester) async {
    await run(tester, 50);
    final Workout(:id) = library.front!;
    library.hold(0);
    await run(tester, 300);
    library.dragBy(library.stepPx * 0.6);
    await run(tester, 1000);
    library.holdEnded();
    await run(tester, 1000);
    expect(library.shelf.order[1], id);
    expect(library.shelf.focus, 1);
    expect(placeOf(library.coverOf(id)), closeTo(0, 0.01));
    expect(ticks, 1);
  });
}
