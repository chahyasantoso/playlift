import 'package:gerak_flutter/testing.dart';

import 'player_tests.dart';

/// A whole trip, as the user would take it: the Library turns to Leg day and its cover flies onto
/// the plate. Two sets of Squat: Play, Done, the rest skipped, the next set playing by itself and
/// logged. The leg press is busy, so it goes to the end of the queue and Walking lunge is picked;
/// a set done already is logged, the rest skipped and the next set logged with Done. End workout
/// plays Done: the stats roll in over confetti and Moko reaches a new level. Back to Library flies
/// the cover home, where Leg day is now the newest album, first on the shelf.
final doneWalk = SceneScript.parse('''{"steps": [
  {"wait": 1500},
  {"frame": "library"},
  {"drag": {"key": "cover flow"}, "by": [-190, 0], "ms": 320},
  {"wait": 1100},
  {"tap": {"key": "cover flow"}},
  {"wait": 1500},
  {"frame": "leg day open"},
  {"tap": {"key": "play"}},
  {"wait": 3300},
  {"tap": {"key": "done"}},
  {"wait": 1500},
  $skipRest,
  {"wait": 1500},
  {"frame": "second set plays"},
  {"wait": 1500},
  {"tap": {"key": "done"}},
  {"wait": 1500},
  $skipRest,
  {"wait": 1200},
  {"tap": {"key": "up next"}},
  {"wait": 900},
  {"drag": {"key": "queue card press"}, "by": [140, 0], "ms": 260},
  {"wait": 1100},
  {"frame": "leg press busy, to the end"},
  {"tap": {"key": "queue card lunge"}},
  {"wait": 1600},
  {"tap": {"key": "log"}},
  {"wait": 1500},
  $skipRest,
  {"wait": 2500},
  {"tap": {"key": "done"}},
  {"wait": 1200},
  {"frame": "lunge resting"},
  {"tap": {"key": "menu"}},
  {"wait": 500},
  {"tap": {"key": "menu end"}},
  {"wait": 800},
  {"frame": "stats rolling in"},
  {"wait": 1400},
  {"frame": "level up"},
  {"wait": 2000},
  {"frame": "done"},
  {"tap": {"key": "done back"}},
  {"wait": 400},
  {"frame": "flying home"},
  {"wait": 2800},
  {"frame": "newest album"},
  {"wait": 3000},
  {"frame": "settled"}
]}''');

/// The reel: the same trip, a little slower.
final doneReel = SceneScript.parse('''{"steps": [
  {"wait": 1500},
  {"drag": {"key": "cover flow"}, "by": [-190, 0], "ms": 380},
  {"wait": 1300},
  {"tap": {"key": "cover flow"}},
  {"wait": 1900},
  {"tap": {"key": "play"}},
  {"wait": 3500},
  {"tap": {"key": "done"}},
  {"wait": 2000},
  $skipRest,
  {"wait": 3500},
  {"tap": {"key": "done"}},
  {"wait": 1800},
  $skipRest,
  {"wait": 1400},
  {"tap": {"key": "up next"}},
  {"wait": 1200},
  {"drag": {"key": "queue card press"}, "by": [150, 0], "ms": 300},
  {"wait": 1300},
  {"tap": {"key": "queue card lunge"}},
  {"wait": 1800},
  {"tap": {"key": "log"}},
  {"wait": 1800},
  $skipRest,
  {"wait": 3000},
  {"tap": {"key": "done"}},
  {"wait": 1500},
  {"tap": {"key": "menu"}},
  {"wait": 600},
  {"tap": {"key": "menu end"}},
  {"wait": 4500},
  {"tap": {"key": "done back"}},
  {"wait": 2500}
]}''');

/// What may rest over text on Done: Moko's glow and the confetti pass over the page on purpose,
/// and the Done panel takes the controls' place as they fade.
/// Done's panel, the faded controls and the set clock all rest over the Library's text, which
/// stays laid out (unseen) under Now playing, as the player page does in the trip.
const doneOverlap = {
  'confetti',
  'moko glow',
  'done panel',
  'play parts',
  'done button',
  'set time',
  'done stat 0',
  'done stat 1',
  'done stat 2',
  'done stat 3',
  'level bar',
  'level badge',
  'level glow',
  'done back',
  'roll in',
};
