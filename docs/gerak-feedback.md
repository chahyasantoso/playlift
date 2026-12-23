# What Playlift needs from gerak-flutter

A running list of gaps, bugs and rough edges in gerak-flutter found while building Playlift, so
they can be fixed in gerak itself. Each entry says what happened, what Playlift does about it
for now, and what would fix it in gerak. When a fix lands in gerak, bump the pin in
`pubspec.yaml`, remove Playlift's workaround, and move the entry to **Done**.

Pinned gerak-flutter: `1571b24` (Dec 23, 2026), main after PR 39 merged.

## Open

### 36. A digit that is already rolling ignores "Remove animations" (rough edge, low)

- **What happens:** `RollingCount` starts no new roll with reduced motion, but one under way when the
  setting is switched on rolls to its end, up to about a third of a second. `checkScene`'s calm step
  reports it as "reduced travel" of `roll in` and `roll out`.
- **Playlift now:** nothing, it is over before anyone sees it. The walk in
  `test/reduced_motion_test.dart` switches the setting between two ticks of the clock.
- **Fix in gerak:** let both rolls go to their end when `start.calm` is true.

### What Playlift still does itself, on purpose

- The cover's flight onto the plate and into the editor (it spins, turns into a disc and flips,
  which no ready-made flight does).
- The mini player's growth (`lib/src/motion/grow_motion.dart`, on `MorphBox`). If a second app needs
  it, a ready-made "grow a page out of a bar" would be worth having in gerak.

## Done

In gerak-flutter `1571b24` (PRs 38 and 39, Dec 23, 2026), found while moving to `983c14e` and named A to H:

- **A. A pose that leaves a key out keeps its old value, and nothing warned about it (pitfall, high)** Debug builds print it and every `checkScene` reports it ("dropped keys"). It finds none in Playlift. `test/reduced_motion_test.dart` still compares the keys of the calm poses.
- **B. The scene check couldn't switch reduced motion while a scene runs (gap, medium)** `{"calm": true}` is a step. A walk in `test/reduced_motion_test.dart` switches it on and off on the Library and on Now playing.
- **C. "Only fades" is not what users see for page transitions (documentation, medium)** The guide says pages appear at once with animations removed.
- **D. `FrameLog` counted waiting as slowness (rough edge, medium)** Idle gaps are left out, and each stretch gets a line for its middle, 10% to 90%.
- **E. `GerakReorder` didn't tell a row where it is shown during a drag (gap, low)** `ReorderItemContext.shownIndex`. `_shownAt` is gone.
- **F. `GerakReorder` builds every row again on each change of the drag (performance, low)** The guide shows the pattern that Playlift uses: keep a row's widget while nothing it shows has changed.
- **G. No way back from `rubberBand` (gap, low)** `unband`. Playlift's copy of the formula is gone.
- **H. Drawing a page once before it moves was only built into the ready-made transitions (gap, low)** `firstLook`. Playlift's own is gone.
- **The hunt for stutter as a skill (idea)** `gerak-smooth`, next to `gerak` and `gerak-check`, in `.claude/skills`. `dart run gerak_flutter:skills` writes them again after a gerak update.

In gerak-flutter `983c14e` (PR 35, Dec 23, 2026):

- **35. `checkCost` failed on text that had left the screen (bug, medium)** Any walk with a sheet or a page threw. The check is on now, and `smallTexts` in `test/support/player_tests.dart` names the few small pops it finds on purpose: the big button, a shelf card and a picked-up row.

In gerak-flutter `e1459d2` (PRs 32 and 33, Dec 23, 2026):

- **20. `checkCost` counted a page that isn't drawn (rough edge, low)** Covered pages are skipped. `pageFades` names only Done's panel and the controls now.
- **21. A disposed `Timeline` still counted as awake (rough edge, low)** It disposes its inner engine. `runsOn` no longer names the set clock.
- **23. `SheetCascade.calm` was fixed when it was built (gap, low)** It follows the engine's reduced motion, also when that changes later.
- **25. `GerakReorder` told of a move only once the row had come to rest (gap, medium)** `onReorder` runs at the drop.
- **27. `GerakPageRoute` counted the building of its page as part of the opening (gap, medium)** and **31. A held-up frame made a flight jump, on the way back and midway (gap, medium)** `waitsForPage`, both ways. Playlift's `SteadyRoute` is gone.
- **28. Nothing reported a picture that is taken again with nothing changed (gap, medium)** `checkCost` does. It found one more in Playlift: a change of look took all covers' pictures again on some 24 frames, as they followed Material's text style, which fades. Now each is taken once.
- **29. Page transitions shrink and grow live text (performance, high)** and **32. A page that fades in late is first drawn in the middle of the transition (performance, medium)** The presets move a picture of the page, and draw a late page once at the start. Playlift uses none of them; its own flights do the same.
- **30. Page transitions fade whole pages through a layer (performance, high)** `PageVeil`, and `veil:` on the presets. Playlift's own `PageVeil` is gone.
- **33. Nothing said why a frame was slow (idea, medium)** `FrameLog`. `lib/src/perf/flight_log.dart` only tells it when a flight starts and lands; its lines start with `FRAMES`.
- **34. `checkCost` couldn't see text that changes size (gap, low)** It reports it.

