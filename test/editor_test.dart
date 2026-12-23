import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:playlift/app.dart';

import 'package:playlift/src/look/looks.dart';

import 'support/editor_tests.dart';
import 'support/history_tests.dart';
import 'support/library_tests.dart';
import 'support/player_tests.dart';

void main() {
  final phone = phones[1];
  final padding = EdgeInsets.only(top: phone.top, bottom: phone.bottom);
  final overlap = {
    ...libraryOverlap,
    ...tripOverlap,
    ...editorOverlap,
    ...recentOverlap,
  };

  for (final look in looks) {
    testWidgets('Editor in ${look.name}, ${phone.name}', (tester) async {
      await loadAppFonts(tester);
      final report = await checkScene(
        tester,
        () => PlayliftApp(look: look, reduced: false),
        editorWalk,
        size: phone.size,
        padding: padding,
        checkCost: true,
        allowCostlyOpacity: editorFades,
        idle: runsOn,
        allowResizedText: smallTexts,
        allowOverlap: overlap,
        sheet: sheetPath('editor_${look.name.toLowerCase()}_${phone.name}'),
      );
      expect(report.errors, isEmpty, reason: '$report');
      expect(report.clean, isTrue, reason: '$report');
    });
  }

  testWidgets('Editor with reduced motion', (tester) async {
    await loadAppFonts(tester);
    final report = await checkScene(
      tester,
      () => const PlayliftApp(reduced: true),
      editorWalk,
      size: phone.size,
      padding: padding,
      allowOverlap: overlap,
      sheet: sheetPath('editor_calm'),
    );
    expectCalm(report);
  });

  for (final (look, calm) in [
    for (final look in looks) (look, false),
    (looks.first, true),
  ]) {
    final name = calm ? 'calm' : look.name.toLowerCase();
    testWidgets('An exercise of your own, $name', (tester) async {
      await loadAppFonts(tester);
      final report = await checkScene(
        tester,
        () => PlayliftApp(look: look, reduced: calm),
        ownWalk,
        size: phone.size,
        padding: padding,
        checkCost: !calm,
        allowResizedText: smallTexts,
        allowCostlyOpacity: editorFades,
        idle: runsOn,
        allowOverlap: overlap,
        sheet: sheetPath('own_$name'),
      );
      if (calm) return expectCalm(report);
      expect(report.errors, isEmpty, reason: '$report');
      expect(report.clean, isTrue, reason: '$report');
    });
  }

  testWidgets('Editor reel renders the same twice', (tester) async {
    await loadAppFonts(tester);
    final paths = reelPaths('editor');
    try {
      final report = await renderReel(
        tester,
        () => const PlayliftApp(reduced: false),
        script: editorReel,
        fps: reelAsked ? 30 : 10,
        out: paths.out,
        verify: true,
        size: phone.size,
        padding: padding,
        mp4: paths.mp4,
        sheet: paths.sheet,
        sheetFrames: 16,
      );
      expect(report.errors, isEmpty, reason: '$report');
      expect(report.same, isTrue, reason: '$report');
      expect(report.clean, isTrue, reason: '$report');
    } finally {
      paths.temp?.deleteSync(recursive: true);
    }
  });
}
