# Playlift prototype: plan

Playlift is a workout tracker that feels like a modern music player, with a creature that grows
with you. A workout is an album, its exercises are the tracks, and doing a set is playing a track.
It is a show-off app for gerak on Flutter: every screen has rich transitions, micro interactions
and depth.

This file is the spec. Nothing gets built that is not in it. A new ask changes this file first,
then the code.

## Ground rules

- Portrait phones only (Android first, iOS should build). A Windows runner opens a 412x892
  phone-sized window for quick looks. No web, tablet, desktop or landscape layout.
- Material widgets on every screen, from `package:material_ui/material_ui.dart`, as in the shop
  example. State in a `ChangeNotifier` with provider; the state knows nothing about gerak.
- Same folders as the gerak-flutter examples: `domain/` (pure Dart), `state/`, `motion/` (pure
  motion files that import only `package:gerak`), `ui/`, and `app.dart` wiring.
- One gerak engine for the whole app, so things move between screens instead of cutting.
- Look: modular and switchable (see "Looks"). The first look is the "Player" direction picked on
  Dec 9: black, one orange accent, bold condensed type, the creature breaking out of its frame.
- Every move has a reduced motion version (`reducedMotion(context)`): cut or fade, never fly.
- No `Random()` in a move; scattered things use `seeded(seed)`.
- **Flutter owns the container, gerak owns the motion** (Dec 20, at the user's ask). Where
  Flutter has a real component for a piece of UI (a bottom sheet, a dialog, a page route), use
  it, so dragging, back, predictive back, screen readers and focus work as people expect. Then
  let gerak move what is inside and behind it, following the component's own animation
  (`routeValue`), finger included. Only what is Playlift's own (the cover flow, the plate, the
  cover's trip, Done) is pure gerak.

## Dependencies

- gerak, gerak_flutter (and later gerak_scene) as git dependencies on
  `github.com/chahyasantoso/gerak-flutter`, pinned to `9c5e246`, the newest `main` (the shop
  example and its six gerak improvements merged). Pub needs the same pin on both entries, so to move
  to a newer gerak, change the commit in both and run `flutter pub get`.
- To change gerak and Playlift together on the PC, a `pubspec_overrides.yaml` (not committed)
  points the three packages at the local clone, such as `C:\Data\dev\gerak-flutter\packages\...`.
- material_ui, provider. Flutter 3.47 or newer.

## Looks

The look is one swappable module, so it can change without touching the screens or the motion.

- A `Look` (`lib/src/look/`) holds everything visual: colours, the display and body type, corner
  radius, the plate's style (rim, grooves), the Rep button's shape, the queue cards' style and
  Moko's colours. It also builds the Material `ThemeData`.
- Screens never write a colour, font or radius of their own: they read `Look.of(context)`.
- Motion never reads the look: moves stay the same whichever look shows.
- The prototype ships two looks to prove the switch: **Player** (black, orange, Anton) and
  **Gallery** (off-white, black, lime, plain bold type). The player's menu has a Look item that
  switches between them at once; `PlayliftApp(look:)` starts on one.
- Adding a look is one new `Look` value in `looks.dart`, listed in `looks`.
- The scene check and reel run on every look.

## The data (made up, in the app)

- **Workout (album):** a name, a cover (colour and a bold title), and its exercises in order.
  Five to start: Arm day, Leg day, Push, Pull, Core.
- **Exercise (track):** a name, sets, planned reps per set, rest seconds (30 by default, changeable
  per exercise). Example: Arm day has Bicep curl 3x12, Hammer curl 3x12, Cable pushdown 3x12,
  Dips 3x8, each with 30 seconds of rest.
- **Creature:** "Moko", a level and the sessions finished. It grows with finished sessions only
  (no feeding). Saved on the phone (Milestone 6), starting at level 4 so the demo's first
  workout grows it into its next form.

## The queue (workouts are not linear)

A workout plays like an album with a queue you can change at any time.

- Tap any exercise in the queue to play it now. The one that was playing keeps its progress.
- Swipe an exercise (for example its machine is busy) to send it to the end of the queue.
- Partial sets keep their progress: 2 of 3 sets done stays 2 of 3 when you come back to it.
- A finished exercise is ticked and dimmed, and moves to the queue's Done section (Dec 20; it
  used to stay where it was).
- The workout ends when every exercise is ticked. Then the Done screen plays.
- "End workout" in the player's menu ends it early; Done counts only what was ticked.