- **26. A touch between frames made the time steps uneven (bug, medium)** `FrameClock` let a touch handled just after a vsync push that frame's time past it, by however late the UI thread was, so the covers stepped unevenly under a finger. Fixed in gerak PR 31: between frames that follow one another, `now()` stays at the last frame's time.
- **22. `relayout` left widgets at their old places with reduced motion (bug, high)** They were drawn, and tapped, one move away. Fixed in gerak PR 31.
- **24. Taking an item off a `GerakReorder` used a disposed node (bug, high)** The node now goes after the frame. Fixed in gerak PR 31.

In gerak-flutter `2ec2325` (PRs 24 to 28, Dec 21, 2026):

- **5. `Eased` covers only opacity, offset and scale (gap, medium)** `EasedValue` (with `EasedValue.color`) and `GerakSwitcher`. The big button's fill and face change on the engine in place of `AnimatedContainer` and `AnimatedSwitcher`.
- **7. Motion inputs are untyped, and turning a part off takes hand-written no-ops (rough edge, low)** `Input0`, `Input` and `inputsOf` in `package:gerak/tools.dart`. Moko's are `MokoInputs`, and `MokoInputs.asleep()` replaces `mokoAsleep`. `tool/moko.json` passes `cheer` its delay.
- **8. `gerak_scene` pins `flutter_scene` 0.24.6 (upkeep, low)** flutter_scene 0.25.1. Its world is right-handed now, so Moko's camera stands at -z and its turn runs the other way. Moko's model keeps its values, because 0.24 drew glTF models under a mirror.
- **11. One node can't be shown in two places (gap, low)** `Moved.mirror`. The queue's small plate mirrors `plate spin`, and `queue plate` is gone.
- **19. A swipe-aside row (idea, low)** `SwipeAside` and `swipedAside` in gerak_flutter. Playlift's copy is gone, and the queue's "Later" asks `swipedAside`.

Fixed in gerak-flutter `112ddbb` (Dec 21, 2026):

- **1. `checkScene` lets its fake clock run ahead when nothing moves (bug, high)** `checkScene` times frames from the test's fake clock. `EveryFrame` is gone.
- **2. A `Moved` whose node no element has written draws at full strength (pitfall, high)** `GerakNode(rest:)` and a "drawn unmoved" finding. `PlayerStage` still makes the guide layer's element at once, which is still right.
- **3. `RollingCount` cannot reserve room for a set number of digits (gap, medium)** `RollingCount(minDigits:, pad:)`, and a restyle redraws. `RollingNumber` keeps only the `after:` delay.
- **4. `GerakPageRoute` has no hook for "fully open" (gap, medium)** `GerakPageRoute.onShown`. `PlayRoute` and `EditRoute` end the trip there.
- **6. `onValue` is not exported by `gerak_flutter` (rough edge, low)** `gerak_flutter.dart` exports `onValue` and `valueAsPose`. `motion/moves.dart` still re-exports `onValue` (and `SheetCascade`) for the pure-Dart motion files.
- **10. A rotating node's box trips the overlap check (rough edge, medium)** The overlap check tests a node turned about its centre by its upright box. `'plate spin'` left `playOverlap`.
- **12. Every sheet re-builds the same row cascade (gap, medium)** `SheetCascade` in `package:gerak/moves.dart`. `SheetRows` is gone.
- **13. Animated typed text belongs in gerak_flutter (idea, medium)** `TypedText` in gerak_flutter, on `EditableText`, with `LetterMoves` presets. Playlift's copy and `typed_motion.dart` are gone; `test/typed_text_test.dart` now checks gerak's under material_ui.
- **14. `RollingCount` is costly when many counts change at once (performance, to measure)** `RollingCount` reuses unchanged digits (about a third of the rebuild cost in debug). Check the release feel on the phone.
- **15. A `Moved` rebuilds and repaints its parent on every pose (performance, to measure)** `Moved` reads its pose in render objects (no rebuild per pose), and `Moved(repaintBoundary:)`. Check the release feel on the phone.
- **16. Findings name `RollingCount`'s digits only as `roll in#N` (rough edge, low)** `RollingCount(name:)`, and findings name the nearest named node (`roll in#19 (in track 3)`).
- **17. The cover flow's `BentMesh` and `Snapshot` are copied from an example (export, medium)** `BentMesh`, `Snapshot` and `cardMatrix` exported from gerak_flutter. `lib/src/ui/curved/` is gone.
- **18. `SplitTitle`: letters that swap out and in (idea, medium)** `SwapText`. `SplitTitle` is gone.
- **9. Nothing ties a gerak element to a route's value in one call (gap, medium)** `routeValue(value:)`. Each sheet's motion is built once in its stage against a value of its own (`queue.share`, `recentShare`, `addShare`), and `SheetFollow` binds the route to it on open and sets it back to 0 when the sheet goes. The queue keeps `open(share)` for the check, which drives that same value.
