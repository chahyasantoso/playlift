import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/testing.dart' show loadSdkFonts;
import 'package:material_ui/material_ui.dart';
import 'package:playlift/app.dart';
import 'package:playlift/src/state/library_controller.dart';
import 'package:playlift/src/state/playing.dart';
import 'package:provider/provider.dart';

import 'support/history_tests.dart';
import 'support/player_tests.dart';

/// The mini player must cost the flights nothing. On the phone they stuttered (Dec 22) while its
/// room was laid out: the cover flow changed size on every frame, and each time every cover's
/// picture was taken again. So while a page opens or closes over the Library, the cover flow
/// keeps its size and no picture is taken.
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
  final covers = find.byType(Snapshot, skipOffstage: false);
  final mini = find.byKey(const ValueKey<String>('mini player'));

  Future<void> open(WidgetTester tester) async {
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
        reduced: false,
        history: seededHistory(),
      ),
    );
    await frames(tester, 1600);
  }

  LibraryController library(WidgetTester tester) =>
      Provider.of<LibraryController>(tester.element(flow), listen: false);

  void back(WidgetTester tester) =>
      tester.state<NavigatorState>(find.byType(Navigator).first).maybePop();

  testWidgets('no flight lays the covers out or takes their pictures again', (
    tester,
  ) async {
    await open(tester);
    var pictures = 0;
    for (final cover in tester.widgetList<Snapshot>(covers)) {
      cover.image.addListener(() => pictures++);
    }
    final size = tester.getSize(flow);

    Future<void> still(String what, VoidCallback act) async {
      pictures = 0;
      act();
      await frames(tester, 1600, () => expect(tester.getSize(flow), size));
      expect(pictures, 0, reason: what);
    }

    await still('first open', () => library(tester).tap(0));
    await tester.tap(find.byKey(const ValueKey<String>('play')));
    await frames(tester, 600);
    await still('back, the mini player there', () => back(tester));
    expect(mini.hitTestable(), findsOneWidget);
    await still('open', () => library(tester).tap(0));
    await still('back', () => back(tester));
    await still('new album', () => library(tester).onCreate!());
    await still('back from it', () => back(tester));
    await still('edit', () => library(tester).onEdit!(library(tester).front!));
    await still('back from edit', () => back(tester));
  });

  testWidgets('it stays up under a sheet, clear of the shelf', (tester) async {
    await open(tester);
    library(tester).tap(0);
    await frames(tester, 1600);
    await tester.tap(find.byKey(const ValueKey<String>('play')));
    await frames(tester, 600);
    back(tester);
    await frames(tester, 1600);
    final shelf = find.byKey(const ValueKey<String>('recent shelf'));
    final bar = tester.getRect(mini);
    expect(tester.getRect(shelf).bottom, lessThanOrEqualTo(bar.top));

    await tester.tap(find.byKey(const ValueKey<String>('recent 3')));
    await frames(tester, 1000);
    expect(mini, findsOneWidget);
    back(tester);
    await frames(tester, 1000);
    expect(tester.getRect(mini), bar);
  });

  testWidgets('back while Now playing still opens brings it up too', (
    tester,
  ) async {
    await open(tester);
    library(tester).tap(0);
    await frames(tester, 200);
    // Begun before the page has landed.
    Provider.of<Playing>(tester.element(flow), listen: false).current!.play();
    back(tester);
    await frames(tester, 2000);
    expect(mini.hitTestable(), findsOneWidget);
    final screen = tester.view.physicalSize.height - tester.view.padding.bottom;
    expect(tester.getRect(mini).bottom, moreOrLessEquals(screen, epsilon: 1));
  });
}
