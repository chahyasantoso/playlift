# Playlift: handover

Read this first, then PLAN.md. Update this file at the end of every milestone.

## Status (2026-12-21, Jakarta)

Summary: milestones 1 to 8 are done and on main, Moko is dormant (off by default), and the queue,
past-session and Add panels are real bottom sheets. Reusable parts are in: the shared widgets and
`TypedText`. CI runs analyze and test on every PR. The dated entries below are the log.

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
  `docs/gerak-feedback.md`. Entries 1 to 19 are Done. Open: 20 and 21, about its frame-cost
  check, and 22 and 23, about reduced motion (22 is why rows move through `parts/glide.dart`). Add to it whenever gerak gets in the way, and drop the
  workaround when a fix lands.

- gerak-flutter is a git dependency pinned to `f7c67e5` (Dec 23), gerak-flutter main after
  PR 31 merged. flutter_scene is 0.25.1, whose world is right-handed. Pub needs the
  same commit on all three entries (gerak, gerak_flutter, gerak_scene), so change them together.
  The examples there were trimmed on Dec 21 to `shop`, `jar` and `blocks`.
- The look is modular (PLAN.md, "Looks"): screens read `Look.of(context)`, motion never does.
  The user asked for this on Dec 17 so they can keep exploring the look.
- Tests run through the Very Good CLI test tool in this environment; a hook blocks
  `flutter test` and `flutter create` in the shell.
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
