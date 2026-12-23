# Playlift: handover

Read this first, then PLAN.md. Update this file at the end of every milestone.

## Status (2026-12-23, Jakarta)

Summary: milestones 1 to 8 are done and on main, and Moko is dormant (off by default). Since then:
a workout keeps playing after you leave Now playing (a mini player, saved sessions, a buzz on a
locked phone), you can add exercises of your own and exercises counted in time, the Library holds
any number of workouts, and the motion runs on the newest gerak (`1571b24`) with one small open finding (36) in
`docs/gerak-feedback.md`. The queue, past-session and Add panels are real bottom sheets. CI runs
analyze and test on every PR. The dated entries below are the log.

- Done: the private repo, PLAN.md, this file, the README. The user agreed the plan on Dec 17
  ("push the plan and start").
- Milestone 1, Now playing: rebuilt on Dec 17 around the user's routine, then again the same
  day with Play and autoplay at their ask (PLAN.md, "How one exercise plays"): one big button
  that is Play, then Done with − and +, then the rest ring; the next set autoplays after each
  rest; each set's time is kept; Undo takes back a Play or a set; Log 12 under Play logs a set
  done already. The user said yes on Dec 17 ("push and start library"). Plate, Moko, queue motion pass
  `gerak_flutter:check`; the scene check is clean on the regular phone in both looks and with
  reduced motion (the user asked for one phone size on Dec 17; `phones` keeps all three); the
  reel (58 s) renders the same twice. 25 tests pass, analyze clean. Committed and pushed to main.
- Milestone 2, Library: built Dec 17 (PLAN.md, "As built"). The app opens on the Library; a cover
  opens Now playing with a plain cut, and back returns. Shelf and Moko motion pass
  `gerak_flutter:check`; the scene check is clean in both looks and calm; the reel (19 s) renders
  the same twice. Every test passes, analyze clean. The user said yes on Dec 17 ("Push and start transitions"); committed and pushed.
- Milestone 3, transitions: built Dec 17. `lib/src/motion/trip_motion.dart` (poses, checked clean
  with `tool/trip.json`), `trip_stage.dart`, `lib/src/ui/play_route.dart`, `trip_layer.dart`,
  `page_swipe.dart`. The flying Moko's parts are named `trip moko …` so the scene check never takes
  them for a screen's Moko. `tripOverlap` in the Library tests lets Now playing's page rest over
  the hidden Library's text. Every test passes, analyze clean, reel 22 s. The user said yes on Dec 17
  ("Push and start Done"); committed and pushed.
- Milestone 4, Done: built Dec 17 (PLAN.md, "As built"). New: `lib/src/state/moko_growth.dart`,
  `lib/src/motion/done_motion.dart` (+ `tool/done.json`), `lib/src/ui/done_panel.dart`,
  `test/done_test.dart`, `test/support/done_tests.dart`. PlayerController records the workout's
  time and calls `stage.showDone` on Finished. Moko's set landings now ease in from where the lane
  was (`_fromStart`), so a set autoplaying right after a Log doesn't jump. `play parts` joined
  `tripOverlap`. Every test passes, analyze clean, reel 40 s. The user said yes on Dec 17 ("Push it"); committed and pushed. All four milestones are done.
- Milestone 5, workout editor: built Dec 17 on the user's "Build it" (PLAN.md, "As built").
  The Library's last place is a blank + cover; holding a cover shows Edit. Workouts and their order
  are saved on the phone (`WorkoutStore`, shared_preferences); Moko's level is still in memory.
  `editorOverlap` lets the opaque editor page and the clipped rows rest over hidden text. The scene
  check is clean on the regular phone in both looks and calm; the reel renders the same twice.
  Every test passes, analyze clean, reel 27 s. The user said yes on Dec 17 ("Push it"); committed and pushed.