How one exercise plays (the user's routine, Dec 17: do a set of 12, rest about 30 seconds, again,
3 sets for a bicep curl). One big button does it all and changes as the set goes, like play and
pause on a music player, so the thumb always goes to the same spot (added Dec 17 at the user's ask):

1. **Play:** a new exercise waits on ▶ Play. Moko stands with the bar down and the plate is still.
   Tap Play to start the first set: Moko starts lifting with you and the plate spins like a track
   playing. Picking an exercise from the queue also lands on Play.
2. **During the set:** the same button becomes **Done 12**, showing the planned reps, with − and +
   beside it to change this set's reps (did 10, not 12). Moko keeps lifting at a steady pace, and
   a small clock under the button counts the set's time. **Undo** there takes back a Play tapped
   by mistake, back to Play.
3. **Done:** tap it when the weight goes down. Moko puts the bar down, the set is logged with its
   reps and how long it took, the rep total rolls up, and rest starts.
4. **Rest:** the button becomes the rest ring, after every set, the last one included: 30 seconds
   by default. − and + change the rest by 10 seconds, and the exercise keeps that rest for its
   later sets. Drag round the ring to skip ahead. **Undo** takes the set back: the button is Done
   again and Moko lifts, so the reps can be fixed and the set logged again.
5. **Autoplay:** when the rest ends, the next set plays by itself: Moko lifts, the plate spins and
   the button is Done again. So Play is tapped once per exercise; after that it is Done each set.
6. After the last set's rest the exercise is ticked, the cover turns over to the next unticked one
   in the queue, and it waits on Play.
7. The very last set of the workout needs no rest: Done plays straight away.
8. Forgot to tap Play: under Play, **Log 12** logs a set done already, with no time for it, and
   rest starts as usual.

## The screens and every move

The album cover is the thread through the app: it is carried from screen to screen, so every
transition has one clear star.

### Now playing (milestone 1)

- The cover becomes a weight plate: a round cover that spins while a set plays and slows to a
  stop on Play and during rest (`rotate`, with a `rotateX` tilt under `Perspective` so it reads as a disc in depth).
- Moko lifts a bar at a steady pace while a set plays and puts it down on Done; on Log 12 it does
  the set's reps quickly instead, the count rolling up with each one (arms on `TwoBoneIk` holding the bar, a squash on the way down). Moko cheers when
  an exercise's last set is logged.
- The rep counts roll digit by digit, as the shop's rolling price does: the planned reps as − and
  + change them, and the workout's total as Moko lifts.
- The big button squashes on a spring when pressed (a `kick` on an add lane) and morphs between
  its faces: ▶ Play, Done 12 and the rest ring (a cross fade with a scale, 400 ms since Dec 21).
  − and + nudge. When the workout ends it shows its ✓ for a beat (`doneHoldMs`, 750 ms) before
  the controls give way to Done.
- The set clock under Done ticks up second by second, its digits rolling.
- Rest is a ring that drains, driven by a gerak `Timeline`; drag round the ring to skip ahead.
  − and + change the rest, and the ring's time rolls to match. Undo rolls the set back.
- Next exercise flips the cover over in 3D (`rotateY` through 180, the new cover on the back).
- The queue pulls up from the bottom as a helix list (as in the helix example), with the playing
  exercise at the front. Tap one to play it; swipe one to send it to the end, and the rest glide
  into their new places (`relayout`). Ticked ones are dimmed with a tick.
- Exercise name changes letter by letter (`splitText`).

### Library (milestone 2)

- Workouts as a 3D cover flow of curved cards (the helix example's bent mesh, under
  `Perspective`, painted by `DepthStack`), tilting with your swipe speed on springs.
- Moko stands in a small stage at the top, its head turning to follow the focused album.
- The workout title changes letter by letter with `splitText` as you swipe.
- Long press to reorder: the covers shuffle into their new places (`relayout`).
- As built (Dec 17): each cover has its own place on a spring instead of `relayout`, since
  `relayout` only shifts in x and y and the drum needs depth and turn too. Swiping turns the drum
  (a quick swipe coasts on), the covers lean with the swipe, and Moko's eyes and body look the
  way you swipe. Hold the front cover to lift it; drag to move it along the shelf; let go or tap
  to put it down, and Moko cheers. Tap the front cover to open it; tap a side cover to bring it
  to the front. Now playing has a back button to the Library. Calm (reduced motion): a flat row.
  Since Dec 23 a flick coasts, slowing all the way, to rest on a cover; a finger can catch it on the
  way; the shelf's ends give like rubber; and the phone ticks lightly as each cover comes to the
  front.

### Transitions (milestone 3)

- Library to Now playing: the tapped cover flies along a curved path (`along` on a `path`) and
  grows into the big player cover; the other covers sink back in depth.
- Moko walks across on a path to the player.
- Now playing back to Library (back button, back gesture): the same moves in reverse.
- As built (Dec 17): a `TripStage` above the navigator, outliving both pages, moves everything
  by the route's own animation (0 Library, 1 Now playing). The cover leaves the drum, swings out
  on a curved path (`pathOf`), spins one turn, lifts toward you, rounds into a disc and the
  plate's face comes up over it, landing leaning back like the plate. Moko hops three times
  along its own path down to the plate. The Library fades into the pages' own colour,
  then Now playing fades out of it and rises, all in the first half (since Dec 23 one page
  after the other, not across each other: a phone can't fade two whole pages at once in time). Back is the same in reverse: the back button, an edge swipe from the
  left, or Android's back gesture, which follows the finger and springs open again when let go
  short (`page_swipe.dart`, taken from gerak-flutter's shop example). The screens hide their own
  cover, plate and Moko while the flyers are up. Calm: a short cross-fade, nothing flies.

### Done (milestone 4)

- The stats (time, sets, reps, exercises) roll in with `splitText` over a confetti burst.
- Moko levels up with a pop and a glow when the finished session reaches a new level.
- The cover shrinks back into its place in the Library, stacked on top as your newest album.
- As built (Dec 17): no route of its own. When the last exercise is ticked or End is chosen,
  Now playing's controls (`play parts`) sink away and a `DonePanel` rises in their place, so the
  plate, Moko and the title stay put. Four stats (time m:ss, sets, reps, exercises done) flip up one
  after another and count up with `RollingCount`; confetti bursts over the plate (a painter, 80
  seeded pieces). `MokoGrowth` (an app-wide provider) holds the level: it starts at Lv 3 with
  70 points, a logged rep is 1 point and 100 points is a level. The level bar fills from where it
  was; crossing a level, the badge pops on a kick, a glow rises behind it and behind Moko, and Moko
  hops. "Back to Library" (or back) flies the cover home, and the Library puts that workout first,
  as the newest album, with Moko cheering as it lands. The Library shows a small "Lv N" pill by
  Moko. Moves in `lib/src/motion/done_motion.dart`, checked clean with `tool/done.json`. Reduced
  motion: everything fades in, the bar is set at once, no confetti.

### Workout editor (milestone 5)

Building a workout feels like building a playlist: the workout is an album, its exercises are
tracks.

- **New album:** the last place on the Library drum is a blank cover with a +. Tap it and the
  blank cover flies up into the editor (the same flight as opening a workout), with the name field
  focused. The letters of the name drop in one by one as you type (`SplitText`, each new letter
  falling from above on a spring); a deleted letter falls away.
- **Cover colour:** a new album takes the next colour from a set of eight. Tap the cover in the
  editor to turn it to the next colour; it flips over on its vertical axis as the colour changes.
- **Add exercises:** Add opens a short list of common exercises (about fifteen, made up in the
  app, each with its usual sets, reps and rest), like picking songs. A tapped exercise leaves the
  list and drops into the bottom of the track list, which grows to make room. Add stays open so you
  can pick several, and Done closes it.
- **Track rows:** each row shows its track number, the name, and sets, reps and rest, each with
  − and + (sets 1 to 10, reps 1 to 50, rest 0 to 5 minutes in 15-second steps). The number rolls
  like the counts on Now playing.
- **Reorder:** hold a row to lift it, drag it up or down, and the other rows slide aside on
  springs; the track numbers roll to their new values.
- **Remove:** swipe a row to the side and it slides off; the rows below close the gap.
- **Save:** works once the workout has a name and at least one exercise. The editor sinks away,
  the cover flips once and drops into the Library drum in first place, and Moko cheers. A new
  workout opens at the front of the drum.
- **Edit later:** holding a cover in the Library lifts it, as now; while it is up, an Edit button
  shows above it. Tap Edit and the cover flies into the editor with its workout filled in. Leaving
  the editor without saving (back, or the back gesture) keeps the workout as it was, after a "Discard
  changes?" question when anything changed.
- **Saved on the phone:** workouts, and the Library's order, are kept on the phone with
  `shared_preferences` (one JSON string), so they are still there when the app starts again. The
  five made-up workouts are the starting library on a first run. Moko's level and finished
  sessions still live in memory only.
- **Reduced motion:** letters, rows and the cover fade in and out instead of dropping, sliding
  and flipping; reorder and swipe still follow the finger.
- **Both looks:** the editor reads its colours and type from the look like every other screen.
- As built (Dec 17): `lib/src/domain/draft.dart` (the workout being edited), `workout_store.dart`
  (shared_preferences), `editor_controller.dart`, `editor_stage.dart` + `editor_motion.dart`
  (`tool/rows.json`), `edit_route.dart`, `editor_screen.dart`, `typed_text.dart`. The cover's flight
  into the editor reuses the trip layer (`TripKind.edit`, `tool/edit.json`). The scene script can't
  type text, so four name ideas (Back day, Full body, Upper, Lower) sit under an empty name field
  and type themselves in letter by letter when tapped; they fade once a name is there. A hold
  lifts a row until it is dragged, so a finger that shakes a few px still leaves it lifted; while
  a row is up, a drag anywhere on the list moves it, and a tap puts it down.
  Since Dec 23 the list is gerak's `GerakReorder`: hold and drag in one go, the list scrolls when
  the held row nears its top or bottom edge, and letting go puts the row down.

## The creature in the prototype

Moko starts as a simple placeholder: flat shapes (a body, two arms, two legs, eyes) drawn as
widgets on a gerak 2D rig, set inside a `Perspective` stage so it can turn and sit in depth. It
does the lifting, walking, head turn and level-up moves for real.

Why flat first: the cloud checks and reels render widgets and canvases but cannot draw Flutter GPU
3D, so a widget creature shows up in every scene check and reel. A real 3D Moko (a glTF model on
gerak_scene's `rigSkeleton`, using the same joint names) comes after the prototype and only swaps
the drawing, not the moves.

## Not in the prototype

- Feeding, food, coins, shop, battles, tournaments, PvP, cards
- Accounts, sign-in, sync, a server, social posting
- Health data (Google Fit, Apple Health), camera rep counting
- Real artwork for covers
- Weights: a set is reps only, so a best set means the most reps (milestone 7)
(Saving Moko and history, deleting a workout, a 3D Moko, sound and haptics moved into milestones
6 to 8 on Dec 17.)
- Web, tablet, desktop and landscape layouts

## Milestones

Built in this order, one at a time. Each ends with its proof, the handover updated, and a stop:
the reel and contact sheet go to you, and the next milestone starts only after your yes.

1. **Now playing:** the app shell, the domain and state with the queue rules, the placeholder Moko
   on its rig, and every Now playing move above. Starts on Arm day. (Rebuilt on Dec 17 from
   tapping each rep to logging a whole set, after the user described their routine; Play and
   autoplay added the same day at their ask.)
2. **Library:** the cover flow, Moko's stage and head turn, the split title, reorder. Tapping a
   cover opens Now playing with a plain cut (the flight came in milestone 3).
3. **Transitions:** the cover's flight and Moko's walk both ways, back gesture included.
4. **Done:** the stats, confetti, level up and the cover's return to the Library; then a whole-trip
   walk (Library, a workout with a busy machine skipped, Done, back to Library).
5. **Workout editor:** a new album from the + cover, adding, changing, reordering and removing
   exercises, saving into the drum, editing an existing workout from a held cover, and saving on
   the phone. Added on Dec 17 at the user's ask, after milestone 4 was pushed. Checks run on the
   regular phone only (390x844), at the user's ask.

6. **Moko in 3D, growing for real:** see "Refinements" below.
7. **History and remembered rest:** see "Refinements" below.
8. **Polish:** haptics and the plate's click, deleting a workout, a first-run guide. See
   "Refinements" below.

## Refinements (milestones 6 to 8)

Planned Dec 17 at the user's ask ("plan all 5", plus a 3D Moko that is "more sophisticated not
kindof cute" and visibly grows). Same way of working: one milestone at a time, a reel, their yes.

### Moko in 3D (milestone 6)

**Look.** Grown-up and a little intimidating, not a mascot: an adult proportion, a small head, no
big eyes, real materials under studio light. Three directions are rendered as stills first, and
the user picks one before any full model is built:

1. **Ember golem:** dark faceted stone with molten orange seams, which fits the Player look's
   black and orange. Growing adds plates, and the seams spread and burn brighter.
2. **Obsidian stag:** a lean, low-poly beast with antlers that branch further at each stage, a
   shape that reads as growth at any size.
3. **Carbon panther:** sleek matte-black biomech with orange accent lines. Growing lengthens the
   limbs and adds armour.
4. **Ember cub (the user's ask, Dec 17):** starts cute and grows into something cool. Stage 1 is a
   round cub with big eyes, stubby legs and an ember on its tail tip. By stage 4 it's a tall, lean
   beast with swept-back horns, a mane of orange crystal spikes and narrow glowing eyes. An
   original design: it borrows only the general cute-to-fierce idea, no existing creature.

**Chosen (the user's pick, Dec 17): the ember cub.** All four stages are one body plan set somewhere
between the round cub and the grown beast (`tool/moko/model.py`), so they read as one creature
growing up:

1. **Hatchling:** a round cub, big glossy eyes, soft ears, an ember on its tail tip.
2. **Young:** taller and leaner, smaller glossy eyes, horn buds and the first crystals at the
   shoulders.
3. **Adult:** a long, lean body, burning eyes, short horns, a crystal mane on the neck and a crystal
   tail tip.
4. **Ascended:** large and deep-chested, long swept-back horns, a full mane down the back and three
   crystals on the tail.

Stills: `/mnt/project-files/playlift/milestone-6/moko_stages.png`.

**Four stages.** Each stage is a new form, not just a bigger one, so the growth shows at a glance:

| Stage | Levels | Roughly after |
| --- | --- | --- |
| 1. Hatchling | 1 to 4 | the first workouts |
| 2. Young | 5 to 9 | about 3 workouts |
| 3. Adult | 10 to 19 | about 7 workouts |
| 4. Ascended | 20 and up | about 14 workouts |

(One point per rep and 100 points a level stay as now; Arm day gives about 140 points. The
boundaries live in one table in the code, so they're easy to tune.)

**Evolving.** When a workout crosses a stage, Done plays an evolution after the level bar fills:
the old form glows and breaks into light, the new form turns in on a turntable, and its stage name
drops in with `splitText`.

**After stage 4 (the user's lean, not settled, Dec 17).** Ascend and start again: at the top, Moko
becomes a figure on the Library shelf, and a new one hatches carrying one trait from the last (a
colour, the horn shape or the tail). The other idea was Moko keeping marks of training after stage
4 (plating after 100 curl sets, a scar for the longest streak). Neither is built in milestone 6;
this waits for the user to settle it.

**Saved.** Moko's level, points and finished workouts are saved on the phone with the workouts
(`shared_preferences`, key `playlift.moko`), so growth survives a restart. The demo start (level 4,
70 points) is only for a first run; it is one level short of Young, so the first workout evolves Moko.

**Evolving, as built.** When a workout takes Moko into a new form, Done plays it after the level pop:
a warm flash grows over Moko, the new form appears at the flash's peak and turns once on the spot
(in 2.5D through its 12 turn frames, in 3D as the model's own turn), then cheers. "Moko evolved:
Young" drops in letter by letter on the blank line under the Done subtitle, and Back to Library
waits until the turn ends. Moko changes form anywhere else (the Library) with a short fade. Reduced
motion shows the new form and the name at once.

**Drawn in real time (the user's choice, Dec 17).** Each stage is a `.glb` drawn with
flutter_scene through gerak_scene's `SceneWriter`. The camera can orbit on a hold in the Library.

**How Moko is built (decided while building, Dec 17).** Moko sits up facing you and curls the bar
with its front paws, so today's rig (a front view, elbows out) poses it unchanged. Its limbs are
separate rigid parts joined by round caps, not one skinned mesh: body (with legs, tail and head),
eyes, upper and lower arm each side, the paws and the bar. The parts carry today's node names.

- **One set of moves, two bodies.** The rig nodes move exactly as today. The 2.5D body draws each
  part's picture at its node's pose, and the 3D body copies each node's pose onto the part of the
  same name in the `.glb` (one unit is 100 logical px, a turn of θ on screen is -θ about the model's
  z). Both follow the same numbers every frame, so they can't drift apart. A test checks each
  part's angle against its node.
- **Falling back.** The 3D body needs Flutter GPU (Flutter 3.47 or newer, the GPU flag in the
  Android manifest). If flutter_scene can't start on a phone, Moko is drawn in 2.5D instead.
- **What can't be checked here.** Flutter GPU can't draw in the cloud, so the scene checks, reels
  and sheets show the 2.5D Moko. The 3D body is first seen on a phone.
- **What 2.5D can't do.** The Library orbit becomes a short turn made of 12 rendered angles of the
  resting pose. The light is baked, so a paw's highlight turns with the paw.
- **Size per stage.** Each stage is drawn a little bigger (about 0.82, 0.92, 1.04 and 1.16 of
  today's Moko), and the bar's plates grow with it.
- **Cost.** 10 parts and 12 turn frames per stage, about 4 MB of pictures, plus four `.glb` files
  of about 25,000 faces each.

**Asset pipeline.** Blender runs headless in the cloud (installed as the `bpy` Python module, 5.3;
Cycles renders on the CPU, EEVEE can't run here). Everything is made from Python scripts kept in
`tool/moko/`, so any asset can be remade or tweaked:

- `looks.py` and `model.py` rendered the directions and the standing stills for the pick.
- `seated.py` builds each stage sitting up, as the rigid parts, posed at the bottom of a rep.
- `front.py` holds the lights and the front camera, and renders proof stills.
- `parts.py` renders each stage's 2.5D parts, the floor shadow and the 12 turn frames, and writes
  `assets/moko/parts.json` (sizes, pivots, where each part sits, its rest angle).
- `compose.py` puts the parts back together from the rig numbers, as a proof without the app.
- `export.py` writes `assets/moko/stage<n>.glb` and `models.json` (each part's depth).

Either way the screens don't change: Moko sits behind one `MokoView`, so the 2.5D and 3D bodies
swap without touching a screen.

### History and remembered rest (milestone 7)

- **Recently played:** under the Library drum, a shelf of past sessions as small cards (workout
  cover, date, time taken, sets done). Tapping one opens its details: each exercise's sets with
  their reps and times. A finished workout slides onto the shelf's front as the cover flies home.
- **Best set:** each exercise keeps its best set (most reps in one set, ties to the faster set).
  Now playing shows it under the exercise name ("Best 14"), and beating it flashes a small badge on
  Done.
- **Remembered rest:** a rest you change with − or + during a workout is kept for that exercise,
  and becomes its rest next time, in every workout that has it. The editor shows that rest too.
- All of it is saved on the phone with the workouts.

**As built (Dec 17).** `HistoryStore` (`lib/src/state/history_store.dart`, key `playlift.history`)
keeps the last 30 sessions and each exercise's best set; the shelf shows the newest 8 as cards
(`recent_shelf.dart`, nodes `recent card 0..7`, one per serial mod 8). A finished session stays
hidden until the cover has flown home, then slides on at the front while the others move along.
Tapping a card opens `recent_sheet.dart`; the session's best set is filled orange. Now playing
shows "Best N" in the set line; Done's line reads "New best: Squat 6", "2 new bests", or joins
the evolve line ("Moko evolved: Young · 2 new bests"). Rests changed with − or + are kept per
exercise by `WorkoutStore.rememberRests` and used by the editor. With reduced motion, shelf cards
fade out and back in at their new place instead of sliding.

### Polish (milestone 8)

- **Haptics:** a light tap on Play, a firm one on Done, a double pulse when rest ends and the next
  set autoplays, and a tick on each − and +. Reduced motion keeps them.
- **The plate's click:** a soft click as the plate spins up on Play, and as it settles on Done, made
  as a short sound file in `tool/` (no downloaded sound). It follows the phone's silent switch, and
  a toggle in the menu turns it off.
- **Delete a workout:** holding a cover shows Delete beside Edit. It asks once, then the cover drops
  out of the drum and the others close the gap, with Undo for a few seconds. History of a deleted
  workout stays.
- **First-run guide:** the first time Now playing opens, a short guide shows the flow once: a ghost
  finger taps Play (Moko lifts), then Done (the set logs), then the rest ring fills and autoplays.
  Tapping anywhere skips it. It never shows again (saved), and the menu can replay it.

**As built (Dec 17).** `lib/src/state/feel.dart` holds the haptics and clicks behind `FeelOut`
(`PhoneFeel` on a phone, `RecordedFeel` in tests); the clicks come from `tool/sound/click.py`
(`assets/sounds/plate_up.wav`, `plate_down.wav`) and play through `audioplayers` with
`respectSilence`. The menu on Now playing has "Click sound: On/Off" and "Show how it works". The
guide is a timeline in `player_stage.dart` with its poses in `guide_motion.dart` and its widgets in
`ui/guide_layer.dart`; it sits over the real button, found by a key outside the morphing button.
Delete keeps the workout but marks it removed (`WorkoutStore.remove`/`restore`), so history keeps
its name, and a new workout reuses a removed cover's place. The cover falls on its own `gone`
lane: an added lane multiplies scale and opacity, so 1 means unchanged. Undo stays 5 seconds.

## Gerak update and Moko put to sleep (Dec 20)

The user asked (Dec 20) to move Playlift onto the newest gerak-flutter, follow its newest ways, and
drop the creature idea for now without deleting it: Moko becomes a dormant feature, in a folder of
its own.

- **gerak** pinned to `6881245` (all three git entries). What gerak now has, Playlift takes from it
  instead of its own copies: `GerakPageRoute` (Now playing's, the editor's and the Library's
  routes; `onRoute` and `onGone` replace the listeners), `HandSwipe`, `EdgeSwipe` and
  `BackGesture` (`page_swipe.dart` is gone), `RollingCount` (wrapped by `RollingNumber`, which
  keeps the room for a set number of digits), and `onValue` (re-exported by `motion/moves.dart`).
  Every stage's `dispose` calls `engine.dispose()`, then stops its own clock.
- **Moko is dormant.** Everything that is only Moko's lives in `lib/src/features/moko/` (domain,
  state, motion, ui; see its README), with its tests in `test/features/moko/`. `PlayliftApp(moko:)`
  turns it on; it defaults to `--dart-define=PLAYLIFT_CREATURE=true`, so off. While off:
  - the Library has no stage or level badge, Now playing shows the plate alone, the trip flies
    the cover alone, and Done shows the stats and Back to Library with no level bar or evolution;
  - Moko's growth is frozen: it is neither read nor written (`playlift.moko` stays as it was);
  - its models and pictures are left out of the app (the `assets/moko/` lines in pubspec.yaml are
    commented out; `tool/moko/` and the files under `assets/moko/` stay).
- **Kept working:** `test/features/moko/moko_app_test.dart` plays the whole trip to Done with Moko
  on, so the dormant code is still built and checked.
- **Found on the way:** the first-run guide's veil and caption showed over Now playing when no
  guide was playing (its node had no element until a guide started; Moko's breathing had hidden
  it). The stage now gives the guide layer its hidden rest pose from the start.

## Real bottom sheets (Dec 20)

The user found the queue's helix odd to read and the sheet would not drag down: it was a panel
drawn inside Now playing, not a real sheet. Asked for a better queue that still shows gerak off,
and for real bottom sheets, the first case of "Flutter owns the container" above.

- **The queue** opens in Flutter's `showModalBottomSheet` (drag handle, drag or fling down, back
  closes it). It lists **Now playing** (the exercise playing, a small plate beside it spinning
  with the big one), **Up next** (numbered, in the queue's order) and **Done** (ticked, dimmed,
  at the bottom). Tap a row up next to play it: the sheet goes down as it was, and the plate
  turns over behind it. Swipe a row aside: "Later" shows under it, and when let go the rows glide
  to their new places (`relayout`). No reorder (the user's choice).
- **gerak follows the sheet** (`routeValue` on the sheet's route): the rows fade and rise in one
  after another as it comes up, and gather away in the same order as it is dragged down; the page
  behind rises a little. With reduced motion the rows only fade.
- **A past session's details** in the Library are the same kind of sheet, with the same moves.
- The helix is gone from the queue (`queue_motion.dart` now has the row and page moves).
- **The editor's Add** (Dec 20, at the user's ask) opens in the same kind of sheet, about half
  the screen tall as the panel was: drag or fling it down, back or a tap above it closes it, and
  Done stays. A light veil, not the queue's dark one, keeps the tracks above it in view.
- **Tap an exercise:** it leaves the sheet, the rows under it glide up to close the gap
  (`relayout`), and it drops in at the end of the tracks; the list scrolls so it lands just above
  the sheet. The sheet stays open to pick several.
- **The list around the sheet:** while the sheet is up, the tracks keep room under their last row
  as tall as the sheet, and that room follows the sheet's way up, finger included. Pulled down,
  a list scrolled to its end slides down with the sheet instead of jumping once it has gone.
- **gerak follows it** as it does the queue: the sheet's rows come in one after another once it
  is nearly up and gather away over the first 35% of a pull; with reduced motion they only fade.
  The old panel's slide (`add panel`) is gone.
- Modal, like the queue: while it is up the tracks behind can't be scrolled or changed.

## Readable accent and clear done rows (Dec 20)

Two known polish items. In Gallery the lime accent is drawn as text and thin lines on white
(1.3:1, where text needs 4.5:1), most visibly the queue's "Playing". And a done row in the queue is
the same card at half opacity, so its tick and text fade with it instead of reading as done.

- **A new look colour, `accentMark`:** the accent where it is text, an icon or a thin line on the
  page or a card. Player keeps its orange (5.3:1 on its cards). Gallery uses its black ink, so lime
  is only ever a fill, with black on it (14.7:1). The accent stays as it is for fills.
- **"Playing" becomes a small pill** in the accent with `onAccent` text, in both looks, followed by
  "set 2 of 3" in the quiet text. The playing row's 2 px border uses `accentMark`.
- **Every other accent-as-text spot uses `accentMark` too:** the swipe's "Later" (on its pale
  accent wash), the Library's Undo, the editor's Add, Discard, track numbers and add icons.
- **A done row reads as done, not faded:** no whole-row fade; the row lies flat on the sheet (no
  fill, no border) below the raised rows still to do, so its quiet text keeps 4.5:1; a filled tick disc in the tick colour with
  a check in the card colour replaces the bare ✓; the name stays struck through in the quiet text;
  the line under it says "Done · 3 sets · 36 reps".
- Nothing moves differently: rows, cascade and swipe keep their nodes and moves.
- **Proof:** a test that `accentMark` on the page and on a card, and `onAccent` on the accent,
  reach 4.5:1 in every look; the queue scene check clean in both looks and calm; queue contact
  sheets in both looks; every test passes, analyze clean.
- **As built:** the user said yes on Dec 20. `queueWalk` (test/support/player_tests.dart) finishes
  Bicep curl and opens the queue twice; `test/queue_test.dart` checks it in both looks and calm,
  with sheets `queue_player`, `queue_gallery`, `queue_calm`. `test/look/contrast_test.dart` holds
  every look to the ratios above. Still lime on paper, as fills: Now playing's set dots and rest
  ring.

## Shared widgets (Dec 20)

The user asked whether Playlift needs reusable widgets. The same pieces were written out by hand
on several screens, so a look or a sheet had to be changed in three places. Four are now shared,
with nothing on screen changing:

- **Text roles in the look:** `Look.caption` (quiet, 11), `label` (the same, bold), `eyebrow`
  (a label spaced out) and `note` (quiet, 12), instead of spelling the style out each time.
- **`AccentButton`** (`ui/parts/accent_button.dart`): the accent-filled button, disabled in the
  line colour. Save, Add's Done, Edit, and Back to Library (`AccentButton.wide`).
- **`RollingClock`** (in `ui/parts/rolling_number.dart`): minutes and padded seconds rolling, for
  the set's clock, a track's rest and Done's time; `clockText` is the same in plain text.
  `RollingNumber(after:)` waits before it rolls up, for Done's stats.
- **`TitleBar` and `MoreMenu`** (`ui/parts/title_bar.dart`): the eyebrow, title and ⋯ menu of the
  Library and Now playing, with the Look item built in. The editor's bar stays its own.
- **`showLookSheet`, `SheetFollow` and `SheetRow`** (`ui/look_sheet.dart`): the look's bottom
  sheet, the state that ties gerak to the sheet's route (`routeValue`) and stops it when the
  sheet goes, and a row's two nodes (follow, then `in`). The queue, a past session and Add use
  them. The three sheets' headers differ too much to share.
- **Proof:** analyze clean, every test passes, and every contact sheet is the same pixel for
  pixel, except Back to Library on Done: it is now a `TextButton` like Save and Edit, so its press
  highlight is the button's own and Gallery's words sit about a pixel lower.
- **Later the same day, two more** (the user's OK on Dec 21):
  - **`SwipeAside`** (`ui/parts/swipe_aside.dart`): a row that can be swiped sideways, with what
    shows under it. It only passes on the finger's steps and its speed at let go; the owner moves
    the row and decides. The queue's Later swipe and the editor's swipe-to-remove use it.
  - **`MiniPlate`** (in `ui/parts/plate.dart`): the queue's small spinning plate, now drawn next
    to the big one, both taking their face from `plateFaceOf`.
  - **Proof:** analyze clean, every test passes, contact sheets the same but for the mini plate's
    edge pixels (it is painted now, not built from boxes).
- The gerak-flutter candidates (the split title, the cover flow's mesh and snapshot) wait for the
  gerak-flutter repo.

## Typed text as a part of its own (Dec 20)

The user asked for the name field to be reusable. It becomes `TypedText`
(`lib/src/ui/parts/typed_text.dart`), which works for any text and knows nothing of Playlift.

- **Passed in:** the engine the letters move on, whether motion is reduced, and the letter moves
  (`TypedMoves` in `motion/typed_motion.dart`). The drop and fall are the default.
- **Parameters:** the unseen field's key, its length limit (none by default), capitalisation, the
  keyboard's action and submit, the name of the letters' nodes, and whether long text shrinks to
  fit.
- The editor's name uses it as before: 18 characters, words capitalised, `workout name` key.
- **Proof:** `test/typed_text_test.dart` uses it on its own engine with no Playlift providers.
  The editor's tests and scene checks pass unchanged.

## Take gerak's fixes (Dec 21)

gerak-flutter took in Playlift's gaps (`docs/gerak-feedback.md`). Playlift moves to that gerak and
drops its own copies; nothing on screen should change.

- **Pin:** all three gerak entries on `112ddbb`.
- **Swapped for gerak's:** `SplitTitle` for `SwapText`, the name field's `TypedText` and
  `TypedMoves` for gerak's `TypedText` and `dropLetters`, `SheetRows` for `SheetCascade`,
  `ui/curved/` for gerak's `BentMesh` and `Snapshot`. `RollingNumber` keeps only its start delay
  on `RollingCount(minDigits:, pad:)`. The routes end their trip in `onShown`.
- **Sheets:** each sheet's motion is built once in its stage, against a value of the stage's
  own; the sheet binds its route to it on open (`routeValue(value:)`) instead of making a new
  one each time.
- **Tests:** `EveryFrame` and the `plate spin` overlap allowance go; the scene checks must stay
  clean without them.
- **Check on the phone:** the release feel, since `Moved` and `RollingCount` changed how they draw.

## Workouts that keep playing (Dec 21)

A UX review of the flows from the user's side (Claude Doc "Playlift user flows: UX review",
https://claude.ai/artifact/A7Fd75yrsBYeRo9gxdcz73) found that a workout lived only inside Now
playing: back, an edge swipe or the app being closed threw its sets away with no question. The
user answered its questions on Dec 21 and said "make it plan and start". Three phases, one PR each,
each shown before the next.

### Phase 1: one workout in progress (P0)

- **A workout outlives Now playing.** The session and its controller live at the app's level, not
  in the route. Back (arrow, edge swipe, Android's gesture) goes to the Library and the workout
  keeps going. Now playing's motion stage still comes and goes with the page: a new page takes the
  workout as it is (the plate spinning and the set's clock where it had got to, or the rest ring
  part drained), and the plate shows the exercise playing.
- **Mini player on the Library.** While a workout is in progress, a bar sits at the bottom of the
  Library, as a music app's does: a small plate in the workout's colour, the workout and exercise,
  and "Set 2 of 3", "Rest 0:18" or "Ready". Its button is Play or Done, as on Now playing; on the
  workout's very last set it opens Now playing instead, so Done plays there. Tapping the bar
  opens Now playing. The covers and the Recently played shelf shift up to make room. They only
  shift, and never while a page opens or closes over the Library: laying the room out again redrew
  every cover on each frame, and opening or editing an album stuttered on the phone (Dec 22).
- **In progress from the first Play** (or Log), not from opening (the user's phone check, Dec 22):
  opening a workout to look at it and going back leaves no mini player, no question when another is
  opened, nothing to resume and no notification. The same goes once the only set is taken back.
- **Starting another workout asks once.** Tapping another workout's front cover while one is in
  progress asks: "Arm day is in progress" with **Resume Arm day**, **End it and start Leg day** and
  **Cancel**. Ending it this way keeps what was logged in Recently played (no Done screen), and the
  new one opens. Tapping the playing workout's own cover resumes it.
- **Delete waits.** On the playing workout's held cover, Delete reads "Playing now" and can't be
  tapped until the workout ends. Edit is allowed: the workout in progress keeps the exercises it
  started with.
- **Saved every step.** The workout in progress is written to the phone (key `playlift.session`)
  after every tap: the workout as it started, the queue, each exercise's sets and times, − / +
  changes, the phase, and when the workout, the set and the rest started. On the next launch the
  Library opens with the mini player, ready to resume. Times are kept on the wall clock so they
  still mean something after the app restarts.
- **A rest that ends unseen waits on Play.** The rest's end is kept by the controller too, so it
  ends on time while the Library is up. If a rest ends while Now playing isn't on screen (the
  Library, the phone locked, the app closed), the next set doesn't autoplay: it waits on Play, so a
  set's time never starts without the person there. Seen on screen, autoplay is as before.
- **Proof:** domain tests for the unseen rest end and the session's JSON; a widget test that plays
  a set, goes back, sees the mini player, comes back and finds the set still running; one for the
  "in progress" question; one for resume after a restart. Every test passes, analyze clean.

### Phase 2: no set lost by one tap (P1)

- **Screen stays on** while Now playing shows a set or a rest (`wakelock_plus`); waiting on Play,
  Done and the Library let it sleep as usual.
- **Rest ends with a buzz when locked.** As the app goes out of sight (the phone locked, another
  app) with a workout in progress, two notifications stand in for it
  (`flutter_local_notifications`), and both go when it is back:
  - "Arm day · Bicep curl", ongoing and silent, with the set's clock running or the rest counting
    down (Android only; iOS has no such notification).
  - "Rest over", scheduled for the rest's end, buzzing. On Android it uses an exact alarm
    (`USE_EXACT_ALARM`, given without asking), as the phone sleeps through anything else. Google
    Play only allows that for alarm and timer apps, so it is to be looked at again before a store
    release.
  - The phone's permission is asked for once, at the first rest (or the first hold, if that comes
    sooner).
- **A rest's end is felt in the app too:** a tick at 3, 2 and 1 seconds left on Now playing, and a
  double buzz when the rest ends without the next set playing by itself.
- **Undo for 5 seconds** on the Done panel after the last set: the set plays on from its start.
  History is written once Undo goes, on Back to Library, or as the app goes out of sight. With Moko
  on (dormant) there is no Undo there, as Moko's points are given at once.
- **End workout asks** "End workout? 2 exercises left"; with nothing logged it offers Discard and
  goes straight back to the Library, with no Done screen.
- **Picking another exercise mid-set** shows "Switched to Hammer curl · Undo" for 5 seconds along
  the bottom, and Undo brings the set back with its clock still running. A rest carries over: it
  runs on over the new exercise, which waits on Play when it ends; Undo during it still takes back
  the set that started it.
- **Later for the exercise playing now:** swipe the plate or title aside, or its queue row. The same
  bar with Undo shows.
- **The Library keeps the user's order:** a finished workout no longer jumps to the front (the
  user's answer, Dec 21); Recently played shows what's new.
- **Autoplay becomes a setting** in Now playing's ⋯ menu (the user's answer, Dec 21), kept on the
  phone. Off, the next set waits on Play after each rest.
- **Proof:** domain tests for the carried rest and its undo; widget tests for each item above with a
  recorded phone (what it was asked to show, schedule and keep awake); the scene checks and reels
  stay clean; a release build for Android.

### Phase 3: polish (P2)

- **Fix a logged set's reps.** During a workout, a tap on the playing exercise's set dots (or the
  lines round them) lists its logged sets, each with − and +, and Save. In a past session's details,
  a tap on an exercise's sets does the same; the exercise's best set follows. A small pencil by the
  dots shows it can be done.
- **One more set** from the queue: "+1 set" on a done row, and on the one playing (so the workout's
  last exercise can have one too). A done exercise given one goes back to Up next. Until it is
  logged the row offers "−1 set" instead, to take it back.
- **"Keep the extra set in Arm day?"** once on Done, when an extra set was logged: Keep adds it to the
  workout, and leaving it alone changes nothing. Rests keep saving quietly; reps and the Later order
  are never saved back. An exercise skipped today is not offered: that is about today, not the plan
  (and there is no way to add an exercise during a workout yet, so none is offered either).
- **See details on Done:** the past session's sheet, over Done, beside Back to Library. Sets can be
  fixed there too, and Done's reps follow. Opening it keeps the workout, so Undo goes.
- **Units on − / + during a rest:** "−10s" and "+10s" under them.
- **Edit and Delete in the Library's ⋯ menu,** for the workout at the front, as holding a cover is
  easy to miss. Delete shows Undo as it does from the held cover; on the workout in progress it
  reads "Playing now".
- **"Still on set 2?"** when the app or Now playing comes back to a set that has run for 10 minutes
  or more: Still going, Done (logged with no time, as the time means nothing), or Not started (back
  to waiting on Play). Asked once for a set.
- **Proof:** domain tests for the fixed set, the extra set and the bests; widget tests for each item;
  the scene checks stay clean with the new parts in them.

## The new gerak and its features (Dec 22)

gerak-flutter built its motion roadmap (PRs 29 and 30). The user asked for Playlift to move to it
and use what is new, and OK'd these steps on Dec 22. One PR and one phone check each.

1. **The update.** All three gerak entries on `9e7e57c`; nothing on screen should change. The scene
   checks also look at frame cost (`checkCost`), and a build with `--dart-define=PERF=true` shows
   gerak's performance overlay. The phone check (Dec 23) found the covers stuttering, 25 ms at worst
   on a slow swipe and over 30 ms on a fast one: every cover's picture was taken again each time the
   title changed. A picture is now taken again only when its own cover changes, and gerak's clock
   steps evenly while a finger is down (gerak PR 31).
2. **Reduced motion and springs from gerak.** The engine's `MotionPolicy` in place of flags passed
   by hand, following the phone's setting while the app runs; the soft fades stay. Everyday springs
   use `GerakMotion`'s fast, normal and slow; the plate's bump, the big button's press and Done's
   pop keep their own bounce, written as `SpringOptions.feel`.
3. **The Library's covers** coast after a flick and settle on one, stretch at the ends like rubber,
   and the phone ticks lightly as each cover comes to the front.
4. **The editor's reorder** on `GerakReorder`: the list scrolls when a held row nears its edge, and
   screen readers can move a row up or down. Holding a row, letting go and then dragging it goes.
5. **The mini player grows into Now playing** when tapped, and shrinks back on the way out, on
   gerak's `MorphBox`. The bar's words go first, then the bar opens up into the whole screen while
   the Library dims behind it, and its small disc grows onto the plate, turning with it. The page
   is only clipped and moved, never resized, so a phone has no letters to draw again. Opened from
   the shelf, the cover flies as before; with the workout over, it flies home rather than to a bar
   that has gone. Reduced motion keeps its cross-fade. Last, as the likeliest to stutter.

Kept as they are: the covers' own flights onto the plate and into the editor (gerak's ready-made
flight has no spin, disc or flip), the routes, and Playlift's buzzes and clicks.

## Your own exercises (Dec 23)

The user asked for a way to add exercises of their own, saw the design first (a tap-through canvas,
https://claude.ai/artifact/QaXjNKDZZARdmrdzxSGCGX) and OK'd it on Dec 22. Exercises counted in
seconds are designed after this, as their own piece.

- **New exercise** is a dashed blank track at the top of the editor's Add sheet, the track's answer
  to the Library's blank album. A tap opens it in the same sheet: its name (24 letters at most,
  each dropping in as the workout's does), and sets, reps and rest with − and + (3 × 10, 0:30
  to start). The dashes close to a solid edge once it has a name. The keyboard lifts the sheet,
  which stays as tall as it was.
- **Add** drops it in at the end of the tracks, as any pick does, and keeps it under **Yours**, at
  the top of the sheet's list, for every other workout. It is kept even if the workout is then
  discarded. A half-typed one is still there when the sheet is opened again, until the editor
  closes. The arrow, the phone's back or a tap above the sheet go back to the list; pulled down, the
  sheet closes.
- **No look of its own:** a track wears its workout's cover, so there is no colour or icon to pick.
- **A name already in the list** adds that exercise instead of a second one (capitals and spaces
  don't matter), so its best set and rest stay in one place; names close to what is typed show as
  chips. One already in the workout can't be added twice.
- **Yours stays put:** an exercise of yours that is in the workout keeps its row, ticked, so its
  pencil can still be reached. Playlift's own leave the list as before.
- **Edit** (the pencil): a new name shows everywhere, in every workout, in past sessions and in the
  workout in progress, as it is still the same exercise and keeps its best set. New sets, reps and
  rest count from the next time it is added; workouts that have it keep theirs.
- **Remove** takes it off the list only, with Undo for 5 seconds: workouts and past sessions keep it.
  Making one with the same name later brings the same exercise back, best set included.
- **Playlift's own list grows by 11:** the starting workouts use exercises Add didn't offer (Dips,
  Hammer curl, Leg press and others), so one swiped away couldn't be added back.
- **Kept** with the workouts (`playlift.workouts`, new keys `own` and `ownGone`; older files read
  as before). Ids are `own1`, `own2` and on, and never used again.
- **Moved by gerak:** the blank track grows into the form where it lies while the list fades back;
  the rows glide and come in as the sheet's rows do. Reduced motion cuts.
- **Proof:** domain and store tests for each rule above; widget tests that make, match, edit, remove
  and undo one; the `rows` motion check and a scene walk clean in both looks and calm; contact
  sheets.

## Timed exercises (Dec 23)

Exercises counted in seconds, such as a 45 second plank. The user saw the design first (a tap-through
canvas, https://claude.ai/artifact/A79zovcKbEohq7Ynp9KDSn) and OK'd it on Dec 23, as drawn.

- **Reps or Time** is picked when an exercise of the user's own is made, on the blank track between
  its name and its numbers, and stays: changing one doesn't offer it. With Time the middle
  number is the hold, 0:45 to start, 5 seconds a step, from 0:05 to 10:00. A name already on the list
  brings that one's kind with it. The ideas under an empty name fit the kind.
- **Play gives 5 seconds to get in place**, counted down on the button; a tap starts at once. The
  hold then counts down on the button inside a ring that drains, with the time held and Undo under
  it, and the plate turns. The last 3 seconds of both tick.
- **At zero it logs itself**, buzzes twice, and the rest starts. The next hold plays by itself after
  the rest, which was its time to get in place (with autoplay off it waits on Play).
- **Done stops early** and logs what was held, in whole seconds. **−** and **+** move the hold by 5
  seconds, during it too, never below what is held already. **Undo** always goes back to waiting on
  Play: a hold can't be picked up where it was left.
- **Away from the app** the notification counts the hold down, and one buzzes when time is up, then
  one when the rest after it is over. Back in the app, the hold ended when it ended: its rest has run
  since. In the Library the mini player counts it down; the workout's very last hold waits there for
  Now playing to open, as its last Done does, so Done plays there.
- **While the phone sleeps** the clocks that move the screen stand still, though the time of day goes
  on. So as the app comes back in sight the set, hold or rest on screen is put where it really is, and
  one that ended meanwhile is over, with no second buzz.
- **Xiaomi phones** freeze an app about 5 seconds after it leaves the screen and hold back its alarms,
  so a scheduled notification never buzzed while locked, for a hold or a rest, unless Playlift's
  Battery saver setting was "No restrictions" (found on the user's phone, Dec 23). So while one runs
  and the app is away, a foreground service (`WorkoutService.kt`) counts it down and buzzes, holding a
  wake lock until the last of the ends; it stops as the app is back. A set counted in reps has no end,
  and needs none. Where the phone won't run the service, and on iOS, the buzz is scheduled as before.
  Google Play asks what its "special use" is for before a store release.
- **Numbers:** the best is the longest hold. Time held adds up on its own and is never counted as
  reps: under the title, on Done, in the queue, on the shelf and in the details, each showing only
  the kinds there are. A logged hold is put right 5 seconds at a time.
- **Plank hold** was 3 × 1 rep and is 3 × 0:45 now, in saved workouts too (one whose reps had been
  set to 5 or more keeps that number, as seconds). Past planks stay as they were, the first timed
  hold sets its best with no "new best", and a workout in progress ends as it began.
- **Kept** as `seconds` beside an exercise's `reps` (1 for a timed one, so an older Playlift still
  reads it), and `timed` on a past exercise and a best. Older files read as before.
- An exercise removed and then made again as the other kind is a new one.
- **Proof:** domain, store and controller tests for each rule; widget tests through a hold; the scene
  walk clean in both looks and calm; the `rows` check; contact sheets.

## No workout limit (Dec 23)

The Library stopped at 12 workouts and its New workout cover went away without a word. Now there is
no limit, and the user can always add one.

- The New workout cover stays at the end of the shelf, and New workout is also in the Library's ⋯
  menu. It turns the shelf to that cover and opens the editor, from anywhere on the shelf.
- Only the covers near the front exist (within 6 places): they share a few motion nodes and a
  cover's picture is taken before it shows, one a frame at most. The cost was the same in tests with
  60 and 200 workouts.
- Coming back to a workout far along the shelf (resume, Undo) goes there at once, not spinning past
  everything between. A new workout takes a deleted one's saved slot, so deleted ones don't pile up;
  Undo works until a new one is saved.
- Known: on flicks of 6,000 px/s and up, a cover that has just come near can be up to 0.3 of a
  place off while it blurs past. Up to 3,000 px/s the spacing is exact.
- **As built:** `test/many_workouts_test.dart`. On the phone the hardest flick cost 15 ms of UI.

## Proof for every milestone

- **Motion files:** each `lib/src/motion/<file>.dart` passes
  `dart run gerak_flutter:check lib/src/motion/<file>.dart tool/<file>.json --name <fn> --text`
  with `clean` true (no jumps, no timing-dependent end poses, same frames at 30 and 60 fps).
- **Scene check:** `checkScene` walks the milestone's script on three phones, small (360x800),
  phone (390x844) and large (430x932), each with its notch and home bar as `padding`: no errors,
  no jumps, no findings, and a contact sheet per phone.
- **Reduced motion:** the same walk with reduced motion on only cuts and fades, and stays clean.
- **Reel:** `renderReel` films the walk at 30 fps with `verify: true` (two renders, same frames),
  into an MP4 and a contact sheet.
- **Tests and analyze:** `flutter test` passes and `flutter analyze` is clean.
- **Handover:** HANDOVER.md says what is done, what is next and how to run it.
