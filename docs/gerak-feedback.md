# What Playlift needs from gerak-flutter

A running list of gaps, bugs and rough edges in gerak-flutter found while building Playlift, so
they can be fixed in gerak itself. Each entry says what happened, what Playlift does about it
for now, and what would fix it in gerak. When a fix lands in gerak, bump the pin in
`pubspec.yaml`, remove Playlift's workaround, and move the entry to **Done**.

Pinned gerak-flutter: `112ddbb` (Dec 21, 2026).

## Open

### 5. `Eased` covers only opacity, offset and scale (gap, medium)

- **What happens:** the guide says to use `Eased` instead of Flutter's implicit animations. But
  Playlift's big Play/Done button changes colour and shape (circle to squircle) with
  `AnimatedContainer`, and swaps its face with `AnimatedSwitcher` (fade and scale). `Eased` can do
  neither, so they stay on Flutter's own tickers, beside gerak's frames.
- **Workaround here:** none. They stay as they are; the scene check doesn't flag them because
  they change no transform or opacity on the node.
- **Fix in gerak:** a gerak-run switcher (old child out, new child in, on the engine), and a way to
  ease a colour or another lerpable value (`Eased.value<T>(lerp:)`).

### 7. Motion inputs are untyped, and turning a part off takes hand-written no-ops (rough edge, low)

- **What happens:** `MotionInputs` is `Map<String, Function>`. To switch Moko off, Playlift wrote
  `mokoAsleep`, a map of the same keys whose functions do nothing. A typo in a key or a wrong
  argument count only fails at run time.
- **Workaround here:** `mokoAsleep` in `lib/src/features/moko/motion/moko_motion.dart`.
- **Fix in gerak:** a helper that makes a "does nothing" twin of a set of inputs
  (`MotionInputs.idle(of: inputs)`), or typed inputs.
- **Dec 21:** gerak now has `idleInputs(inputs)`. Playlift keeps `mokoAsleep` for now: making
  `idleInputs(mokoWith(scene))` would build Moko's elements just to read their names.

### 8. `gerak_scene` pins `flutter_scene` 0.24.6 (upkeep, low)

- **What happens:** `flutter_scene` 0.25.1 is out. Playlift has to pin the same version as
  gerak_scene.
- **Fix in gerak:** move gerak_scene to 0.25.x and check the shop example on a phone.
  This matters again only once Moko wakes.

### 9. Nothing ties a gerak element to a route's value in one call (gap, medium)

- **What happens:** `routeValue` gives a `Value` that follows a bottom sheet beautifully, finger
  included. But motion is built once, in a stage, and a sheet's route exists only while it is
  open, so each opening has to re-run every element's `onValue` with the new `Value` as its
  time. And `MotionInputs` can only take numbers, so the scene check (`gerak_flutter:check`) can't
  be handed the route's value: the queue keeps an `open(share)` input just for the check.
- **Workaround here:** `QueueMotion.follow(share, order:)` and `LibraryStage.followRecent` re-run
  the elements on each opening; `queueWith` drives the same code from a plain value for the check.
- **Also found building the editor's Add sheet:** to make the track list slide down with the
  sheet, finger included, the editor had to own the sheet's `AnimationController`
  (`transitionAnimationController`) and read the sheet's size itself; `routeValue` alone didn't
  carry that. And opening, following and stopping the route's value was the same 25 lines in every
  sheet (the queue, a past session, Add).
- **Fix in gerak:** a value that can be re-pointed at another source (`engine.follow(value)` or a
  `Value.bind(source)`), so the motion is built once against it and the sheet only binds its
  route on open and unbinds on close. Playlift now gathers the lifecycle as `SheetFollow` (a State
  mixin), `SheetRow` and `showLookSheet` in `ui/look_sheet.dart`; together they are a ready
  "list that follows a sheet route" to port, with #12.
- **Dec 21:** gerak now has `routeValue(value:)`, which binds a route to a value made once, and
  `SheetCascade` (#12). Playlift uses `SheetCascade` but its sheets still make a new value and
  re-follow on each opening through `SheetFollow`; moving them to one bound value per sheet is
  left for later.

### 11. One node can't be shown in two places (gap, low)

- **What happens:** the queue's small plate should spin exactly as the big plate does. Drawing it
  with a `Moved` of the big plate's node made the check report a jump and a transform it
  didn't own. So it has its own node, `queue plate`, and `plate_motion` runs the same spin on
  both elements.
- **Fix in gerak:** a mirror (`Moved.mirror(node)`) that draws another node's pose without
  owning it, which the check knows to skip.

### 19. A swipe-aside row (idea, low)

- **What happens:** a row dragged sideways shows what will happen under it, then commits past a
  threshold: the queue's rows (send to Later, spring back) and the editor's tracks (swipe to
  remove) both do it, each with its own code, and they behave differently after the commit. Only the
  drag, the reveal and the threshold are common.
- **Fix in gerak:** a `SwipeReveal(background, threshold, onCommit)` helper, if more than one app
  needs it. Low value on its own.

## Done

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
