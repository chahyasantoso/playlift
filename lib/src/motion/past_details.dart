import 'package:gerak/moves.dart' show SheetCascade;
import 'package:gerak_flutter/gerak_flutter.dart';

import 'motion_stage.dart';
import 'queue_motion.dart';

/// The motion of a past session's details, for a stage whose screen opens them in their sheet:
/// the Library's, from Recently played, and Now playing's, from Done.
///
/// `recent behind` is the page under the sheet, which steps back as it comes up, and `recent row i`
/// the details' rows.
mixin PastDetails implements MotionStage {
  /// The sheet's way up, 0 shut and 1 open, which the sheet binds its route to.
  late final Value recentShare = engine.value(0);

  // Built once: the page steps back as the sheet comes up, finger included.
  late final GerakElement<GerakNode> _recentBehind =
      engine.element(node('recent behind'), queueBehindPose(0))..run(
        onValue,
        (double t) => queueBehindPose(t, calm: reduced),
        time: recentShare,
      );
  late final SheetCascade<GerakNode> _recentRows = SheetCascade(
    engine,
    node,
    'recent row',
    calm: reduced,
  );

  /// The page stands still under no sheet: called as the stage is made.
  void standStill() => _recentBehind;

  /// A past session's details have just opened in their sheet, [now] of the way up, its route
  /// bound to [recentShare]: the page steps back as it comes up, and the details' first [rows]
  /// rows come in one after another once it is nearly up, and gather away as the finger pulls it
  /// down. Returns what stops the wait for the sheet to be nearly up.
  void Function() recentOpened(double now, int rows) {
    _recentBehind;
    final order = [for (var i = 0; i < rows; i++) i];
    _recentRows.follow(recentShare, order);
    return _recentRows.arrive(recentShare, now: now, order: order);
  }
}
