import 'package:gerak_flutter/testing.dart';

/// Holds the front cover until it lifts, with no move: a long press.
const holdCover = '{"drag": {"key": "cover flow"}, "by": [0, 0], "ms": 700}';

/// A walk through the Library: it opens on Arm day; a drag turns the drum one place to Leg day, a
/// fling carries it on, and a slow drag brings it back to Leg day. A long press lifts Leg day, and
/// a drag moves it one place along, Push gliding past, and puts it down. A tap on the front cover
/// opens it in Now playing, back returns to the Library, and the look switches from the menu.
final libraryWalk = SceneScript.parse('''{"steps": [
  {"wait": 1600},
  {"frame": "opened"},
  {"drag": {"key": "cover flow"}, "by": [-190, 0], "ms": 320},
  {"wait": 1100},
  {"frame": "leg day"},
  {"drag": {"key": "cover flow"}, "by": [-160, 0], "ms": 120},
  {"wait": 1300},
  {"frame": "flung on"},
  {"drag": {"key": "cover flow"}, "by": [190, 0], "ms": 500},
  {"wait": 1100},
  {"frame": "back to leg day"},
  $holdCover,
  {"wait": 500},
  {"frame": "lifted"},
  {"drag": {"key": "cover flow"}, "by": [200, 0], "ms": 500},
  {"wait": 1200},
  {"frame": "moved along and put down"},
  {"tap": {"key": "cover flow"}},
  {"wait": 1400},
  {"frame": "opened leg day"},
  {"tap": {"key": "back"}},
  {"wait": 900},
  {"frame": "back in the library"},
  {"tap": {"key": "menu"}},
  {"wait": 500},
  {"tap": {"key": "menu look"}},
  {"wait": 1200},
  {"frame": "look switched"}
]}''');

/// The Library's reel: a drag turns to Leg day, a fling carries the drum to Core and a drag brings
/// it back to Pull, Moko watching them go by. Pull is lifted, moved two places along and put down;
/// a fling goes back to Arm day, which opens in Now playing and comes back.
final libraryReel = SceneScript.parse('''{"steps": [
  {"wait": 1500},
  {"drag": {"key": "cover flow"}, "by": [-190, 0], "ms": 420},
  {"wait": 1200},
  {"drag": {"key": "cover flow"}, "by": [-200, 0], "ms": 140},
  {"wait": 1600},
  {"drag": {"key": "cover flow"}, "by": [190, 0], "ms": 380},
  {"wait": 1400},
  $holdCover,
  {"wait": 700},
  {"drag": {"key": "cover flow"}, "by": [-400, 0], "ms": 1100},
  {"wait": 1600},
  {"drag": {"key": "cover flow"}, "by": [380, 0], "ms": 300},
  {"wait": 1600},
  {"tap": {"key": "cover flow"}},
  {"wait": 2000},
  {"tap": {"key": "back"}},
  {"wait": 1500}
]}''');

/// What may rest over the Library's text: Moko stands on its stage, its parts over each other.
const libraryOverlap = {
  'moko body',
  'moko bar',
  'moko hand L',
  'moko hand R',
  'moko upper L',
  'moko upper R',
  'moko lower L',
  'moko lower R',
};
