/// The grounds the artwork plays on. Each has its own colours.
enum Ground { pink, yellow, mint, lilac, night }

/// Something drawn on the artwork's canvas. The painter switches over these, so a new kind of
/// actor does not compile until it can be drawn.
///
/// Every actor's pose is in design px from the middle of the stage, y down.
sealed class Actor {
  const Actor();
}

/// The weight plate, which is in every scene. Pose: `x`, `y`, `r`, `rotate` (its face turning),
/// `squash` (above 0 is flatter along `lean`, in degrees).
final class PlateActor extends Actor {
  const PlateActor();
}

/// A copy of the plate that trails it, 1 the closest. Same pose as the plate.
final class EchoActor extends Actor {
  final int order;
  const EchoActor(this.order);
}

/// A line that can curl into a ring: the floor, the rest ring, a band and the beam are all this one.
/// Pose: it starts at `x`, `y` toward `rotate`, is `length` long and `width` thick, and turns by
/// `curl` of a full circle on its way. `drain` is the share of it used up, `sag` how far its middle
/// hangs down, and `wave` how far it swings sideways over its first `span`.
final class LineActor extends Actor {
  const LineActor();
}

/// One more band beside the line, drawn the same way.
final class BandActor extends Actor {
  final int index;
  const BandActor(this.index);
}

/// The next ground, spreading as a circle. Pose: `x`, `y`, `r`, and `rim`, the width of the bright
/// edge ahead of it.
final class WashActor extends Actor {
  final Ground ground;
  const WashActor(this.ground);
}

/// A slab, by its place in the scene. Pose: `x`, `y`, `w`, `h`, `rotate`.
final class SlabActor extends Actor {
  final int index;
  const SlabActor(this.index);
}

/// The floor below the line, on [ground]. Pose: `y`, and `sag` as on the line.
final class FloorActor extends Actor {
  final Ground ground;
  const FloorActor(this.ground);
}

/// A calm disc behind the plate, 0 the smallest. Pose: `x`, `y`, `r`.
final class RippleActor extends Actor {
  final int index;
  final Ground ground;
  const RippleActor(this.index, this.ground);
}

/// The set's number, huge behind the scene. Pose: `x`, `y`, `scale`, `opacity`.
final class NumberActor extends Actor {
  final int value;
  final Ground ground;
  const NumberActor(this.value, this.ground);
}
