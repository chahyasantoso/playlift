import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:playlift/app.dart';

import 'support/every_frame.dart';

import 'package:playlift/src/state/feel.dart';
import 'package:playlift/src/state/workout_store.dart';

import 'support/player_tests.dart';

/// The first run of Now playing: the guide plays over it (a ghost finger taps Play, then Done,
/// the rest ring fills and the next set plays), waits on its last caption, and a tap closes it.
/// Then Play and Done for real, the click switched off from the menu, and the guide played again
/// from the menu and closed early.
final guideWalk = SceneScript.parse('''{"steps": [
  {"wait": 1400},
  {"frame": "guide starts"},
  {"wait": 1100},
  {"frame": "finger taps play"},
  {"wait": 1700},
  {"frame": "finger taps done"},
  {"wait": 1600},
  {"frame": "rest fills"},
  {"wait": 2000},
  {"frame": "last caption"},
  {"tap": {"key": "guide"}},
  {"wait": 900},
  {"frame": "guide closed"},
  {"tap": {"key": "play"}},
  {"wait": 1500},
  {"tap": {"key": "done"}},
  {"wait": 900},
  {"frame": "set logged"},
  {"tap": {"key": "menu"}},
  {"wait": 500},
  {"tap": {"key": "menu sound"}},
  {"wait": 600},
  {"tap": {"key": "menu"}},
  {"wait": 500},
  {"tap": {"key": "menu guide"}},
  {"wait": 2200},
  {"frame": "guide again"},
  {"tap": {"key": "guide"}},
  {"wait": 900},
  {"frame": "closed early"}
]}''');

void main() {
  for (final calm in [false, true]) {
    testWidgets('First-run guide${calm ? ', reduced motion' : ''}', (
      tester,
    ) async {
      final phone = phones[1];
      await loadAppFonts(tester);
      late Feel feel;
      final saver = MemorySaver();
      final report = await checkScene(
        tester,
        () {
          feel = Feel(saver: saver);
          return EveryFrame(
            child: PlayliftApp(reduced: calm, open: 'arm', feel: feel),
          );
        },
        guideWalk,
        size: phone.size,
        padding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
        allowOverlap: playOverlap,
        sheet: sheetPath(calm ? 'guide_calm' : 'guide'),
      );
      expect(report.errors, isEmpty, reason: '$report');
      expect(report.clean, isTrue, reason: '$report');

      // Seen once, it is remembered, and the click was switched off from the menu.
      expect(feel.guided, isTrue);
      expect(feel.sound, isFalse);
      final kept = await Feel.load(saver);
      expect(kept.guided, isTrue);
      expect(kept.sound, isFalse);

      // The real Play and Done buzzed and clicked; the guide's ghost taps did neither.
      final heard = (feel.out as RecordedFeel).heard;
      expect(heard.take(4), [
        'buzz play',
        'click up',
        'buzz done',
        'click down',
      ]);
    });
  }

  testWidgets('Guide reel renders the same twice', (tester) async {
    final phone = phones[1];
    await loadAppFonts(tester);
    final paths = reelPaths('guide');
    try {
      final report = await renderReel(
        tester,
        () => EveryFrame(
          child: PlayliftApp(
            reduced: false,
            open: 'arm',
            feel: Feel(saver: MemorySaver()),
          ),
        ),
        script: guideWalk,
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
