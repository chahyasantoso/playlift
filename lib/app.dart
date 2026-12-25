import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'src/app_version.dart';
import 'src/domain/draft.dart';
import 'src/domain/workout.dart';
import 'src/features/artwork/ui/grain.dart';
import 'src/look/look.dart';
import 'src/look/looks.dart';
import 'src/motion/editor_stage.dart';
import 'src/motion/library_stage.dart';
import 'src/motion/motion_stage.dart';
import 'src/motion/player_stage.dart';
import 'src/motion/trip_stage.dart';
import 'src/motion/trip_motion.dart';
import 'src/perf/flight_log.dart';
import 'src/state/feel.dart';
import 'src/state/editor_controller.dart';
import 'src/state/library_controller.dart';
import 'src/state/history_store.dart';
import 'src/features/moko/moko_feature.dart';
import 'src/features/moko/state/moko_growth.dart';
import 'src/state/player_controller.dart';
import 'src/state/phone.dart';
import 'src/state/playing.dart';
import 'src/state/workout_store.dart';
import 'src/ui/edit_route.dart';
import 'src/ui/editor_screen.dart';
import 'src/ui/library_screen.dart';
import 'src/ui/now_playing_screen.dart';
import 'src/ui/parts/look_dialog.dart';
import 'src/ui/play_route.dart';
import 'src/ui/trip_layer.dart';

/// Playlift: the Library, and a workout's Now playing on top of it. Between the two runs the trip
/// ([TripStage]): the workout's cover flies onto the plate (and Moko hops across, when it is on),
/// over both pages.
class PlayliftApp extends StatefulWidget {
  /// The clock the motion runs on; a test passes one on its fake time.
  final FrameClock? clock;

  /// Reduced motion, or null to follow the phone.
  final bool? reduced;

  /// The look to start in, or null for the first in `looks`.
  final Look? look;

  /// A workout's id to open straight into Now playing on, over the Library; null opens on the
  /// Library.
  final String? open;

  /// The workouts, kept between runs; null starts afresh from the made-up library each time.
  final WorkoutStore? store;

  /// Whether Moko is on. It is a dormant feature (`lib/src/features/moko`): off unless the build
  /// defines `PLAYLIFT_CREATURE=true`.
  final bool moko;

  /// How far Moko has grown, kept between runs; null starts it afresh each time. Unused, and
  /// left as it is, while Moko is off.
  final MokoGrowth? growth;

  /// The finished sessions and best sets, kept between runs; null starts with none each time.
  final HistoryStore? history;

  /// The phone's buzz and the plate's click, and the first-run guide's mark; null starts with the
  /// sound on, nothing felt (a recorder) and the guide unseen.
  final Feel? feel;

  /// The phone's screen and notifications, for a workout in progress; null does without.
  final PhoneOut? phone;

  /// Where the workout in progress is kept between runs; null keeps it in memory only.
  final WorkoutSaver? session;

  /// The workout in progress as the last run left it (JSON), or null when there was none: the
  /// Library opens with it in its mini player.
  final String? inProgress;

  /// The time now in ms, for a workout's sets and rests; null for the wall clock (the test's
  /// time while a scene check or reel runs).
  final int Function()? now;

  /// The printed dots of the artwork.
  final Grain grain;

  const PlayliftApp({
    super.key,
    required this.grain,
    this.clock,
    this.reduced,
    this.look,
    this.open,
    this.store,
    this.moko = mokoOnByDefault,
    this.growth,
    this.history,
    this.feel,
    this.phone,
    this.session,
    this.inProgress,
    this.now,
  });

  @override
  State<PlayliftApp> createState() => _PlayliftAppState();
}

class _PlayliftAppState extends State<PlayliftApp> {
  FrameClock? get clock => widget.clock;
  bool? get reduced => widget.reduced;
  late final WorkoutStore _store = widget.store ?? WorkoutStore();

  /// Moko's growth, or null while Moko is off: then nothing grows, and nothing is saved.
  late final MokoGrowth? _growth = widget.moko
      ? widget.growth ?? MokoGrowth()
      : null;
  late final HistoryStore _history = widget.history ?? HistoryStore();
  late final Feel _feel = widget.feel ?? Feel(guided: true);

