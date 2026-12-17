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
  (no feeding). Kept in memory for the prototype, starting at level 3.

## The queue (workouts are not linear)

A workout plays like an album with a queue you can change at any time.

- Tap any exercise in the queue to play it now. The one that was playing keeps its progress.
- Swipe an exercise (for example its machine is busy) to send it to the end of the queue.
- Partial sets keep their progress: 2 of 3 sets done stays 2 of 3 when you come back to it.
- A finished exercise is ticked and dimmed, and stays in the queue where it was.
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
  its faces: ▶ Play, Done 12 and the rest ring (a cross fade with a scale). − and + nudge.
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

### Transitions (milestone 3)

- Library to Now playing: the tapped cover flies along a curved path (`along` on a `path`) and
  grows into the big player cover; the other covers sink back in depth.
- Moko walks across on a path to the player.
- Now playing back to Library (back button, back gesture): the same moves in reverse.
- As built (Dec 17): a `TripStage` above the navigator, outliving both pages, moves everything
  by the route's own animation (0 Library, 1 Now playing). The cover leaves the drum, swings out
  on a curved path (`pathOf`), spins one turn, lifts toward you, rounds into a disc and the
  plate's face comes up over it, landing leaning back like the plate. Moko hops three times
  along its own path down to the plate. The Library sinks back and dims; Now playing fades in and
  rises in the first half. Back is the same in reverse: the back button, an edge swipe from the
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
- Saving between app runs (the creature and history live in memory)
- Editing workouts or making new ones; real artwork for covers
- The real 3D creature model (see above)
- Sound and haptics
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