- Milestone 6, Moko: built Dec 17 on the user's "Start milestone 6" (PLAN.md, "Moko in 3D").
  The ember cub in four stages (`assets/moko/`, made by `tool/moko/*.py` in headless Blender),
  drawn in real time 3D with flutter_scene where the phone can (`lib/src/ui/moko/moko_3d.dart`)
  and as 2.5D cut-outs everywhere else (`moko_flat.dart`), both posed by the same rig through
  `moko_pose.dart`. The 3D body can't be checked in the cloud (no Flutter GPU): the tests, reels
  and sheets all show the 2.5D body. Growth is saved (`MokoGrowth.load`, key `playlift.moko`) and
  starts at level 4. Done plays the evolution (`done_motion.dart`, `moko_evolve.dart`). The
  evolve layers joined `playOverlap`, `libraryOverlap` and `doneOverlap`. 64 tests pass, analyze
  clean, Done reel 40 s. The user said yes on Dec 17 ("push proceed next"); committed and pushed.
- Milestone 7, history and remembered rest: built Dec 17 after "push proceed next" (PLAN.md,
  "As built" under milestone 7). `recentOverlap` (scrim and sheet) joined the library, done and
  editor overlap sets, and `done button` joined `tripOverlap`. A card that changes place with
  reduced motion fades out on its own `fade` lane on both its nodes, moves while unseen, then
  fades back in: the scene check reads each node's own opacity, not its parent's. 77 tests pass,
  analyze clean, Done reel 40 s, Library reel 26 s. The user said yes on Dec 17 ("Push it"); committed and pushed.
- Milestone 8, polish: built Dec 17 after "Start milestone 8" (PLAN.md, "As built" under
  Polish). Haptics and the plate click (`Feel`, saved under `playlift.feel` with whether the guide
  was seen), the first-run guide (tests pass `Feel(guided: true)` by default so older walks never
  see it), and deleting a workout with Undo. Guide and delete reels added. 90 tests pass, analyze
  clean. The user said yes on Dec 17 ("Push it"); committed and pushed.
- Gerak update and Moko asleep: Dec 20, on the user's ask (PLAN.md, "Gerak update and Moko put
  to sleep"). gerak pinned to `6881245`; routes are `GerakPageRoute`s; swipe-back and rolling digits
  come from gerak; stages call `engine.dispose()`. Moko lives in `lib/src/features/moko/` (its
  README says how to wake it) and is off by default; its growth is frozen and its assets are out of
  the app. The guide's veil no longer shows when no guide plays. 91 tests pass, analyze clean.
  Committed and pushed (95b0821).
- Real bottom sheets: Dec 20. The queue and a past session's details are Flutter modal bottom
  sheets. Their rows first followed the sheet's 250 ms slide one to one, which hid the stagger on
  the phone; now `SheetRows` (queue_motion.dart) gives each row two nodes: `<name> i` follows the
  route over the first 35% of a drag down (bottom row first), `<name> i in` plays a timed cascade
  once the sheet is 80% up. Checked on the phone (23122PCD1G). 91 tests pass, analyze clean.
- Each stage disposes its engine (`engine.dispose()`), then stops its own FrameClock before closing its writer, or a popped route's
  still-moving Moko writes after dispose. The hidden live covers sit 4000 px off screen so their
  text never lies under moving letters (the scene check counts it).
- Readable accent and clear done rows: Dec 20 (PLAN.md, same name). New look colour `accentMark`
  for the accent as text, icons and thin lines (Gallery: black ink); "Playing" is an accent pill;
  done rows lie flat with a filled tick. 100 tests pass, analyze clean.
- Shared widgets: Dec 20 (PLAN.md, same name). Text roles on the look (`caption`, `label`,
  `eyebrow`, `note`), `AccentButton`, `RollingClock`, `TitleBar`/`MoreMenu`, and `showLookSheet`
  with `SheetFollow` and `SheetRow` for all three sheets. 102 tests pass, analyze clean, contact
  sheets unchanged but for Back to Library's press highlight. Then `SwipeAside` (queue Later,
  editor remove) and `MiniPlate`; 105 tests pass.