  /// The time a workout's sets and rests are kept on.
  late final int Function() _now =
      widget.now ??
      switch (widget.clock) {
        final clock? => () => clock.now().round(),
        null => _wallNow,
      };

  static int _wallNow() =>
      (FrameClock.debugNowOverride?.call() ??
              DateTime.now().millisecondsSinceEpoch.toDouble())
          .round();

  /// The workout in progress, which outlives Now playing; picked up from the last run if one was
  /// left going.
  late final Playing _playing = Playing(
    saver: widget.session,
    make: (workout) => PlayerController(
      workout: workout,
      now: _now,
      growth: _growth,
      history: _history,
      store: _store,
      feel: _feel,
      phone: widget.phone,
    ),
    resumed: switch (widget.inProgress) {
      final json? when json.isNotEmpty => _resume(json),
      _ => null,
    },
  );

  PlayerController? _resume(String json) {
    try {
      return PlayerController.fromJson(
        jsonDecode(json),
        now: _now,
        growth: _growth,
        history: _history,
        store: _store,
        feel: _feel,
        phone: widget.phone,
      );
    } on FormatException catch (error) {
      debugPrint(
        'Playlift: the workout in progress could not be read ($error)',
      );
      return null;
    }
  }

  /// How much moves: the phone's reduced motion setting, followed as it changes, unless a test
  /// says.
  MotionPolicy _policyFor(BuildContext context) =>
      reduced ?? reducedMotion(context)
      ? MotionPolicy.reduced
      : MotionPolicy.full;

  /// The trip between the Library and Now playing; made with the first build, where the phone's
  /// reduced motion setting can be read.
  TripStage? _trip;

  TripStage _tripFor(BuildContext context) => _trip ??= TripStage(
    clock: clock,
    policy: _policyFor(context),
    route: widget.open == null ? 0 : 1,
    moko: widget.moko,
  );

  /// While the app is out of sight (the phone locked, or another app up), the phone's
  /// notifications stand in for the workout in progress.
  late final AppLifecycleListener _sight = AppLifecycleListener(
    onHide: () => _playing.current?.away(),
    onShow: () => _playing.current?.seen(),
    onResume: () => widget.phone?.back(),
  );

  @override
  void initState() {
    super.initState();
    _sight;
    // What the last run left up goes: the Library shows the workout itself.
    widget.phone?.back();
  }

