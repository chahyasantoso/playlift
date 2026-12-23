import 'package:gerak_flutter/testing.dart';

import 'library_tests.dart';
import 'player_tests.dart';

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
  {"drag": {"key": "add list"}, "by": [0, -320], "ms": 300},
  {"wait": 500},
  {"tap": {"key": "add pullup"}},
  {"wait": 450},
  {"drag": {"key": "add list"}, "by": [0, -90], "ms": 200},
  {"wait": 300},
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

/// A walk through making an exercise of your own: from a new workout's Add sheet the blank track
/// opens, a name idea types itself in and it gets more reps; Add drops it into the tracks and
/// keeps it under Yours, ticked. The blank track opens and shuts again. The pencil opens it to
/// change, Remove takes it off the list, and Undo brings it back; the sheet is pulled down with
/// the form open, and goes down with it.
final ownWalk = SceneScript.parse('''{"steps": [
  {"wait": 1600},
  {"drag": {"key": "cover flow"}, "by": [-900, 0], "ms": 220},
  {"wait": 900},
  {"drag": {"key": "cover flow"}, "by": [-900, 0], "ms": 220},
  {"wait": 1800},
  {"tap": {"key": "cover flow"}},
  {"wait": 1400},
  {"tap": {"key": "name idea Upper"}},
  {"wait": 1000},
  {"tap": {"key": "add exercise"}},
  {"wait": 900},
  {"frame": "add sheet"},
  {"tap": {"key": "add bench"}},
  {"wait": 700},
  {"tap": {"key": "new exercise"}},
  {"wait": 90},
  {"frame": "opening"},
  {"wait": 700},
  {"frame": "a blank track"},
  {"tap": {"key": "exercise idea Hip thrust"}},
  {"wait": 1500},
  {"tap": {"key": "form reps +"}},
  {"wait": 500},
  {"frame": "named"},
  {"tap": {"key": "form keep"}},
  {"wait": 120},
  {"frame": "dropping in"},
  {"wait": 900},
  {"frame": "kept in yours"},
  {"tap": {"key": "new exercise"}},
  {"wait": 700},
  {"tap": {"key": "form back"}},
  {"wait": 700},
  {"tap": {"key": "edit own1"}},
  {"wait": 800},
  {"frame": "changing it"},
  {"tap": {"key": "remove exercise"}},
  {"wait": 900},
  {"frame": "removed"},
  {"tap": {"key": "undo remove exercise"}},
  {"wait": 900},
  {"frame": "undone"},
  {"tap": {"key": "edit own1"}},
  {"wait": 700},
  {"drag": {"key": "form keep"}, "by": [0, 520], "ms": 300},
  {"wait": 900},
  {"frame": "in the tracks"},
  {"tap": {"key": "save workout"}},
  {"wait": 2200},
  {"frame": "saved"}
]}''');

/// A walk through making an exercise counted in time: a new workout, the blank track opens, Time is
/// picked (and Reps, and Time again, before the first has settled), an idea types itself in, the hold
/// goes up, and it drops into the tracks, where its time goes up too.
final timedWalk = SceneScript.parse('''{"steps": [
  {"wait": 1600},
  {"drag": {"key": "cover flow"}, "by": [-900, 0], "ms": 220},
  {"wait": 900},
  {"drag": {"key": "cover flow"}, "by": [-900, 0], "ms": 220},
  {"wait": 1800},
  {"tap": {"key": "cover flow"}},
  {"wait": 1400},
  {"tap": {"key": "name idea Upper"}},
  {"wait": 1000},
  {"tap": {"key": "add exercise"}},
  {"wait": 900},
  {"tap": {"key": "new exercise"}},
  {"wait": 800},
  {"frame": "counted in reps"},
  {"tap": {"key": "count in time"}},
  {"wait": 120},
  {"tap": {"key": "count in reps"}},
  {"wait": 90},
  {"tap": {"key": "count in time"}},
  {"wait": 600},
  {"frame": "counted in time"},
  {"tap": {"key": "exercise idea Side plank"}},
  {"wait": 1500},
  {"tap": {"key": "form time +"}},
  {"wait": 500},
  {"frame": "named"},
  {"tap": {"key": "form keep"}},
  {"wait": 1000},
  {"frame": "kept in yours"},
  {"tap": {"key": "edit own1"}},
  {"wait": 800},
  {"frame": "changing it"},
  {"drag": {"key": "form keep"}, "by": [0, 520], "ms": 300},
  {"wait": 900},
  {"tap": {"key": "own1 time +"}},
  {"wait": 500},
  {"frame": "in the tracks"}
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
  {"drag": {"key": "add list"}, "by": [0, -320], "ms": 800},
  {"wait": 500},
  {"tap": {"key": "add pullup"}},
  {"wait": 600},
  {"drag": {"key": "add list"}, "by": [0, -90], "ms": 600},
  {"wait": 300},
  {"tap": {"key": "add seatedrow"}},
  {"wait": 600},
  {"drag": {"key": "add list"}, "by": [0, -70], "ms": 600},
  {"wait": 300},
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
  // Add's sheet: the list gives way to the open blank track in the same place, and Undo lies over
  // the list's end.
  'blank track',
  'add list',
  'under form',
  'own undo bar',
};

/// Big fades the frame-cost check lets through in the editor, each short and played once: the
/// blank track and what lies under its form coming in as Add's sheet rises, and the list giving
/// way to the form as it opens.
const editorFades = {
  ...pageFades,
  'add row in',
  'add list',
  'blank track',
  'under form',
};