- CI (PRs #1 and #4): `.github/workflows/ci.yml` pins Flutter 3.50.3 and runs `analyze` and
  `test` as parallel jobs. On PRs the dormant Moko tests (`test/features/moko`) run only if the PR
  touches Moko code, tests, assets, pubspec or workflows; pushes to main run everything.
- Editor's Add as a real bottom sheet (PR #3): `showModalBottomSheet` with gerak's `SheetCascade`
  rows (first `SheetRows`), a list that gives the sheet room and follows it, picks that drop in at the end of the list. The
  fake `_AddPanel` and `EditorController.showAdd` are gone.
- TypedText (PR #5): the workout name field was made reusable in Playlift first, then moved to
  gerak's `TypedText` in the Dec 21 bump (Playlift's copy is gone; `test/typed_text_test.dart`
  checks gerak's widget under material_ui). `tool/queue.json` drives the queue check with `open`
  and `drag`.
- gerak bump (Dec 21): pinned to gerak-flutter `112ddbb`, which took in Playlift's workarounds
  and copies (`docs/gerak-feedback.md`, Done). The titles are gerak's `SwapText`, the name field
  gerak's `TypedText`, the sheets' rows gerak's `SheetCascade`, the curved covers gerak's
  `BentMesh`/`Snapshot`, `RollingNumber` a thin wrapper on `RollingCount(minDigits:, pad:)`, and
  the routes end their trip in `onShown`. Each sheet's motion is built once against a value of its stage, which the sheet binds its route to on open. `EveryFrame` and the `plate spin` overlap allowance
  are gone. 105 tests pass, analyze clean. Then (Dec 21, later) the last five gaps: Moko's inputs
  are typed (`MokoInputs`), the queue's small plate is a `Moved.mirror` of `plate spin`, the rows
  use gerak's `SwipeAside`, the big button's fill and face change through `EasedValue` and
  `GerakSwitcher`, and flutter_scene is 0.25.1 (Moko's camera and turn flipped for its
  right-handed world). `Moved` now draws through its own render objects, so a
  test can't find a `Transform` or `Opacity` widget under a plain `Moved`.
- Workouts that keep playing (Dec 21 to 22, PLAN.md, "Workouts that keep playing"), from the UX
  review in Claude Doc "Playlift user flows: UX review". Three PRs: #15 (the session and its
  controller live at the app's level, a mini player on the Library, an in-progress question,
  `playlift.session` saved every step, resume on launch), #16 (nothing lost to one tap or a locked
  phone: undo, a rest that carries over, the lock-screen countdown and buzz, wakelock, an autoplay
  switch) and #17 (fix a set, add one, keep what changed). A workout counts as in progress from
  its first Play or Log, not from opening it. The mini player only shifts the covers, never
  resizes the cover flow: resizing it retook about 100 cover pictures and stuttered.
