import 'package:flutter/services.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'src/domain/workout.dart';
import 'src/look/look.dart';
import 'src/look/looks.dart';
import 'src/motion/player_stage.dart';
import 'src/state/player_controller.dart';
import 'src/ui/now_playing_screen.dart';

/// Playlift: for now, Now playing on Arm day.
class PlayliftApp extends StatelessWidget {
  /// The clock the motion runs on; a test passes one on its fake time.
  final FrameClock? clock;

  /// Reduced motion, or null to follow the phone.
  final bool? reduced;

  /// The look to start in, or null for the first in `looks`.
  final Look? look;

  const PlayliftApp({super.key, this.clock, this.reduced, this.look});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider<LookChoice>(
    create: (_) => LookChoice(looks, initial: look),
    child: Builder(
      builder: (context) {
        final look = Look.of(context);
        return MaterialApp(
          title: 'Playlift',
          color: look.accent,
          debugShowCheckedModeBanner: false,
          theme: look.theme,
          home: Builder(
            builder: (context) {
              final calm = reduced ?? reducedMotion(context);
              final workout = library.first;
              return MultiProvider(
                providers: [
                  Provider<PlayerStage>(
                    create: (_) => PlayerStage(
                      clock: clock,
                      reduced: calm,
                      cards: workout.exercises.length,
                    ),
                    dispose: (_, stage) => stage.dispose(),
                  ),
                  ChangeNotifierProvider<PlayerController>(
                    create: (context) => PlayerController(
                      stage: context.read<PlayerStage>(),
                      workout: workout,
                    ),
                  ),
                ],
                child: AnnotatedRegion<SystemUiOverlayStyle>(
                  value: SystemUiOverlayStyle(
                    statusBarColor: const Color(0x00000000),
                    statusBarIconBrightness: look.bars,
                    statusBarBrightness: look.bars == Brightness.light
                        ? Brightness.dark
                        : Brightness.light,
                    systemNavigationBarColor: look.page,
                    systemNavigationBarIconBrightness: look.bars,
                  ),
                  child: const NowPlayingScreen(),
                ),
              );
            },
          ),
        );
      },
    ),
  );
}
