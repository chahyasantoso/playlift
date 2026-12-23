# What Playlift needs from gerak-flutter

A running list of gaps, bugs and rough edges in gerak-flutter found while building Playlift, so
they can be fixed in gerak itself. Each entry says what happened, what Playlift does about it
for now, and what would fix it in gerak. When a fix lands in gerak, bump the pin in
`pubspec.yaml`, remove Playlift's workaround, and move the entry to **Done**.

Pinned gerak-flutter: `983c14e` (Dec 23, 2026), main after PR 35 merged.

## Open

Found while moving Playlift to gerak `983c14e` (Dec 23, 2026), named A to H. They were sent to the
gerak-flutter project. Most important first.

### A. A pose that leaves a key out keeps its old value, and nothing warns about it (pitfall, high)

- **What happened:** Playlift's page fade returned `{opacity, veil}` normally and only `{opacity}`
  when calm. With "Remove animations" switched on while the app was open, `veil` stayed at 1 and
  two pages were blank. Tests that start calm pass, so it hid.
- **Playlift now:** every calm pose names every key, and `test/reduced_motion_test.dart` compares
  the keys of both versions.
- **Fix in gerak:** say under "Reduced motion" in the guide that a move returns the same keys at
  every `t`, calm version included. In debug, warn when a run stops writing a key it wrote before,
  or put a key that disappears back to its identity.

### B. The scene check can't switch reduced motion while a scene runs (gap, medium)

- `checkScene(calm: true)` is calm from the start, which is exactly the case that worked in A.
- **Fix in gerak:** a script step such as `{"calm": true}`.

### C. "Only fades" is not what users see for page transitions (documentation, medium)

- **What happens:** with Android's "Remove animations" on, Flutter shortens normal animation
  controllers to 5% of their length, and `GerakPageRoute` lets it, on purpose. Playlift's 260 ms fade
  measured about 13 ms, so pages appear at once. The user noticed and asked if it was normal. The guide
  says the ready-made transitions "only fade" under reduced motion; by the code they go the same
  way, but that was not measured.
- **Fix in gerak:** say in the guide that appearing at once is the answer to "Remove animations",
  and that motion on the engine's own clock keeps its length. A real fade needs a controller with
  `AnimationBehavior.preserve`.

### D. `FrameLog` counts waiting as slowness at the end of a stretch (rough edge, medium)

- **What happens:** it keeps counting frames for a while after the landing. When nothing needs
  drawing, the next frame comes 100 or 125 ms later and is listed as slow, with a UI time of 5 ms.
  It looks like a stutter and isn't. The "slow" count is also hard to use: smooth movements still had
  5 to 20 slow frames out of about 100.
- **Fix in gerak:** leave out gaps where no frame was asked for, and add a line for the middle of
  the movement alone (10% to 90%): longest gap and worst GPU time. That line matched what the user
  felt. Doing this first makes the log much easier to read.

### E. `GerakReorder` doesn't tell a row where it is shown during a drag (gap, low)

- `ReorderItemContext.index` stays the old place until the drop, so a row that shows its number has
  to work out its new one from `DraggingReorder.fromIndex` and `targetIndex`.
- **Playlift now:** `_shownAt` in `lib/src/ui/editor_screen.dart`.
- **Fix in gerak:** a `shownIndex` on `ReorderItemContext`.

### F. `GerakReorder` builds every row again on each change of the drag (performance, low)

- Playlift keeps each row's widget and hands back the same one while nothing it shows has changed.
  With that, a drag with scrolling took at most 13 ms UI on the phone. Without it was not measured.
- **Fix in gerak:** document the pattern, or build only the rows whose context changed.

### G. No way back from `rubberBand` (gap, low)

- To catch something with a finger while it is stretched past its end, you need the pull that gives
  that stretch. Playlift inverts the formula by hand and repeats its 0.55, which breaks silently if
  gerak changes it (`_unbanded` in `lib/src/state/library_controller.dart`).
- **Fix in gerak:** an `unband` next to `rubberBand`.

### H. Drawing a page once before it moves is only built into the ready-made transitions (gap, low)

- A page that gerak moves itself does it by hand: opacity 0.004 for the first 2% of the way, then 0
  until it shows. Playlift's own flights copy that (`firstLook` in `lib/src/motion/trip_motion.dart`,
  also used in `grow_motion.dart`).
- **Fix in gerak:** offer it next to `PageVeil`.

### What Playlift still does itself, on purpose

- The cover's flight onto the plate and into the editor (it spins, turns into a disc and flips,
  which no ready-made flight does).
- The mini player's growth (`lib/src/motion/grow_motion.dart`, on `MorphBox`). If a second app needs
  it, a ready-made "grow a page out of a bar" would be worth having in gerak.

## Done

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
