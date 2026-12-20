import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../look/look.dart';
import '../../../motion/trip_stage.dart';
import '../../../ui/trip_layer.dart';
import '../motion/moko_motion.dart';
import '../state/moko_growth.dart';
import 'moko_view.dart';

/// Moko standing on a small round stage, watching the covers.
class MokoLibraryStage extends StatelessWidget {
  const MokoLibraryStage({super.key});

  static const _scale = 0.62;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return SizedBox(
      height: mokoHeight * _scale + 14,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          Positioned(
            bottom: 2,
            child: Container(
              width: 150,
              height: 22,
              decoration: BoxDecoration(
                color: look.surface,
                borderRadius: const BorderRadius.all(Radius.elliptical(75, 11)),
                border: Border.all(color: look.line),
              ),
            ),
          ),
          const Positioned(bottom: 6, right: 28, child: _Level()),
          Positioned(
            bottom: 10,
            child: Transform.scale(
              scale: _scale,
              alignment: Alignment.bottomCenter,
              child: TripHidden(
                trip: context.read<TripStage>(),
                boxKey: context.read<TripStage>().libraryMoko,
                child: const MokoView(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Moko's level, beside its stage.
class _Level extends StatelessWidget {
  const _Level();

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final level = context.watch<MokoGrowth>().level;
    return Container(
      key: const ValueKey<String>('moko level'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: look.accent,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        look.loud('Lv $level'),
        style: look.body.copyWith(
          color: look.onAccent,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
