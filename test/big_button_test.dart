import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/testing.dart' show loadSdkFonts;
import 'package:material_ui/material_ui.dart';
import 'package:playlift/app.dart';

import 'support/player_tests.dart';

/// The big button's fill, as drawn now.
Color? _fill(WidgetTester tester) {
  final box = find.descendant(
    of: find.byKey(const ValueKey<String>('big button')),
    matching: find.byWidgetPredicate(
      (widget) => widget is Container && widget.decoration is ShapeDecoration,
    ),
  );
  if (box.evaluate().isEmpty) return null;
  final decoration =
      (box.evaluate().first.widget as Container).decoration as ShapeDecoration?;
  return decoration?.color;
}

Future<void> _frames(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 16) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  // The button is wrapped differently as the phase changes (its tap target's key, the rest
  // ring's drag handle); its fill and face must still ease rather than start afresh.
  testWidgets('the big button eases its face on Play and its fill on Done', (
    tester,
  ) async {
    await loadAppFonts(tester);
    // Real letter widths, as on a phone: the test font draws each letter as wide as it is tall.
    await loadSdkFonts(tester);
    final phone = phones[1];
    tester.view
      ..physicalSize = phone.size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const PlayliftApp(reduced: false, open: 'arm'));
    await _frames(tester, 1600);

    await tester.tap(find.byKey(const ValueKey<String>('play')));
    await _frames(tester, 100);
    expect(
      find.textContaining(RegExp('play', caseSensitive: false)),
      findsWidgets,
      reason: 'Play is still fading out',
    );
    expect(find.textContaining(RegExp('done', caseSensitive: false)), findsWidgets);
    await _frames(tester, 2000);

    final working = _fill(tester)!;
    await tester.tap(find.byKey(const ValueKey<String>('done')));
    await _frames(tester, 150);
    final midway = _fill(tester)!;
    await _frames(tester, 600);
    final resting = _fill(tester)!;
    expect(resting, isNot(working));
    expect(midway, isNot(working), reason: 'the fill has started to change');
    expect(midway, isNot(resting), reason: 'the fill blends, rather than jumps');
  });
}
