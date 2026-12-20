# What Playlift needs from gerak-flutter

A running list of gaps, bugs and rough edges in gerak-flutter found while building Playlift, so
they can be fixed in gerak itself. Each entry says what happened, what Playlift does about it
for now, and what would fix it in gerak. When a fix lands in gerak, bump the pin in
`pubspec.yaml`, remove Playlift's workaround, and move the entry to **Done**.

Pinned gerak-flutter: `6881245` (Dec 20, 2026).

## Open

### 1. `checkScene` lets its fake clock run ahead when nothing moves (bug, high)

- **What happens:** `pumpFrame` works out how far to pump from
  `binding.currentSystemFrameTimeStamp`, the time of the last frame Flutter *drew*. A test only
  draws a frame when one was asked for. When every gerak engine on screen is asleep, no frame is
  asked for, the timestamp stops, and each pump elapses more fake time than the one before. In
  Playlift's Now playing check the app's clock jumped about 30 s ahead after one tap, so the rest
  ring froze and the queue opened about 18 s late. The script's later taps then found nothing.
- **Why it hid until now:** Moko's breathing loop asked for a frame every frame. Any app whose
  screens can come fully to rest hits this.
- **Workaround here:** `test/support/every_frame.dart` wraps the app in a widget whose `Ticker`
  keeps a frame coming.
- **Fix in gerak:** time frames from the test's fake clock (`tester.binding.clock.now()`), or keep
  a running total of what was pumped, instead of the last drawn frame's timestamp. Add a
  regression test with a scene that comes fully to rest between steps.

### 2. A `Moved` whose node no element has written draws at full strength (pitfall, high)

- **What happens:** a `GerakNode` that no element has written yet has an empty pose, so `Moved`
  draws its child as it is: opaque and in place. Playlift's first-run guide layer (a dark veil and
  a caption) only got an element when a guide started, so the veil and caption showed over Now
  playing all the time. `checkScene` only lists it as a warning ("no element"), which doesn't make
  the report unclean.
- **Workaround here:** `PlayerStage` makes the guide layer's element at once, with its hidden rest
  pose.
- **Fix in gerak:** let a node carry a starting pose (`GerakNode(name:, rest: {'opacity': 0})`),
  or count a `Moved` that is visible and never written as a finding rather than a warning.

### 3. `RollingCount` cannot reserve room for a set number of digits (gap, medium)

- **What happens:** `RollingCount` gives each digit the widest digit's room, but only for the
  digits the number has now. Playlift's set clock and rest times need room for a fixed number of
  digits, right-aligned, so going from 9 to 10 shifts nothing beside it. They also need
  leading zeros for seconds (`0:07`).
- **Workaround here:** `lib/src/ui/parts/rolling_number.dart` (`RollingNumber`) measures the
  widest digit itself, wraps `RollingCount` in a fixed-width box, pads the text, and keys the
  widget by its style so a look switch redraws the number instead of rolling it.
- **Fix in gerak:** add `minDigits` (room kept, aligned to the end) and `pad` (leading zeros)
  to `RollingCount`, and redraw at once when the style changes. A start delay (`after:`) is the
  third thing it needs: Done's count-up waits before it rolls. PR #6 (pending) folds the clock
  into `RollingClock`, `clockText` and `RollingNumber(after:)` in Playlift; with these three
  options in gerak all of that shrinks to one-liners.

### 4. `GerakPageRoute` has no hook for "fully open" (gap, medium)

- **What happens:** `GerakPageRoute` has `onGone` for when the close finishes, but nothing for
  when the open finishes (`AnimationStatus.completed`). Playlift's trip has to remove its
  flyers once the page has landed.
- **Workaround here:** `PlayRoute.onRoute` and `EditRoute.onRoute` call `trip.end()` when `t >= 1`.
- **Fix in gerak:** add `onShown` (open finished), to go with `onGone`.

### 5. `Eased` covers only opacity, offset and scale (gap, medium)

- **What happens:** the guide says to use `Eased` instead of Flutter's implicit animations. But
  Playlift's big Play/Done button changes colour and shape (circle to squircle) with
  `AnimatedContainer`, and swaps its face with `AnimatedSwitcher` (fade and scale). `Eased` can do
  neither, so they stay on Flutter's own tickers, beside gerak's frames.
- **Workaround here:** none. They stay as they are; the scene check doesn't flag them because
  they change no transform or opacity on the node.
- **Fix in gerak:** a gerak-run switcher (old child out, new child in, on the engine), and a way to
  ease a colour or another lerpable value (`Eased.value<T>(lerp:)`).

### 6. `onValue` is not exported by `gerak_flutter` (rough edge, low)

