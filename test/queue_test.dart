import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:playlift/app.dart';
import 'package:playlift/src/look/looks.dart';

import 'support/player_tests.dart';

void main() {
  for (final look in looks) {
    testWidgets('Queue rows in ${look.name}', (tester) async {
      final phone = phones[1];
      await loadAppFonts(tester);
      final report = await checkScene(
        tester,
        () => PlayliftApp(look: look, reduced: false, open: 'arm'),
        queueWalk,
        size: phone.size,
        padding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
        checkCost: true,
        allowCostlyOpacity: pageFades,
        idle: runsOn,
        allowResizedText: smallTexts,
        allowOverlap: playOverlap,
        sheet: sheetPath('queue_${look.name.toLowerCase()}'),
      );
      expect(report.errors, isEmpty, reason: '$report');
      expect(report.clean, isTrue, reason: '$report');
    });
  }

  testWidgets('Queue rows with reduced motion', (tester) async {
    final phone = phones[1];
    await loadAppFonts(tester);
    final report = await checkScene(
      tester,
      () => const PlayliftApp(reduced: true, open: 'arm'),
      queueWalk,
      size: phone.size,
      padding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
      allowOverlap: playOverlap,
      sheet: sheetPath('queue_calm'),
    );
    expect(report.errors, isEmpty, reason: '$report');
    expect(report.clean, isTrue, reason: '$report');
  });
}
