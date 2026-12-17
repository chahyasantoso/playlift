import 'package:flutter/services.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'src/domain/workout.dart';
import 'src/look/look.dart';
import 'src/look/looks.dart';
import 'src/motion/library_stage.dart';
import 'src/motion/motion_stage.dart';
import 'src/motion/player_stage.dart';
import 'src/state/library_controller.dart';
import 'src/state/player_controller.dart';
import 'src/ui/library_screen.dart';
import 'src/ui/now_playing_screen.dart';

/// Playlift: the Library, and a workout's Now playing on top of it.
class PlayliftApp extends StatelessWidget {
  /// The clock the motion runs on; a test passes one on its fake time.
  final FrameClock? clock;

  /// Reduced motion, or null to follow the phone.
  final bool? reduced;

  /// The look to start in, or null for the first in `looks`.
  final Look? look;

  /// A workout's id to open straight into Now playing on, over the Library; null opens on the
  /// Library.
  final String? open;

  const PlayliftApp({
    super.key,
    this.clock,
    this.reduced,
    this.look,
    this.open,
  });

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
          onGenerateRoute: (_) => _libraryRoute(),
          onGenerateInitialRoutes: (_) => [
            _libraryRoute(),
            if (open case final id?)
              _playRoute(library.firstWhere((w) => w.id == id)),
          ],
        );
      },
    ),
  );

  Route<void> _libraryRoute() => PageRouteBuilder<void>(
    settings: const RouteSettings(name: '/'),
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    pageBuilder: (context, _, _) {
      final calm = reduced ?? reducedMotion(context);
      return MultiProvider(
        providers: [
          Provider<LibraryStage>(
            create: (_) => LibraryStage(
              clock: clock,
              reduced: calm,
              covers: library.length,
            ),
            dispose: (_, stage) => stage.dispose(),
          ),
          Provider<MotionStage>(create: (c) => c.read<LibraryStage>()),
          ChangeNotifierProvider<LibraryController>(
            create: (context) => LibraryController(
              stage: context.read<LibraryStage>(),
              workouts: library,
            ),
          ),
        ],
        child: Builder(
          builder: (context) {
            // The front cover's tap opens its workout, for now with a plain cut.
            context.read<LibraryController>().onOpen = (workout) =>
                Navigator.of(context).push(_playRoute(workout));
            return const _Bars(child: LibraryScreen());
          },
        ),
      );
    },
  );

  Route<void> _playRoute(Workout workout) => PageRouteBuilder<void>(
    settings: RouteSettings(name: '/play/${workout.id}'),
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    pageBuilder: (context, _, _) {
      final calm = reduced ?? reducedMotion(context);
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
          Provider<MotionStage>(create: (c) => c.read<PlayerStage>()),
          ChangeNotifierProvider<PlayerController>(
            create: (context) => PlayerController(
              stage: context.read<PlayerStage>(),
              workout: workout,
            ),
          ),
        ],
        child: const _Bars(child: NowPlayingScreen()),
      );
    },
  );
}

/// The status bar and navigation bar in the look's colours, around a screen.
class _Bars extends StatelessWidget {
  final Widget child;

  const _Bars({required this.child});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: const Color(0x00000000),
        statusBarIconBrightness: look.bars,
        statusBarBrightness: look.bars == Brightness.light
            ? Brightness.dark
            : Brightness.light,
        systemNavigationBarColor: look.page,
        systemNavigationBarIconBrightness: look.bars,
      ),
      child: child,
    );
  }
}
