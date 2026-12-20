import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:playlift/app.dart';

import 'support/every_frame.dart';

import 'package:playlift/src/look/looks.dart';

import 'support/history_tests.dart';
import 'support/library_tests.dart';
import 'support/player_tests.dart';

void main() {
  final phone = phones[1];
  final padding = EdgeInsets.only(top: phone.top, bottom: phone.bottom);

  for (final look in looks) {
    testWidgets('Library in ${look.name}, ${phone.name}', (tester) async {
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
        libraryWalk,
        size: phone.size,
        padding: padding,
        allowOverlap: {
          ...libraryOverlap,
          ...playOverlap,
          ...tripOverlap,
          ...recentOverlap,
        },
        sheet: sheetPath('library_${look.name.toLowerCase()}_${phone.name}'),
      );
      expect(report.errors, isEmpty, reason: '$report');
      expect(report.clean, isTrue, reason: '$report');
    });
  }

  testWidgets('Library with reduced motion', (tester) async {
    await loadAppFonts(tester);
    final report = await checkScene(
      tester,
      () => EveryFrame(
        child: PlayliftApp(reduced: true, history: seededHistory()),
      ),
      libraryWalk,
      size: phone.size,
      padding: padding,
      allowOverlap: {
        ...libraryOverlap,
        ...playOverlap,
        ...tripOverlap,
        ...recentOverlap,
      },
      sheet: sheetPath('library_calm'),
    );
    expect(report.errors, isEmpty, reason: '$report');
    expect(report.clean, isTrue, reason: '$report');
  });

  testWidgets('Library reel renders the same twice', (tester) async {
    await loadAppFonts(tester);
    final paths = reelPaths('library');
    try {
      final report = await renderReel(
        tester,
        () => EveryFrame(
          child: PlayliftApp(reduced: false, history: seededHistory()),
        ),
        script: libraryReel,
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
