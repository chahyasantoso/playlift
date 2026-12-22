import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:playlift/src/features/moko/domain/moko_stage.dart';
import 'package:playlift/src/features/moko/ui/moko_art.dart';

/// Phones to check on, in logical px, with the status bar's and the home bar's room.
const phones = [
  (name: 'small', size: Size(360, 800), top: 24.0, bottom: 16.0),
  (name: 'phone', size: Size(390, 844), top: 47.0, bottom: 34.0),
  (name: 'large', size: Size(430, 932), top: 59.0, bottom: 34.0),
];

/// Contact sheets are written to build/sheets only when asked for, with
/// `--dart-define=SHEETS=true`.
const sheetsAsked = bool.fromEnvironment('SHEETS');

/// [name]'s sheet path in build/sheets, or null when no sheets were asked for.
String? sheetPath(String name) => sheetsAsked ? 'build/sheets/$name.png' : null;

/// The reel is written to build/reel, as an MP4 too, only when asked for, with
/// `--dart-define=REEL=true`; otherwise it renders to a folder that is thrown away, and is only
/// checked to draw the same frames twice.
const reelAsked = bool.fromEnvironment('REEL');

/// [count] taps on [key], [gap] ms apart.
String taps(String key, int count, {int gap = 160}) =>
    [for (var i = 0; i < count; i++) '{"tap": {"key": "$key"}}, {"wait": $gap}']
        .join(', ');

/// Drags round the rest ring to skip nearly all of the rest.
const skipRest = '{"drag": {"key": "rest ring"}, "by": [-8, -60], "ms": 400}';

/// A walk through a workout on Now playing: it opens on Play, − takes the set to 10 reps, Play
/// starts it and Undo takes Play back. Play again, and six seconds in Done logs the set and the
/// rest ring starts. + adds 10 seconds of rest, Undo takes the set back (it plays on), Done logs
/// it again, the ring is dragged round and the next set plays by itself. The queue opens, Hammer
/// curl is swiped to the end, Cable pushdown is picked and the plate turns over to it, waiting on
/// Play. Log 12 logs a set done already, − cuts the rest to 10 seconds, it runs out and the next
/// set plays, and the look switches from the menu.
final playWalk = SceneScript.parse('''{"steps": [
  {"wait": 1600},
  {"frame": "opened"},
  ${taps('minus', 2)},
  {"wait": 400},
  {"frame": "ten reps"},
  {"tap": {"key": "play"}},
  {"wait": 2200},
  {"frame": "lifting"},
  {"tap": {"key": "undo"}},
  {"wait": 700},
  {"frame": "play taken back"},
  {"tap": {"key": "play"}},
  {"wait": 6300},
  {"frame": "six seconds in"},
  {"tap": {"key": "done"}},
  {"wait": 900},
  {"frame": "resting"},
  {"tap": {"key": "plus"}},
  {"wait": 500},
  {"frame": "more rest"},
  {"tap": {"key": "undo"}},
  {"wait": 900},
  {"frame": "set taken back"},
  {"tap": {"key": "done"}},
  {"wait": 1500},
  $skipRest,
  {"wait": 300},
  {"frame": "rest skipped"},
  {"wait": 1200},
  {"frame": "next set plays"},
  {"tap": {"key": "up next"}},
  {"wait": 900},
  {"frame": "queue"},
  {"drag": {"key": "queue card hammer"}, "by": [140, 0], "ms": 260},
  {"wait": 1100},
  {"frame": "hammer to the end"},
  {"tap": {"key": "queue card pushdown"}},
  {"wait": 350},
  {"frame": "turning over"},
  {"wait": 1200},
  {"frame": "pushdown waits on play"},
  {"tap": {"key": "log"}},
  {"wait": 4000},
  ${taps('minus', 2)},
  {"wait": 500},
  {"frame": "rest cut to ten seconds"},
  {"wait": 10500},
  {"frame": "rest ran out, next set plays"},
  {"tap": {"key": "menu"}},
  {"wait": 500},
  {"tap": {"key": "menu look"}},
  {"wait": 900},
  {"frame": "look switched"}
]}''');

/// A walk that finishes Bicep curl and opens the queue, to see each kind of row: Log logs the
/// first set done already, the next two play after their rests and Done logs them, and Hammer curl
/// comes up waiting on Play. The queue opens with Hammer curl playing, two up next and Bicep curl
/// done. Cable pushdown is picked from the queue, and the queue opens again.
final queueWalk = SceneScript.parse('''{"steps": [
  {"wait": 1600},
  {"tap": {"key": "log"}},
  {"wait": 1500},
  $skipRest,
  {"wait": 1800},
  {"tap": {"key": "done"}},
  {"wait": 1500},
  $skipRest,
  {"wait": 1800},
  {"tap": {"key": "done"}},
  {"wait": 2500},
  {"frame": "curl finished"},
  {"tap": {"key": "up next"}},
  {"wait": 1200},
  {"frame": "queue with one done"},
  {"tap": {"key": "queue card pushdown"}},
  {"wait": 1600},
  {"tap": {"key": "up next"}},
  {"wait": 1200},
  {"frame": "queue again"}
]}''');

