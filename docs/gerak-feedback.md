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
  to `RollingCount`, and redraw at once when the style changes.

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
- **Fix in gerak:** a value that can be re-pointed at another source (`engine.follow(value)` or a
  `Value.bind(source)`), so the motion is built once against it and the sheet only binds its
  route on open and unbinds on close.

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

## Done

(none yet)