  @override
  void dispose() {
    _sight.dispose();
    _playing.dispose();
    _trip?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider<LookChoice>(
        create: (_) => LookChoice(looks, initial: widget.look),
      ),
      Provider<Grain>.value(value: widget.grain),
      Provider<MokoFeature>.value(value: MokoFeature(widget.moko)),
      if (_growth case final growth?)
        ChangeNotifierProvider<MokoGrowth>.value(value: growth),
      ChangeNotifierProvider<WorkoutStore>.value(value: _store),
      ChangeNotifierProvider<HistoryStore>.value(value: _history),
      ChangeNotifierProvider<Feel>.value(value: _feel),
      ChangeNotifierProvider<Playing>.value(value: _playing),
    ],
    child: Builder(
      builder: (context) {
        final look = Look.of(context);
        return MaterialApp(
          title: 'Playlift',
          color: look.accent,
          debugShowCheckedModeBanner: false,
          theme: look.theme,
          builder: (context, navigator) {
            final trip = _tripFor(context);
            followFlights(trip);
            return MultiProvider(
              providers: [
                Provider<MotionPolicy>.value(value: _policyFor(context)),
                Provider<TripStage>.value(value: trip),
                Provider<MotionStage>.value(value: trip),
              ],
              // Its frame times are the whole app's; its counts are the trip's engine alone.
              child: _FollowsPolicy(
                child: GerakPerfOverlay(
                  engine: trip.engine,
                  enabled: perfOverlay,
                  child: TripLayer(trip: trip, child: navigator!),
                ),
              ),
            );
          },
          onGenerateRoute: (_) => _libraryRoute(),
          onGenerateInitialRoutes: (_) => [
            _libraryRoute(),
            if (widget.open case final id?)
              _playRoute(
                context,
                _playing.start(_store.workout(id), quiet: true),
              ),
          ],
        );
      },
    ),
  );

  Route<void> _libraryRoute() => GerakPageRoute<void>(
    settings: const RouteSettings(name: '/'),
    transitionDuration: Duration.zero,
    opaque: true,
    builder: (context) {
      return MultiProvider(
        providers: [
          Provider<LibraryStage>(
            create: (c) => LibraryStage(
              clock: clock,
              policy: c.read<MotionPolicy>(),
              moko: widget.moko,
            ),
            dispose: (_, stage) => stage.dispose(),
          ),
          Provider<MotionStage>(create: (c) => c.read<LibraryStage>()),
          ChangeNotifierProvider<LibraryController>(
            create: (context) => LibraryController(
              stage: context.read<LibraryStage>(),
              store: _store,
            ),
          ),
        ],
        child: Builder(
          builder: (context) {
            // The front cover's tap opens its workout: its cover flies onto the plate, and home
            // to its own place again.
            final library = context.read<LibraryController>();
            library.onOpen = (workout) => _open(context, library, workout);
            library.onResume = (workout) =>
                _open(context, library, workout, fromMini: true);
            library.onPass = () => _feel.cue(Cue.cover);
            // The blank cover at the end makes a new workout, and a held cover's Edit changes one:
            // either way the cover flies into the editor.
            library.onCreate = () {
              final draft = Draft.blank(_store.order.length);
              final route = _editRoute(
                context,
                draft,
                cover: blankCover,
                fresh: true,
              );
              route.trip.beginEdit(route.cover, route.workout, fresh: true);
              Navigator.of(context).push(route);
            };
            library.onEdit = (workout) {
              final route = _editRoute(
                context,
                Draft.of(workout),
                cover: _store.coverOf(workout.id),
              );
              route.trip.beginEdit(route.cover, workout);
              Navigator.of(context).push(route);
            };
            return PageVeil(
              node: context.read<TripStage>().node('library page'),
              color: Look.of(context).page,
              child: const _FollowsPolicy(child: _Bars(child: LibraryScreen())),
            );
          },
        ),
      );
    },
  );

  /// Opens [workout] on Now playing. With another workout in progress it asks first: resume that
  /// one, or end it (keeping what it logged) and start this one. The workout in progress opens
  /// where it is; [fromMini] when the mini player opens it, which Now playing then grows out of.
  Future<void> _open(
    BuildContext context,
    LibraryController library,
    Workout workout, {
    bool fromMini = false,
  }) async {
    final live = _playing.live;
    final PlayerController player;
    if (live == null) {
      player = _playing.start(workout);
    } else if (live.session.workout.id == workout.id) {
      library.bringToFront(workout.id);
      player = live;
    } else {
      final choice = await _askInProgress(
        context,
        live.session.workout,
        workout,
      );
      if (choice == null || !context.mounted) return;
      if (choice) {
        library.bringToFront(live.session.workout.id);
        player = live;
      } else {
        live.endQuietly();
        _history.reveal();
        _playing.end();
        player = _playing.start(workout);
      }
    }
    final route = _playRoute(context, player, fromMini: fromMini);
    // Extra sets kept from Done show on its cover and title as it flies home.
    player.onWorkoutChanged = () {
      route.workout = _store.workout(route.workout.id);
      library.edited();
    };
    // A workout played to its end is kept in the history.
    final before = _history.sessions.length;
    route.setOff();
    await Navigator.of(context).push(route);
    final after = route.trip.reduced ? 0.0 : tripCloseMs;
    // A finished session slides onto Recently played as its cover lands.
    _history.reveal(after: after);
    if (_history.sessions.length == before) return;
    library.played(after: after);
  }

  /// Asks what to do about [playing], in progress, as [next] is opened: true resumes it, false
  /// ends it and starts [next], null leaves both as they are.
  Future<bool?> _askInProgress(
    BuildContext context,
    Workout playing,
    Workout next,
  ) {
    return askInLook<bool>(
      context,
      title: '${playing.title} is in progress',
      text:
          'Resume it, or end it and start ${next.title}. '
          'Sets you have logged are kept.',
      answers: [
        (key: 'cancel start', text: 'Cancel', value: null, strong: false),
        (
          key: 'end and start',
          text: 'End it, start ${next.title}',
          value: false,
          strong: true,
        ),
        (
          key: 'resume workout',
          text: 'Resume ${playing.title}',
          value: true,
          strong: true,
        ),
      ],
    );
  }

  /// The editor's route for [draft], flying from the drum's [cover]. On saving, a new workout
  /// flies home as its own new cover at the start of the drum, and Moko (when on) cheers once it
  /// lands.
  EditRoute _editRoute(
    BuildContext context,
    Draft draft, {
    required int cover,
    bool fresh = false,
  }) {
    final library = context.read<LibraryController>();
    late final EditRoute route;
    route = EditRoute(
      cover: cover,
      fresh: fresh,
      workout: draft.toWorkout('new'),
      trip: _tripFor(context),
      builder: (context) {
        return MultiProvider(
          providers: [
            Provider<EditorStage>(
              create: (c) =>
                  EditorStage(clock: clock, policy: c.read<MotionPolicy>()),
              dispose: (_, stage) => stage.dispose(),
            ),
            Provider<MotionStage>(create: (c) => c.read<EditorStage>()),
            ChangeNotifierProvider<EditorController>(
              create: (context) =>
                  EditorController(
                      stage: context.read<EditorStage>(),
                      store: _store,
                      draft: draft,
                    )
                    ..onRenamed = (id, name) {
                      _history.rename(id, name);
                      _playing.current?.rename(id, name);
                    }
                    ..onSaved = (workout, {required made}) {
                      final after = route.trip.reduced ? 0.0 : editCloseMs;
                      route.landOn(_store.coverOf(workout.id), workout);
                      if (made) {
                        library.added(workout, after: after);
                      } else {
                        library.edited();
                      }
                    },
            ),
          ],
          child: const _FollowsPolicy(child: _Bars(child: EditorScreen())),
        );
      },
    );
    return route;
  }

  /// Now playing's route for [player], the workout in progress. The page's motion stage comes and
  /// goes with the page; the workout runs on without it.
  PlayRoute _playRoute(
    BuildContext context,
    PlayerController player, {
    bool fromMini = false,
  }) {
    final workout = player.session.workout;
    final route = PlayRoute(
      // As its cover is now: the workout in progress may have sets the Library's doesn't.
      workout: _store.coverOf(workout.id) < 0
          ? workout
          : _store.workout(workout.id),
      cover: _store.coverOf(workout.id),
      trip: _tripFor(context),
      fromMini: () => fromMini && identical(_playing.live, player),
      builder: (context) {
        return MultiProvider(
          providers: [
            Provider<PlayerStage>(
              create: (c) {
                final stage = PlayerStage(
                  clock: clock,
                  policy: c.read<MotionPolicy>(),
                  cards: workout.exercises.length,
                  moko: widget.moko,
                );
                player.attach(stage);
                return stage;
              },
              dispose: (_, stage) {
                player.detach(stage);
                stage.dispose();
              },
            ),
            Provider<MotionStage>(create: (c) => c.read<PlayerStage>()),
            ChangeNotifierProvider<PlayerController>.value(value: player),
          ],
          child: const _FollowsPolicy(child: _Bars(child: NowPlayingScreen())),
        );
      },
    );
    // Done and back, dropped, or never begun: there is no workout in progress now. Back mid-workout
    // leaves it going.
    route.popped.then((_) {
      player.keep();
      if ((player.finished || player.discarded || !player.begun) &&
          identical(_playing.current, player)) {
        _playing.end();
      }
    });
    return route;
  }
}

/// Keeps the engine of the [MotionStage] above it in step with the app's [MotionPolicy], so a
/// change of the phone's reduced motion setting is followed at once.
class _FollowsPolicy extends StatelessWidget {
  final Widget child;

  const _FollowsPolicy({required this.child});

  @override
  Widget build(BuildContext context) => GerakMotionScope(
    engine: context.read<MotionStage>().engine,
    policy: context.watch<MotionPolicy>(),
    child: child,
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
