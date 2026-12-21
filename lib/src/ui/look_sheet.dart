import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../look/look.dart';
import '../motion/motion_stage.dart';

/// Opens [child] in Flutter's own bottom sheet, worn in the look: the raised surface, rounder top
/// corners than the look's boxes, a drag handle, and a veil of the page behind it, [veil]
/// opaque. It drags down to close, and the phone's back or a tap above it closes it too.
///
/// The sheet is a new route, so what [child] reads from the page that opened it is handed over
/// again in [providers]. [name] names the route. [height] fixes how tall it is, and [animation]
/// is its way up when the page that opens it needs to follow the sheet too.
///
/// "Flutter owns the container, gerak owns the motion": [SheetFollow] ties gerak to the sheet.
Future<T?> showLookSheet<T>(
  BuildContext context, {
  required String name,
  required List<InheritedProvider<Object?>> providers,
  required Widget child,
  double veil = 0.6,
  double? height,
  AnimationController? animation,
}) {
  // Read, not watched: this runs from a tap.
  final look = context.read<LookChoice>().look;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    transitionAnimationController: animation,
    constraints: height == null
        ? null
        : BoxConstraints.tightFor(height: height),
    backgroundColor: look.surface,
    barrierColor: look.page.withValues(alpha: veil),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(look.radius + 10),
      ),
    ),
    routeSettings: RouteSettings(name: name),
    builder: (_) => MultiProvider(providers: providers, child: child),
  );
}

/// What a sheet's state does to let gerak follow the sheet: once it is in the tree it makes a
/// value of the sheet's way up (`routeValue`, finger included) on [stage]'s engine, and hands it
/// to [follow]; when the sheet is gone it stops the value, and what [follow] returned.
mixin SheetFollow<W extends StatefulWidget> on State<W> {
  RouteValue? _route;
  void Function()? _arrived;

  /// The stage the sheet's rows move on.
  MotionStage get stage;

  /// Ties the sheet's motion to [sheet], its way up, which is [now] of the way up as it opens.
  /// Returns what to stop once the sheet is gone (such as the rows' wait to come in).
  void Function() follow(Value sheet, double now);

  /// The sheet's way up, 0 down and 1 up; there once the sheet is in the tree.
  Value get sheet => _route!.value;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_route != null) return;
    // The sheet's own route leads: as it opens, closes or follows the finger, so does its motion.
    final route = ModalRoute.of(context)!;
    _route = routeValue(stage.engine, route);
    _arrived = follow(_route!.value, route.animation?.value ?? 1);
  }

  @override
  void dispose() {
    _arrived?.call();
    _route?.stop();
    super.dispose();
  }
}

/// One row of a sheet, as gerak's `SheetCascade` moves it: its outer node `<name>` follows the sheet as the
/// finger pulls it, and its inner node `<name> in` plays the row's way in.
class SheetRow extends StatelessWidget {
  final MotionStage stage;
  final String name;
  final Widget child;

  const SheetRow({
    super.key,
    required this.stage,
    required this.name,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => Moved(
    node: stage.node(name),
    child: Moved(node: stage.node('$name in'), child: child),
  );
}
