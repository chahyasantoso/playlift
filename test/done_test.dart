import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:playlift/app.dart';

import 'support/every_frame.dart';

import 'package:playlift/src/look/looks.dart';

import 'support/done_tests.dart';
import 'support/history_tests.dart';
import 'support/library_tests.dart';
import 'support/player_tests.dart';

void main() {
  final phone = phones[1];
  final padding = EdgeInsets.only(top: phone.top, bottom: phone.bottom);
  final overlap = {
    ...libraryOverlap,
    ...playOverlap,
    ...tripOverlap,
    ...doneOverlap,
    ...recentOverlap,
  };

  for (final look in looks) {
    testWidgets('A whole trip to Done in ${look.name}', (tester) async {
      await loadAppFonts(tester);
      final report = await checkScene(
        tester,
        () => EveryFrame(
          child: PlayliftApp(
            look: look,
            reduced: false,
            history: seededHistory(),
          ),
        ),
        doneWalk,
        size: phone.size,
        padding: padding,
        allowOverlap: overlap,
        sheet: sheetPath('done_${look.name.toLowerCase()}_${phone.name}'),
      );
      expect(report.errors, isEmpty, reason: '$report');
      expect(report.clean, isTrue, reason: '$report');
    });
  }

  testWidgets('A whole trip to Done with reduced motion', (tester) async {
    await loadAppFonts(tester);
    final report = await checkScene(
      tester,
      () => EveryFrame(
        child: PlayliftApp(reduced: true, history: seededHistory()),
      ),
      doneWalk,
      size: phone.size,
      padding: padding,
      allowOverlap: overlap,
      sheet: sheetPath('done_calm'),
    );
    expect(report.errors, isEmpty, reason: '$report');
    expect(report.clean, isTrue, reason: '$report');
  });

  testWidgets('Done reel renders the same twice', (tester) async {
    await loadAppFonts(tester);
    final paths = reelPaths('done');
    try {
      final report = await renderReel(
        tester,
        () => EveryFrame(
          child: PlayliftApp(reduced: false, history: seededHistory()),
        ),
        script: doneReel,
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
