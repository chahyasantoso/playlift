# What Playlift needs from gerak-flutter

A running list of gaps, bugs and rough edges in gerak-flutter found while building Playlift, so
they can be fixed in gerak itself. Each entry says what happened, what Playlift does about it
for now, and what would fix it in gerak. When a fix lands in gerak, bump the pin in
`pubspec.yaml`, remove Playlift's workaround, and move the entry to **Done**.

Pinned gerak-flutter: `f7c67e5` (Dec 23, 2026), main after PR 31 merged.

## Open

Found while chasing the stutter in Playlift's flights on a 120 Hz phone (Playlift PRs 18 and 21, Dec 23, 2026). Nothing in gerak covers these yet.

- **29. Page transitions shrink and grow live text (performance, high)** Flutter's graphics engine draws each letter again for every size it is seen at, in small steps, and keeps them in one store that has to grow when it is full. Playlift's Library shrank by 7% behind an opening page. In a software run of the same engine, 74 frames of four flights drew new letters and the store grew once in the middle of a flight. With the page kept at its size it was 3 frames, and no growth. The phone had shown a pause of 0.1 s in the first workout opened. It didn't come back in the 14 flights logged after the fix, which had one fresh start of the app. gerak's own page presets do the same: `fadeThrough` (0.92 to 1), the scaled shared axis (0.8 to 1, and 1 to 1.1 for the covered page) and the predictive back. Playlift doesn't use them, and its Library keeps its size (`libraryPageAt`). Fix: scale a picture of the page while it moves, or offer the presets without the scale. The guide's "Keeping it smooth" should say it too, for any large piece of text that changes size.
- **30. Page transitions fade whole pages through a layer (performance, high)** The guide says that a fade costs a layer, and the shared axis and `fadeThrough` presets put the whole page in an `Opacity`. In Playlift two such pages faded across each other, and the phone's graphics side took 17 to 34 ms a frame just then. Its limit is 8.4. Playlift draws the pages' own colour over the page instead (`PageVeil`), one page after the other, which costs a plain rectangle and looks the same on pages with a flat background. Fix: a veil colour on `RouteMotion`, used in place of the page's opacity, and the widget for an app's own transitions.
- **31. A held-up frame still makes a flight jump, on the way back and midway (gap, medium)** PR 32 makes an opening wait for its page, and nothing else. In Playlift the way back was hit as well: saving a new album held its first frame up for 184 ms, that counted as flight, and the cover leapt ahead. Playlift's `SteadyRoute` waits at the start both ways, and lets no later step be longer than 33 ms until it has given up 150 ms in all. A close by hand is left alone. Fix: do the same in `GerakPageRoute`, both ways.
- **32. A page that fades in late is first drawn in the middle of the transition (performance, medium)** At opacity 0 Flutter doesn't draw a page at all, so its first drawing, 5 to 9 ms in Playlift, falls on the frame where the fade starts. In `fadeThrough` and the shared axis that is 35% of the way in. Playlift draws the page at opacity 0.004 for the first 2% of the flight, while hardly anything moves. The very first frame is too early, since Flutter only lays the page out in it when the app has a `HeroController`, as `MaterialApp` does. Fix: do so in the presets.
- **33. Nothing says why a frame was slow (idea, medium)** `GerakPerfOverlay` shows the worst frame times, but not when they came or what happened then, and drawing it costs work on every frame. A stutter that comes now and then can't be caught by eye. Playlift's `lib/src/perf/flight_log.dart` writes each flight's slow frames to the phone's log, with the time each part took, how far the flight was, and what was built, drawn or sent to the phone in them. That is what found every cause above except the letters. Fix: a recorder like it in gerak_flutter, off unless asked for, that an app can add its own notes to.
- **34. `checkCost` can't see what a frame costs the graphics side (gap, low)** It reports a page that fades through a layer, but not text that changes size on every frame (29). Fix: report a node with text under it that is drawn at more than a few sizes in one move.

## Fixed in gerak, waiting to be merged

In gerak-flutter [PR 32](https://github.com/chahyasantoso/gerak-flutter/pull/32). Once it is merged, bump the pin and drop the workarounds named here.

- **20. `checkCost` counts a page that isn't drawn (rough edge, low)** Pages that an opened opaque route covers are skipped. Playlift lets its pages through by name for now (`pageFades` in `test/support/player_tests.dart`).
- **21. A disposed `Timeline` still counts as awake (rough edge, low)** It disposes its inner engine. Playlift names its rest rings and set clocks in `idle` for now (`runsOn`).
- **23. `SheetCascade.calm` is fixed when it is built (gap, low)** It follows the engine's reduced motion, also when that changes later. Met in Playlift's reduced motion step, which isn't merged yet.
- **25. `GerakReorder` tells of a move only once the row has come to rest (gap, medium)** `onReorder` runs at the drop. Leaving the page in the half second before that lost the move. Playlift's editor step, which isn't merged yet, works around it (`EditorController._settleMove`).
- **27. `GerakPageRoute` counts the building of its page as part of the opening (gap, medium)** The opening runs from the frame after the build (`waitsForPage`). Playlift has its own for now (`SteadyRoute`), and needs it until 31 is done too.
- **28. Nothing reports a picture that is taken again with nothing changed (gap, medium)** `checkCost` does. Playlift's covers stuttered because five of six pictures were taken again each time the title changed. The cause was in Playlift, but no check showed it.

## Done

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
