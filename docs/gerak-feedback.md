# What Playlift needs from gerak-flutter

A running list of gaps, bugs and rough edges in gerak-flutter found while building Playlift, so
they can be fixed in gerak itself. Each entry says what happened, what Playlift does about it
for now, and what would fix it in gerak. When a fix lands in gerak, bump the pin in
`pubspec.yaml`, remove Playlift's workaround, and move the entry to **Done**.

Pinned gerak-flutter: `150cdfb` (Dec 23, 2026), the head of PR 31 on top of main `9e7e57c`.

## Open

- **20. `checkCost` counts a page that isn't drawn (rough edge, low)** A page faded to 0.35 under an opaque route that has fully opened is reported as a costly fade for as long as the route is up (1,815 frames), though Flutter draws nothing of it. Playlift lets `library page` through by name (`pageFades` in `test/support/player_tests.dart`), so a real fade of that page goes unseen too. Fix: skip what an opaque route covers, as the overlap check does.
- **21. A disposed `Timeline` still counts as awake (rough edge, low)** `Timeline.dispose()` leaves its inner engine undisposed, so `checkCost` lists every rest ring and set clock a walk ever started under "awake at rest". Nothing runs, so it costs no frames. Playlift names them in `idle` (`runsOn`). Fix: dispose the inner engine with the timeline.

## Done

- **26. A touch between frames made the time steps uneven (bug, medium)** `FrameClock` let a touch handled just after a vsync push that frame's time past it, by however late the UI thread was, so the covers stepped unevenly under a finger. Fixed in gerak PR 31: between frames that follow one another, `now()` stays at the last frame's time.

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