/// The reel: three sets of Bicep curl as the user does them. Play starts the first and Done logs
/// it; after each rest the next set plays by itself. The second is trimmed to 10 reps, taken back
/// and logged again at 12. After the last set's rest Hammer curl comes up, waiting on Play. Then
/// the queue: Cable pushdown is busy and goes to the end, Dips is picked and a set done already is
/// logged with Log, the look switches, and the next set of Dips plays by itself.
final reelWalk = SceneScript.parse('''{"steps": [
  {"wait": 1600},
  {"tap": {"key": "play"}},
  {"wait": 6000},
  {"tap": {"key": "done"}},
  {"wait": 2500},
  $skipRest,
  {"wait": 1500},
  ${taps('minus', 2, gap: 300)},
  {"wait": 4000},
  {"tap": {"key": "done"}},
  {"wait": 1500},
  {"tap": {"key": "undo"}},
  {"wait": 1000},
  ${taps('plus', 2, gap: 300)},
  {"wait": 2500},
  {"tap": {"key": "done"}},
  {"wait": 2500},
  $skipRest,
  {"wait": 5500},
  {"tap": {"key": "done"}},
  {"wait": 2500},
  $skipRest,
  {"wait": 2000},
  {"tap": {"key": "up next"}},
  {"wait": 1400},
  {"drag": {"key": "queue card pushdown"}, "by": [150, 0], "ms": 300},
  {"wait": 1400},
  {"tap": {"key": "queue card dips"}},
  {"wait": 1800},
  {"tap": {"key": "log"}},
  {"wait": 4500},
  {"tap": {"key": "menu"}},
  {"wait": 600},
  {"tap": {"key": "menu look"}},
  {"wait": 1200},
  $skipRest,
  {"wait": 5000},
  {"tap": {"key": "done"}},
  {"wait": 2500}
]}''');

/// What may rest over Now playing's text: the queue's sheet and its cards cover the player while
/// it is open (its scrim fades the player, which the overlap check does not see), and Moko
/// stands in front of the plate's lower edge, its label among it, on purpose.
const playOverlap = {
  'guide layer',
  'guide caption',
  'guide ghost',
  'guide finger',
  'switch bar',
  'later swipe',
  'later left',
  'later right',
  'queue behind',
  'queue row 0',
  'queue row 1',
  'queue row 2',
  'queue row 3',
  'queue row 0 in',
  'queue row 1 in',
  'queue row 2 in',
  'queue row 3 in',
  'queue row 0 swipe',
  'queue row 1 swipe',
  'queue row 2 swipe',
  'queue row 3 swipe',
  'moko body',
  'moko eyes',
  'moko form',
  'evolve rig',
  'evolve turn',
  'evolve flash',
  'moko bar',
  'moko hand L',
  'moko hand R',
  'moko upper L',
  'moko upper R',
  'moko lower L',
  'moko lower R',
};

/// Big fades the frame-cost check lets through: the pages crossing over as a trip goes, and the
/// controls giving way to Done's panel. Each is short and plays once. (The Library's page also
/// counts while another page covers it, though it isn't drawn then: gerak-feedback 20.)
const pageFades = {
  'library page',
  'player page',
  'editor page',
  'play parts',
  'done panel',
};

/// What may still run when a walk ends in the middle of a set or a rest. (The set clock, the
/// hold's time and the rest ring count even once their timelines are gone: gerak-feedback 21.)
const runsOn = {
  'plate spin',
  'set time',
  'set clock',
  'hold time',
  'rest ring',
};

/// Checks a walk with reduced motion: clean, but for a sheet's rows, which take their new places in
/// one step when the list changes, as nothing glides.
void expectCalm(SceneReport report) {
  expect(report.errors, isEmpty, reason: '$report');
  expect(report.findings, isEmpty, reason: '$report');
  expect(
    report.jumps,
    everyElement(anyOf(startsWith('add row'), startsWith('queue row'))),
    reason: '$report',
  );
}

/// Gives a throwaway folder for a reel that was not asked for, and the paths to write to.
({String out, String? mp4, String? sheet, Directory? temp}) reelPaths(
  String name,
) {
  final temp = reelAsked ? null : Directory.systemTemp.createTempSync('reel');
  return (
    out: temp?.path ?? 'build/reel/$name',
    mp4: reelAsked ? 'build/reel/$name.mp4' : null,
    sheet: reelAsked ? 'build/reel/$name.png' : null,
    temp: temp,
  );
}

var _antonLoaded = false;

/// Loads the app's own Anton and Moko's pictures, so sheets and reels show the Player look's real letters; the
/// checks load Roboto themselves.
Future<void> loadAppFonts(WidgetTester tester) async {
  if (_antonLoaded) return;
  await tester.runAsync(() async {
    final loader = FontLoader('Anton')
      ..addFont(
        Future.value(
          ByteData.sublistView(
            File('assets/fonts/Anton-Regular.ttf').readAsBytesSync(),
          ),
        ),
      );
    await loader.load();
    // Moko's pictures, from the files on disk, decoded before any frame needs them.
    Future<ByteData> bytes(String path) async =>
        ByteData.sublistView(File(path).readAsBytesSync());
    await MokoArt.loadAll(bytes: bytes);
    for (final stage in MokoStage.values) {
      await MokoArt.loadTurn(stage, bytes: bytes);
    }
  });
  _antonLoaded = true;
}
