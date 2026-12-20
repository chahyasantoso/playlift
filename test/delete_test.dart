import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:playlift/app.dart';

import 'support/every_frame.dart';

import 'package:playlift/src/state/workout_store.dart';

import 'support/history_tests.dart';
import 'support/library_tests.dart';
import 'support/player_tests.dart';

/// Deleting a workout: Arm day is held, Delete asks once and deletes it; its cover falls off the
/// drum and the others close the gap, and Undo brings it back. Then it is deleted again, and the
/// Undo bar goes on its own.
final deleteWalk = SceneScript.parse('''{"steps": [
  {"wait": 1600},
  {"frame": "opened"},
  $holdCover,
  {"wait": 500},
  {"frame": "held"},
  {"tap": {"key": "delete workout"}},
  {"wait": 400},
  {"frame": "asks to be sure"},
  {"tap": {"key": "confirm delete"}},
  {"wait": 300},
  {"frame": "falling"},
  {"wait": 1000},
  {"frame": "gap closed"},
  {"tap": {"key": "undo delete"}},
  {"wait": 300},
  {"frame": "rising back"},
  {"wait": 1200},
  {"frame": "back"},
  $holdCover,
  {"wait": 500},
  {"tap": {"key": "delete workout"}},
  {"wait": 300},
  {"tap": {"key": "confirm delete"}},
  {"wait": 6000},
  {"frame": "undo gone"}
]}''');

/// The Undo bar and the buttons over a held cover may rest over the Library's text.
const deleteOverlap = {'undo bar', 'edit button'};

void main() {
  final phone = phones[1];
  final padding = EdgeInsets.only(top: phone.top, bottom: phone.bottom);

  for (final calm in [false, true]) {
    testWidgets('Delete a workout${calm ? ', reduced motion' : ''}', (
      tester,
    ) async {
      await loadAppFonts(tester);
      late WorkoutStore store;
      final report = await checkScene(
        tester,
        () {
          store = WorkoutStore();
          return EveryFrame(
            child: PlayliftApp(
              reduced: calm,
              store: store,
              history: seededHistory(),
            ),
          );
        },
        deleteWalk,
        size: phone.size,
        padding: padding,
        allowOverlap: {
          ...libraryOverlap,
          ...playOverlap,
          ...tripOverlap,
          ...recentOverlap,
          ...deleteOverlap,
        },
        sheet: sheetPath(calm ? 'delete_calm' : 'delete'),
      );
      expect(report.errors, isEmpty, reason: '$report');
      expect(report.clean, isTrue, reason: '$report');
      expect(store.order, isNot(contains('arm')));
      expect(store.isRemoved('arm'), isTrue);
    });
  }

  testWidgets('Delete reel renders the same twice', (tester) async {
    final phone = phones[1];
    await loadAppFonts(tester);
    final paths = reelPaths('delete');
    try {
      final report = await renderReel(
        tester,
        () => EveryFrame(
          child: PlayliftApp(reduced: false, history: seededHistory()),
        ),
        script: deleteWalk,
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
