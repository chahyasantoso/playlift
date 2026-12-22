import 'package:flutter/foundation.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../../motion/motion_stage.dart';

/// Runs [change], which gives [rows] new places in the layout, and lets each glide to its own (see
/// gerak's `relayout`). With reduced motion they are at their new places at once.
///
/// `relayout` can't be left to that itself: on a reduced engine it leaves the rows drawn at their
/// old places until something else repaints them (`docs/gerak-feedback.md`, 22).
void glide(
  MotionStage stage,
  Iterable<GerakElement<Object?>> rows,
  VoidCallback change,
) => stage.reduced ? change() : relayout(rows, change);