- Smooth flights (#18, #21, Dec 22 to 23): opening a workout stuttered because the first frame
  builds the whole of Now playing and that time counted as flight. Now: the flight waits for its
  page (`SteadyRoute`), one page fades at a time under a `PageVeil` instead of an opacity, the
  Library keeps its size during a flight, the plate's face is one picture, and the click sounds
  stop asking for their position (`positionUpdater = null`). The phone log of 6f2ef52 had no
  graphics frame over 23 ms (129 ms before).
- Your own exercises and timed exercises (#19, #20, Dec 23; PLAN.md, "Your own exercises" and
  "Timed exercises"): an exercise of the user's own kept in a "Yours" list, and a Reps or Time kind
  (Plank is 3 x 0:45). Saved as `seconds` beside `reps`. **A build from before these two PRs drops
  the "Yours" list at its first save and turns timed exercises into 1 rep, so never install one
  over a phone that has them.**
- Buzz on a locked phone (#22): Xiaomi's HyperOS freezes an app about 5 s after it leaves the screen
  and holds its alarms, so a scheduled buzz never came unless Battery saver was "No restrictions".
  While a hold or rest runs and the app is away, `WorkoutService.kt` (a foreground service of type
  `specialUse`, with a wake lock) counts it down and buzzes. Google Play will ask what it is for
  before a store release.
- No workout limit (#24, Dec 23): the Library stopped at 12 workouts and hid its add card. Now the
  New workout cover stays at the end of the shelf and is also in the ⋯ menu. Only the covers
  within 6 places of the front have a motion node and a picture (`LibraryStage.near`), so tests
  with 60 and 200 workouts cost the same. gerak trap: a value set with `jump` and then without at
  the same clock time loses the jump, so the stage waits a frame (`_landing`). Known: on flicks of
  6,000 px/s or more a cover that has just come near can be up to 0.3 of a place off while it blurs.
- The new gerak, step by step (Dec 22 to 23, PLAN.md, "The new gerak and its features"): #18 the
  bump and frame-cost checks (`checkCost`, `smallTexts` in `test/support/player_tests.dart` names the
  small pops allowed on purpose), #23 gerak's `MotionPolicy` for reduced motion (live) and spring
  presets, #25 the Library's covers coast, stretch and tick (12 ms worst UI on the phone), #26
  the editor on `GerakReorder` (edge scroll, move up or down for screen readers; 13 ms worst).
  #27 the mini player grows into Now playing on gerak's `MorphBox` (`motion/grow_motion.dart`) and
  shrinks back, also when turned round halfway; opened from a cover the cover still flies as before,
  and when the workout ends the cover flies home. The page is only clipped and moved, never
  resized. All four steps are on main; 289 tests pass on main 6ad0798.
  With "Remove animations" on, gerak keeps the last value of a key a pose leaves out, so a calm pose
  must set every key the full one does (`test/reduced_motion_test.dart` guards it). Flutter cuts
  page transitions to 5% then, so pages appear at once; that is normal.
- Known: in Gallery, Now playing's set dots and rest ring are lime on off-white (fills, faint).

## How the user works

- Plan first: show a short plan and wait for an OK before editing. A new ask goes into PLAN.md
  first and is shown again.
- One milestone at a time. At the end of each, show the reel and the contact sheets, and stop for
  their yes before starting the next.
- Portrait phones only. Material widgets on every screen (`package:material_ui/material_ui.dart`).
- Commit and push only when asked.
- Write files with the file tools, not shell heredocs (Git Bash on Windows breaks them).
- They run the app on their PC (Windows) and an Android phone; gerak-flutter is cloned at
  `C:\Data\dev\gerak-flutter`.

## How to run

```sh
flutter pub get
flutter run                     # Android phone, or -d windows for the 412x892 window
# A phone build carries its commit, which the ⋯ menu's last line shows ("dev" without it):
flutter build apk --release --dart-define=COMMIT=$(git rev-parse --short HEAD)
# Add --dart-define=PERF=true for gerak's performance overlay, to look for stutter.
adb install -r build/app/outputs/flutter-apk/app-release.apk   # never `flutter install`: it wipes the data
flutter test                    # unit, widget, scene check and reel tests
flutter analyze
dart run gerak_flutter:check lib/src/motion/<file>.dart tool/<file>.json --name <entry> --text
# entries: plate, moko, queue (the *With functions take options the CLI can't pass);
# Moko's is lib/src/features/moko/motion/moko_motion.dart
flutter test --dart-define=SHEETS=true # contact sheets into build/sheets/
flutter test --dart-define=REEL=true   # 30 fps reels into build/reel/
```

To work on gerak and Playlift together, add a `pubspec_overrides.yaml` (ignored by git):

```yaml
dependency_overrides:
  gerak:
    path: ../gerak-flutter/packages/gerak
  gerak_flutter:
    path: ../gerak-flutter/packages/gerak_flutter
```

## Notes for the next session

- **Building an APK in the cloud (done once, it works):** install the Flutter 3.50.3 tarball,
  the Android cmdline-tools, then `platforms;android-36`, `build-tools;36.0.0` and
  `ndk;28.2.13676358`. `dl.google.com` must be allowed in the cloud environment's network (it is in
  the Default environment). A cold build takes about 6 minutes.
- **The signing-key catch:** the release build in `android/app/build.gradle.kts` is signed with the
  *debug* key of whichever machine builds it (`signingConfigs.getByName("debug")`, with a TODO), so
  a cloud APK carries the container's throwaway key and Android refuses to install it over the
  PC's copy ("signature mismatch"). Uninstalling first would erase the saved workouts. Two ways
  around it: (1) build side by side, with `applicationId dev.chahya.playlift.cloud` and the label
  "Playlift cloud", as a local edit that is not committed, so both apps sit on the phone with their
  own data; or (2) re-sign the APK with the PC's `debug.keystore`. Never commit a keystore.

- Rule (Dec 20): Flutter owns the container, gerak owns the motion. The queue and a past
  session's details are real modal bottom sheets (`showQueueSheet`, `showRecentSheet`); each
  sheet ties its rows and the page behind to its route with `routeValue` (rows via gerak's `SheetCascade`:
  a drag-following node plus a timed cascade, not the slide itself), and re-provides the
  stage and controller it needs, since the sheet's route sits above the page's providers. The
  editor's Add sheet follows the same rule. Anything new that is a container should be a Flutter
  widget first, with gerak moving what is inside and behind it.

- What Playlift needs from gerak-flutter (bugs, gaps, workarounds kept here) is tracked in
  `docs/gerak-feedback.md`. One small finding (36, Dec 23) is open; the rest is Done. Add to it whenever gerak gets in the way, and drop the
  workaround when a fix lands.

- gerak-flutter is a git dependency pinned to `1571b24` (Dec 23), gerak-flutter main after
  PR 39 merged. `dart run gerak_flutter:skills` puts gerak's own skills (gerak, gerak-check,
  gerak-smooth) in `.claude/skills`: run it again after each move of the pin. flutter_scene is 0.25.1, whose world is right-handed. Pub needs the
  same commit on all three entries (gerak, gerak_flutter, gerak_scene), so change them together.
  The examples there were trimmed on Dec 21 to `shop`, `jar` and `blocks`.
- The look is modular (PLAN.md, "Looks"): screens read `Look.of(context)`, motion never does.
  The user asked for this on Dec 17 so they can keep exploring the look.
- Tests: the user OK'd plain `flutter test` in every cloud thread of this project (Dec 22), but the
  Very Good plugin's hook still blocks it in the shell, also when the command sits after `&&` or
  inside a heredoc. Write the command into a script file with the file tools and run that.
- Measuring smoothness on the phone: build with `--dart-define=FLIGHTS=true` (no PERF) and read
  `adb logcat -s flutter`: `FRAMES` lines (`FLIGHT` before #23) list the slow frames of each page
  flight with what each part took, and a line for the middle of each flight, the one to judge by. They cover flights, not swipes: use `PERF=true` for those.
  Keep a flight's page from being resized or scaled, since a phone draws each letter again for every
  size it is seen at; fade a page with `PageVeil`, keep unchanged covers' widgets cached with a
  fixed text style.
- Cloud Android build, extra (Dec 23): install `platforms;android-37.0`. Maven Central rate-limits
  the cloud's address and answers 404 at random; a `~/.gradle/init.d` script that swaps
  `repo.maven.apache.org` for `https://maven-central.storage-download.googleapis.com/maven2/` fixes it.
- Install on the phone with `adb install -r`, never `flutter install` (it uninstalls and wipes the data).
- The shop example (`examples/shop` on `main`) is the model for
  structure, test helpers (`test/support/shop_tests.dart`: the three phones, `checkScene` walks,
  `expectTripReel`) and the rolling digits (`ui/parts/rolling_price.dart`).
- The cloud has no GPU, so nothing drawn by flutter_scene shows in cloud checks. That is why Moko
  starts as a widget creature on a 2D rig (PLAN.md, "The creature in the prototype").
- Flutter is not installed in a fresh cloud container; install it before milestone 1.
- Moko's arms are two-bone IK and nearly straight at the bottom of a rep, where small moves
  twist the elbows. `barLow` 36 and `barHigh` 8 keep the arms clear of both ends, so the quick
  set (`set(reps)`) checks clean; don't widen them without rerunning the Moko check.
- Moko's rest and cheer wait for the set to finish (PlayerStage's set clock), so they never cut
  the set short; Undo or a switch drops them.
- Rolling counts keep a fixed width per digit and a set number of digit slots, so nothing beside
  them shifts as they change, and they are drawn afresh on a look switch.
- The Very Good CLI test tool gives up waiting after 60 s but the run goes on: pass
  `file_reporter: json:build/results.json` and read that file when it's done.
- Phases are ready (waiting on Play), working, resting, finished. Events carry the app clock's
  ms (`PlayerStage.now`) so the domain stays pure; `Session.startedAt` is the set's start.
- Moko's `lift()` pumps on and on until `down()` or `rest()`; the plate stands still until a set
  plays. The set clock is the `set time` node; it fades in when it comes up, and it and Undo
  beside it have set widths so a look switch doesn't shift it (the scene check caught that).
