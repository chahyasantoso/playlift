import 'package:gerak_flutter/testing.dart';

import 'library_tests.dart';

/// A walk through the editor: a fling turns the drum to its end, where the blank cover makes a new
/// workout and flies into the editor. A name idea types itself in letter by letter, the cover
/// turns over to its next colour, and Add's sheet drops in three exercises and goes down with
/// Done. Pull-up gets more reps, Face pull is lifted and dragged to the top, and Seated row is
/// swiped away. Save flies the new album
/// home to the front of the drum. Held, it shows Edit, which opens it again; a change and Close
/// ask whether to discard it, and Discard flies it home unchanged.
final editorWalk = SceneScript.parse('''{"steps": [
  {"wait": 1600},
  {"frame": "opened"},
  {"drag": {"key": "cover flow"}, "by": [-900, 0], "ms": 220},
  {"wait": 900},
  {"drag": {"key": "cover flow"}, "by": [-900, 0], "ms": 220},
  {"wait": 1800},
  {"frame": "blank cover in front"},
  {"tap": {"key": "cover flow"}},
  {"wait": 400},
  {"frame": "flying into the editor"},
  {"wait": 1000},
  {"frame": "new album"},
  {"tap": {"key": "name idea Back day"}},
  {"wait": 1400},
  {"frame": "named"},
  {"tap": {"key": "editor cover"}},
  {"wait": 900},
  {"frame": "next colour"},
  {"tap": {"key": "add exercise"}},
  {"wait": 700},
  {"frame": "add sheet"},
  {"tap": {"key": "add pullup"}},
  {"wait": 450},
  {"tap": {"key": "add seatedrow"}},
  {"wait": 450},
  {"tap": {"key": "add facepull"}},
  {"wait": 900},
  {"frame": "three added"},
  {"tap": {"key": "add done"}},
  {"wait": 120},
  {"frame": "sheet going down"},
  {"wait": 580},
  {"tap": {"key": "pullup reps +"}},
  {"wait": 700},
  {"frame": "more reps"},
  {"drag": {"key": "track facepull"}, "by": [0, 0], "ms": 700},
  {"wait": 500},
  {"frame": "lifted"},
  {"drag": {"key": "tracks"}, "by": [0, -220], "ms": 700},
  {"wait": 900},
  {"frame": "moved to the top"},
  {"drag": {"key": "track seatedrow"}, "by": [-220, 0], "ms": 260},
  {"wait": 900},
  {"frame": "swiped away"},
  {"tap": {"key": "save workout"}},
  {"wait": 380},
  {"frame": "flying home"},
  {"wait": 1500},
  {"frame": "new album in front"},
  $holdCover,
  {"wait": 600},
  {"frame": "held with edit"},
  {"tap": {"key": "edit workout"}},
  {"wait": 1300},
  {"frame": "editing"},
  {"tap": {"key": "pullup sets +"}},
  {"wait": 500},
  {"tap": {"key": "editor back"}},
  {"wait": 600},
  {"frame": "discard asked"},
  {"tap": {"key": "discard"}},
  {"wait": 2600},
  {"frame": "back unchanged"}
]}''');

/// The editor's reel: the drum turns to the blank cover, which flies into the editor; a name types
/// itself in, the cover turns over twice, three exercises drop in from Add's sheet, which is
/// pulled down, reps and rest go up, one track is dragged to the top and another swiped away, and
/// Save flies the album home to the front as Moko cheers.
final editorReel = SceneScript.parse('''{"steps": [
  {"wait": 1200},
  {"drag": {"key": "cover flow"}, "by": [-900, 0], "ms": 240},
  {"wait": 900},
  {"drag": {"key": "cover flow"}, "by": [-900, 0], "ms": 240},
  {"wait": 900},
  {"drag": {"key": "cover flow"}, "by": [-900, 0], "ms": 240},
  {"wait": 1700},
  {"tap": {"key": "cover flow"}},
  {"wait": 1500},
  {"tap": {"key": "name idea Back day"}},
  {"wait": 1500},
  {"tap": {"key": "editor cover"}},
  {"wait": 900},
  {"tap": {"key": "editor cover"}},
  {"wait": 1000},
  {"tap": {"key": "add exercise"}},
  {"wait": 900},
  {"tap": {"key": "add pullup"}},
  {"wait": 600},
  {"tap": {"key": "add seatedrow"}},
  {"wait": 600},
  {"tap": {"key": "add facepull"}},
  {"wait": 1000},
  {"drag": {"key": "add done"}, "by": [0, 520], "ms": 300},
  {"wait": 900},
  {"tap": {"key": "pullup reps +"}},
  {"wait": 350},
  {"tap": {"key": "pullup reps +"}},
  {"wait": 350},
  {"tap": {"key": "facepull rest +"}},
  {"wait": 900},
  {"drag": {"key": "track facepull"}, "by": [0, 0], "ms": 700},
  {"wait": 500},
  {"drag": {"key": "tracks"}, "by": [0, -220], "ms": 900},
  {"wait": 1100},
  {"drag": {"key": "track seatedrow"}, "by": [-220, 0], "ms": 300},
  {"wait": 1200},
  {"tap": {"key": "save workout"}},
  {"wait": 2600}
]}''');

/// What may rest over the editor's text: the Library and its Moko stay behind it.
const editorOverlap = {
  'editor page',
  'add row',
  'add row in',
  // The editor page is opaque over the Library, and the rows live in a list that clips them
  // under its header; the check sees through both.
  'editor cover',
  'row',
  'row slide',
  'roll in',
  'name ideas',
};
