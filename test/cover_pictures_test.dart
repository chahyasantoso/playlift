import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:playlift/app.dart';
import 'package:playlift/src/domain/workout.dart';
import 'package:playlift/src/look/look.dart';
import 'package:playlift/src/state/library_controller.dart';
import 'package:playlift/src/state/workout_store.dart';
import 'package:playlift/src/ui/parts/cover_face.dart';
import 'package:provider/provider.dart';

/// Every cover on the drum is a picture taken of a live widget, large enough to stay sharp, so
/// taking them all again in one frame drops frames on a phone. A cover's picture is taken again
/// only when the cover itself changes.
void main() {
  late WorkoutStore store;
  late double now;
  late int taken;

  Future<void> frames(WidgetTester tester, int count) async {
    for (var i = 0; i < count; i++) {
      now += 1000 / 60;
      await tester.pump(const Duration(microseconds: 16667));
    }
  }

  Future<void> openLibrary(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    store = WorkoutStore();
    now = 0;
    taken = 0;
    await tester.pumpWidget(
      PlayliftApp(
        clock: FrameClock(now: () => now),
        reduced: false,
        store: store,
      ),
    );
    await frames(tester, 60);
    final covers = tester.widgetList<Snapshot>(
      find.byType(Snapshot, skipOffstage: false),
    );
    expect(covers.length, store.workouts.length + 1);
    for (final cover in covers) {
      cover.image.addListener(() => taken += 1);
    }
  }

  testWidgets(
    'sliding the covers takes no picture again as the title changes',
    (tester) async {
      await openLibrary(tester);
      final drum = find.byKey(const ValueKey<String>('cover flow'));
      final library = Provider.of<LibraryController>(
        tester.element(drum),
        listen: false,
      );
      for (var swipe = 0; swipe < 3; swipe++) {
        final front = library.front;
        await tester.fling(drum, const Offset(-160, 0), 600);
        await frames(tester, 60);
        expect(library.front, isNot(front));
      }
      expect(taken, 0);
    },
  );

  testWidgets('a changed workout takes only its own cover again', (
    tester,
  ) async {
    await openLibrary(tester);
    final first = store.workouts.first;
    store.put(
      Workout(
        id: first.id,
        title: 'Renamed',
        cover: first.cover,
        exercises: first.exercises,
      ),
    );
    final drum = find.byKey(const ValueKey<String>('cover flow'));
    await tester.fling(drum, const Offset(-160, 0), 600);
    await frames(tester, 60);
    expect(taken, 1);
  });

  testWidgets('another look takes each cover once, not on every frame of it', (
    tester,
  ) async {
    await openLibrary(tester);
    final drum = find.byKey(const ValueKey<String>('cover flow'));
    Provider.of<LookChoice>(tester.element(drum), listen: false).next();
    await frames(tester, 60);
    expect(taken, store.workouts.length + 1);
  });

  testWidgets('a cover keeps the text style of the page it lies on', (
    tester,
  ) async {
    await openLibrary(tester);
    final flow = tester.element(
      find.byKey(const ValueKey<String>('cover flow')),
    );
    final face = tester.element(
      find.byType(CoverFace, skipOffstage: false).first,
    );
    expect(DefaultTextStyle.of(face).style, DefaultTextStyle.of(flow).style);
  });
}