- **What happens:** `gerak_flutter.dart` exports `package:gerak/gerak.dart` but not `moves.dart`,
  so an app needs both imports to use `onValue` and `valueAsPose`. Playlift had its own
  `onValue`, which clashed with gerak's once gerak added one.
- **Workaround here:** `lib/src/motion/moves.dart` re-exports gerak's `onValue`.
- **Fix in gerak:** export `onValue` and `valueAsPose` from `gerak_flutter.dart` too, since every
  route-driven page uses them now.

### 7. Motion inputs are untyped, and turning a part off takes hand-written no-ops (rough edge, low)

- **What happens:** `MotionInputs` is `Map<String, Function>`. To switch Moko off, Playlift wrote
  `mokoAsleep`, a map of the same keys whose functions do nothing. A typo in a key or a wrong
  argument count only fails at run time.
- **Workaround here:** `mokoAsleep` in `lib/src/features/moko/motion/moko_motion.dart`.
- **Fix in gerak:** a helper that makes a "does nothing" twin of a set of inputs
  (`MotionInputs.idle(of: inputs)`), or typed inputs.

### 8. `gerak_scene` pins `flutter_scene` 0.24.6 (upkeep, low)

- **What happens:** `flutter_scene` 0.25.1 is out. Playlift has to pin the same version as
  gerak_scene.
- **Fix in gerak:** move gerak_scene to 0.25.x and check the shop and arm examples on a phone.
  This matters again only once Moko wakes.

### 9. Nothing ties a gerak element to a route's value in one call (gap, medium)

- **What happens:** `routeValue` gives a `Value` that follows a bottom sheet beautifully, finger
  included. But motion is built once, in a stage, and a sheet's route exists only while it is
  open, so each opening has to re-run every element's `onValue` with the new `Value` as its
  time. And `MotionInputs` can only take numbers, so the scene check (`gerak_flutter:check`) can't
  be handed the route's value: the queue keeps an `open(share)` input just for the check.
- **Workaround here:** `QueueMotion.follow(share, order:)` and `LibraryStage.followRecent` re-run
  the elements on each opening; `queueWith` drives the same code from a plain value for the check.
- **Also found building the editor's Add sheet (PR #3):** to make the track list slide down with
  the sheet, finger included, the editor had to own the sheet's `AnimationController`
  (`transitionAnimationController`) and read the sheet's size itself; `routeValue` alone didn't
  carry that. And the opening, following and stopping of the route's value is the same 25 lines
  in every sheet (the queue, a past session, Add).
- **Fix in gerak:** a value that can be re-pointed at another source (`engine.follow(value)` or a
  `Value.bind(source)`), so the motion is built once against it and the sheet only binds its
  route on open and unbinds on close. PR #6 (pending) gathers the lifecycle in Playlift as
  `SheetFollow` (a State mixin), `SheetRow` and `showLookSheet`; together they are a ready
  "list that follows a sheet route" to port, with #12.

### 10. A rotating node's box trips the overlap check (rough edge, medium)

- **What happens:** the overlap check takes a node's drawn bounding box. A round plate that spins
  has a square box that grows to about 1.4× at 45°, so its corners "rest over" the top bar and
  the plate's own labels, though nothing visible overlaps. It only showed once the page moved
  under the queue's sheet (a still node isn't checked for resting).
- **Workaround here:** `'plate spin'` is in `playOverlap`, with a comment.
- **Fix in gerak:** let a `Moved` say its shape is round (`hitShape: circle`), or test overlap
  on the box before rotation about its own centre.

### 11. One node can't be shown in two places (gap, low)

- **What happens:** the queue's small plate should spin exactly as the big plate does. Drawing it
  with a `Moved` of the big plate's node made the check report a jump and a transform it
  didn't own. So it has its own node, `queue plate`, and `plate_motion` runs the same spin on
  both elements.
- **Fix in gerak:** a mirror (`Moved.mirror(node)`) that draws another node's pose without
  owning it, which the check knows to skip.

### 12. Every sheet re-builds the same row cascade (gap, medium)

- **What happens:** the queue, a past session's details and now the editor's Add sheet all do the
  same thing. Their rows fade and rise in one after another once the sheet is nearly up, and gather
  away over the first 35% of a pull down. Each needs two nested nodes per row, a wait for the
  route's value to cross a threshold, and a re-follow whenever the rows change order.
- **Workaround here:** `SheetRows` in `lib/src/motion/queue_motion.dart`, shared by all three.
- **Fix in gerak:** a `SheetCascade` (or `routeCascade`) in gerak_flutter that takes a
  `RouteValue` and an ordered list of row nodes, with the arrive threshold, the hold span and the
  calm fade as options. It pairs with #9.

