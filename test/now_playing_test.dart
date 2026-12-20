import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:playlift/app.dart';

import 'support/every_frame.dart';

import 'package:playlift/src/look/looks.dart';

import 'support/player_tests.dart';

void main() {
  for (final look in looks) {
    // One phone is enough for each look (the user's call, Dec 17); the others stay in
    // [phones] for a fuller check.
    for (final phone in [phones[1]]) {
      testWidgets('Now playing in ${look.name}, ${phone.name}', (tester) async {
        await loadAppFonts(tester);
        final report = await checkScene(
          tester,
          () => EveryFrame(
            child: PlayliftApp(look: look, reduced: false, open: 'arm'),
          ),
          playWalk,
          size: phone.size,
          padding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
          allowOverlap: playOverlap,
          sheet: sheetPath(
            'now_playing_${look.name.toLowerCase()}_${phone.name}',
          ),
        );
        expect(report.errors, isEmpty, reason: '$report');
        expect(report.clean, isTrue, reason: '$report');
      });
    }
  }

  testWidgets('Now playing with reduced motion', (tester) async {
    final phone = phones[1];
    await loadAppFonts(tester);
    final report = await checkScene(
      tester,
      () => EveryFrame(child: const PlayliftApp(reduced: true, open: 'arm')),
      playWalk,
      size: phone.size,
      padding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
      allowOverlap: playOverlap,
      sheet: sheetPath('now_playing_calm'),
    );
    expect(report.errors, isEmpty, reason: '$report');
    expect(report.clean, isTrue, reason: '$report');
  });

  testWidgets('Now playing reel renders the same twice', (tester) async {
    final phone = phones[1];
    await loadAppFonts(tester);
    final paths = reelPaths('now_playing');
    try {
      final report = await renderReel(
        tester,
        () => EveryFrame(child: const PlayliftApp(reduced: false, open: 'arm')),
        script: reelWalk,
        fps: reelAsked ? 30 : 10,
        out: paths.out,
        verify: true,
        size: phone.size,
        padding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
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
