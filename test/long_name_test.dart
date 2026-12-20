import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playlift/app.dart';
import 'package:playlift/src/look/looks.dart';

import 'support/every_frame.dart';
import 'support/player_tests.dart';

/// Runs the app's frames for [ms] milliseconds, as a phone would.
Future<void> _frames(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 16) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// A new workout with the longest name the field takes, on the smallest phone: the name, the
/// editor's cover, the track rows, the drum and Now playing all lay out without overflowing (an
/// overflow fails the test).
void main() {
  final phone = phones[0];
  for (final look in looks) {
    testWidgets('A long name fits in ${look.name}, ${phone.name}', (
      tester,
    ) async {
      await loadAppFonts(tester);
      tester.view
        ..physicalSize = phone.size
        ..devicePixelRatio = 1
        ..padding = FakeViewPadding(top: phone.top, bottom: phone.bottom);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        EveryFrame(child: PlayliftApp(look: look, reduced: false)),
      );
      await _frames(tester, 1600);
      final drum = find.byKey(const ValueKey<String>('cover flow'));
      for (var i = 0; i < 3; i++) {
        await tester.drag(drum, const Offset(-900, 0));
        await _frames(tester, 900);
      }
      await _frames(tester, 1200);
      await tester.tap(drum);
      await _frames(tester, 1500);
      await tester.enterText(
        find.byKey(const ValueKey<String>('workout name')),
        'Wednesday Workouts',
      );
      await _frames(tester, 1500);
      await tester.tap(find.byKey(const ValueKey<String>('add exercise')));
      await _frames(tester, 800);
      await tester.tap(find.byKey(const ValueKey<String>('add bench')));
      await _frames(tester, 800);
      await tester.tap(find.byKey(const ValueKey<String>('add done')));
      await _frames(tester, 800);
      await tester.tap(find.byKey(const ValueKey<String>('save workout')));
      await _frames(tester, 2500);
      expect(
        find.byWidgetPredicate(
          (w) => w is Text && w.data?.toLowerCase() == 'wednesday workouts',
        ),
        findsWidgets,
      );
      await tester.tap(drum);
      await _frames(tester, 2500);
    });
  }
}