### 13. Animated typed text belongs in gerak_flutter (idea, medium)

- **What happens:** `TypedText` (`lib/src/ui/parts/typed_text.dart`) is a text field whose letters
  each move on gerak. A new letter drops in and a deleted one falls away from where it stood.
  An unseen field takes the typing, and the widget draws a caret of its own. It now takes its
  engine, reduced motion and moves (`TypedMoves`) as parameters, so nothing in it is Playlift's.
- **What hosting it upstream would need:**
  - Build on `EditableText` rather than Material's `TextField`, so gerak_flutter needn't depend on
    Material. It also has to work with `material_ui`'s own `TextField`, which needs that package's
    `Material` above it.
  - Place a falling letter by its laid-out box (gerak's `place`) rather than by summing each
    letter's `TextPainter` width. Summing ignores kerning, ligatures and right-to-left text.
  - Follow the field's selection. Today the caret always sits at the end, and an edit in the middle
    redraws every letter after it as new.
  - Let `checkScene` name the letters (`letterName`) and treat the falling ones as leaving, not
    jumping.
  - Ship `TypedMoves` presets: drop, fade and type-writer.

### 14. `RollingCount` is costly when many counts change at once (performance, to measure)

- **What happens:** dragging a track row past another in the editor renumbers rows, and each
  renumbered row's counts rebuild. In a debug widget test, a frame where four rows rebuilt took
  about 95 ms, and about 40% of that went away when `RollingCount` was swapped for a plain
  `Text`. Playlift now rebuilds only the two rows whose numbers change, which brought the frame to
  about 35 ms, and the user found it smooth in a release build. This was measured in debug only.
- **Fix in gerak:** profile `RollingCount` in a release build. It could skip its work when a digit
  doesn't change, cache each digit's `TextPainter` by style, and leave the engine elements of digits
  that stay as they are alone.

### 15. A `Moved` rebuilds and repaints its parent on every pose (performance, to measure)

- **What happens:** `Moved` is a `ListenableBuilder` that builds a new `Transform` and `Opacity`
  each frame its node moves. With no repaint boundary in between, every frame repaints up to the
  page's boundary. A row held and dragged in the editor repaints the whole editor each frame.
- **Fix in gerak:** a render object that takes the pose directly (`markNeedsPaint` only, no
  rebuild), and an opt-in `repaintBoundary: true` for a `Moved` whose child is costly to paint.

### 16. Findings name `RollingCount`'s digits only as `roll in#N` (rough edge, low)

- **What happens:** the scene check caught a real one-frame jump. The editor's list started
  scrolling at full speed under a row that was dropping in. But the finding read
  `roll in#19 is drawn somewhere else for one frame`, which says nothing about which count it was.
  Finding it took bisecting.
- **Fix in gerak:** let `RollingCount` take a name (`RollingCount(name: 'track 3 reps')`) that its
  digit nodes carry, and have findings name the nearest named ancestor node.

### 17. The cover flow's `BentMesh` and `Snapshot` are copied from an example (export, medium)

- **What happens:** the Library's curved covers (`lib/src/ui/curved/`, `BentMesh` and
  `Snapshot`, a live picture of a widget drawn on a bent mesh) are copied from the helix example's
  `curved_card_layer.dart`, with a header saying so. Each app that wants curved cards copies the same
  pair, and a fix in one never reaches the other.
- **What stays in Playlift:** `CoverFlow` itself (it is tied to the Library and the trip).
- **Fix in gerak:** export `BentMesh` and `Snapshot` from gerak_flutter (or a `CurvedCard`
  that wraps both) with the helix example using it too. Then Playlift deletes its copies and bumps
  the pin.

### 18. `SplitTitle`: letters that swap out and in (idea, medium)

- **What happens:** Playlift's `SplitTitle` (the Library's front title, and Moko's `EvolveName`
  while dormant) is a title whose old letters lift out and new ones rise in, on gerak's `splitText`.
  It reads `MotionStage` from Provider and its moves are fixed, so it's Playlift's only.
- **Fix in gerak:** a transition for `SplitText` that takes an engine and moves (as
  `TypedMoves` does), shipped with an example and tests. It pairs with `TypedText` (#13) as one
  "letter motion" family.

### 19. A swipe-aside row (idea, low)

- **What happens:** a row dragged sideways shows what will happen under it, then commits past a
  threshold: the queue's rows (send to Later, spring back) and the editor's tracks (swipe to
  remove) both do it, each with its own code, and they behave differently after the commit. Only the
  drag, the reveal and the threshold are common.
- **Fix in gerak:** a `SwipeReveal(background, threshold, onCommit)` helper, if more than one app
  needs it. Low value on its own.

## Done

(none yet)
