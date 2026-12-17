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
- Look: the "Player" direction picked on Dec 9. Black, one orange accent, bold condensed type,
  the creature breaking out of its frame.
- Every move has a reduced motion version (`reducedMotion(context)`): cut or fade, never fly.
- No `Random()` in a move; scattered things use `seeded(seed)`.

## Dependencies

- gerak, gerak_flutter (and later gerak_scene) as git dependencies on
  `github.com/chahyasantoso/gerak-flutter`, `ref: main` (the shop example and its six gerak
  improvements were merged into `main` as `9c5e246`). `pubspec.lock` is committed, so a build
  uses the exact commit it was tested with; `flutter pub upgrade` moves it to the newest `main`.
- To change gerak and Playlift together on the PC, a `pubspec_overrides.yaml` (not committed)
  points the three packages at the local clone, such as `C:\Data\dev\gerak-flutter\packages\...`.
- material_ui, provider. Flutter 3.47 or newer.

## The data (made up, in the app)

- **Workout (album):** a name, a cover (colour and a bold title), and its exercises in order.
  Five to start: Arm day, Leg day, Push, Pull, Core.
- **Exercise (track):** a name, sets, reps per set, rest seconds. Example: Arm day has Barbell curl
  3x10, Hammer curl 3x12, Cable pushdown 3x12, Dips 3x8.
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

How one exercise plays:

1. Tap Rep for each rep. The count goes up by one per tap.
2. When the set's reps are reached, rest starts by itself.
3. Rest ends when its time is up or you drag the ring to skip it; the next set starts.
4. After the last set the exercise is ticked and the next unticked one in the queue plays.

## The screens and every move

The album cover is the thread through the app: it is carried from screen to screen, so every
transition has one clear star.

### Now playing (milestone 1)

- The cover becomes a weight plate: a round cover that spins while you work and slows to a stop
  during rest (`rotate`, with a `rotateX` tilt under `Perspective` so it reads as a disc in depth).
- Moko lifts a bar, its rig doing one rep each time you tap Rep (arms on `TwoBoneIk` holding the
  bar, a squash on the way down).
- The rep count rolls digit by digit, as the shop's rolling price does.
- The Rep button squashes on a spring when pressed (a `kick` on an add lane).
- Rest is a ring that drains, driven by a gerak `Timeline`; drag round the ring to skip ahead.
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

### Transitions (milestone 3)

- Library to Now playing: the tapped cover flies along a curved path (`along` on a `path`) and
  grows into the big player cover; the other covers sink back in depth.
- Moko walks across on a path to the player.
- Now playing back to Library (back button, back gesture): the same moves in reverse.

### Done (milestone 4)

- The stats (time, sets, reps, exercises) roll in with `splitText` over a confetti burst.
- Moko levels up with a pop and a glow when the finished session reaches a new level.
- The cover shrinks back into its place in the Library, stacked on top as your newest album.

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
   on its rig, and every Now playing move above. Starts on Arm day.
2. **Library:** the cover flow, Moko's stage and head turn, the split title, reorder. Tapping a
   cover opens Now playing with a plain cut (the flight comes in milestone 3).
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
