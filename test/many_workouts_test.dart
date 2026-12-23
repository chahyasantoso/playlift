import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:playlift/app.dart';
import 'package:playlift/src/domain/workout.dart';
import 'package:playlift/src/motion/shelf_motion.dart';
import 'package:playlift/src/motion/trip_stage.dart';
import 'package:playlift/src/state/library_controller.dart';
import 'package:playlift/src/state/workout_store.dart';
import 'package:playlift/src/ui/editor_screen.dart';
import 'package:playlift/src/ui/parts/cover_flow.dart';
import 'package:provider/provider.dart';

/// [count] workouts, each in the next colour, named by its number.
List<Workout> manyWorkouts(int count) => [
  for (var i = 0; i < count; i++)
    Workout(
      id: 'm$i',
      title: 'Day ${i + 1}',
      cover: coverColors[i % coverColors.length],
      exercises: library[i % library.length].exercises,
    ),
];

/// The Library has no limit: a new workout can always be made, and the covers cost a swipe the
/// same however many there are, as only those near the front are there at all.
void main() {
  late WorkoutStore store;
  late double now;

  Future<void> frames(
    WidgetTester tester,
    int count, [
    VoidCallback? each,
  ]) async {
    for (var i = 0; i < count; i++) {
      now += 1000 / 60;
      await tester.pump(const Duration(microseconds: 16667));
      each?.call();
    }
  }

  final drum = find.byKey(const ValueKey<String>('cover flow'));
  final live = find.byType(Snapshot, skipOffstage: false);

  Future<LibraryController> open(WidgetTester tester, int count) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    store = WorkoutStore(workouts: manyWorkouts(count));
    now = 0;
    await tester.pumpWidget(
      PlayliftApp(
        clock: FrameClock(now: () => now),
        reduced: false,
        store: store,
      ),
    );
    await frames(tester, 60);
    return Provider.of<LibraryController>(tester.element(drum), listen: false);
  }

  testWidgets('60 workouts keep no more covers ready than 12 do', (
    tester,
  ) async {
    Future<int> most(int count) async {
      final library = await open(tester, count);
      var most = 0;
      for (var swipe = 0; swipe < 8; swipe++) {
        await tester.fling(drum, const Offset(-160, 0), 1200);
        await frames(tester, 45, () {
          most = math.max(most, live.evaluate().length);
          most = math.max(most, library.stage.near.value.length);
        });
      }
      await tester.pumpWidget(const SizedBox());
      return most;
    }

    final many = await most(60);
    expect(many, lessThanOrEqualTo(20));
    expect(await most(200), many);
  });

  testWidgets('a cover has its picture before it shows, one a frame at most', (
    tester,
  ) async {
    final library = await open(tester, 60);
    final stage = library.stage;
    final pictured = <SnapshotImage>{};
    var missing = 0;
    var most = 0;
    for (var swipe = 0; swipe < 6; swipe++) {
      await tester.fling(drum, const Offset(-160, 0), 1200);
      await frames(tester, 40, () {
        final images = {
          for (final cover in tester.widgetList<Snapshot>(live))
            if (cover.image.image != null) cover.image,
        };
        most = math.max(most, images.difference(pictured).length);
        pictured.addAll(images);
        final source = tester.state(find.byType(CoverFlow)) as CoverSource;
        for (final cover in stage.near.value) {
          if (stage.cover(cover)!.opacity > 0 &&
              source.pictureOf(cover) == null) {
            missing++;
          }
        }
      });
    }
    expect(missing, 0);
    expect(most, greaterThan(0));
    expect(library.shelf.focus, greaterThan(10));
  });

  testWidgets('the covers keep their distance, however hard the flick', (
    tester,
  ) async {
    final library = await open(tester, 60);
    final stage = library.stage;
    var slack = 1.1;
    void spaced() {
      final places = [
        for (final cover in [...stage.near.value.where((c) => c >= 0)]..sort())
          if (stage.cover(cover)!.opacity > 0)
            placeOfPose(stage.cover(cover)!.pose),
      ];
      expect(places, isNotEmpty);
      for (var i = 1; i < places.length; i++) {
        expect(places[i] - places[i - 1], inInclusiveRange(0.9, slack));
      }
    }

    for (final speed in [800.0, 3000.0, 6000.0, 9000.0, -9000.0, 5000.0]) {
      // A cover that comes near as a very hard flick sets off lags a little, in the blur.
      slack = speed.abs() > 4000 ? 1.45 : 1.1;
      await tester.fling(drum, Offset(-200 * speed.sign, 0), speed.abs());
      await frames(tester, 60, spaced);
    }
    expect(library.shelf.focus, greaterThan(10));
    slack = 1.1;
    // Far off, the shelf is simply there: nothing whirls past.
    library.bringToFront('m55');
    await frames(tester, 30, () {
      spaced();
      expect(placeOfPose(stage.cover(55)!.pose), closeTo(0, 0.01));
    });
  });

  testWidgets('New workout in the menu makes one from anywhere on the shelf', (
    tester,
  ) async {
    final library = await open(tester, 60);
    expect(library.front!.id, 'm0');
    await tester.tap(find.byKey(const ValueKey<String>('menu')).first);
    await frames(tester, 30);
    await tester.tap(find.byKey(const ValueKey<String>('menu new')));
    await frames(tester, 90);
    expect(find.byType(EditorScreen), findsOneWidget);
    expect(library.shelf.onSpare, isTrue);

    await tester.tap(find.byKey(const ValueKey<String>('name idea Back day')));
    await frames(tester, 60);
    await tester.tap(find.byKey(const ValueKey<String>('add exercise')));
    await frames(tester, 60);
    await tester.tap(find.byKey(const ValueKey<String>('add bench')));
    await frames(tester, 30);
    await tester.tap(find.byKey(const ValueKey<String>('add done')));
    await frames(tester, 60);
    await tester.tap(find.byKey(const ValueKey<String>('save workout')));
    await frames(tester, 120);
    expect(find.byType(EditorScreen), findsNothing);
    expect(store.order.length, 61);
    expect(library.front!.title, 'Back day');
    expect(library.stage.cover(60)!.opacity, 1);
    expect(library.shelf.sparePlace, 61, reason: 'and there is room for more');
  });

  testWidgets('a deleted workout comes back from far off', (tester) async {
    final library = await open(tester, 60);
    library.deleteFront();
    await frames(tester, 60);
    library.bringToFront('m40');
    await frames(tester, 60);
    expect(library.front!.id, 'm40');
    expect(library.stage.cover(40)!.opacity, closeTo(1, 0.01));
    expect(library.stage.cover(0), isNull, reason: 'its node was given up');

    library.undo();
    await frames(tester, 60);
    expect(library.front!.id, 'm0');
    expect(library.stage.cover(0)!.opacity, closeTo(1, 0.01));
    expect(library.stage.cover(1)!.opacity, closeTo(1, 0.01));
    expect(library.stage.cover(40), isNull);
  });
}
