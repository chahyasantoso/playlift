import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../../../domain/workout.dart';
import '../../../look/look.dart';
import '../../../motion/player_stage.dart';
import '../../../motion/trip_motion.dart' show Box;
import '../../../motion/trip_stage.dart';
import '../../../state/player_controller.dart';
import '../../../ui/parts/set_controls.dart' show restRingSize;
import '../domain/shot.dart';
import '../motion/actor.dart';
import '../motion/cast.dart' show washReachesText;
import '../state/artwork_stage.dart';
import 'actor_painter.dart';
import 'grain.dart';
import 'palette.dart';

/// The part of the artwork a page shows whole, in design px. More shows round it.
const _frame = Size(400, 392);

/// The artwork behind Now playing: it fills the page, plays the scene for where the workout is, and
/// gives [child] the look in the colours of the ground behind it.
class ArtworkBackdrop extends StatefulWidget {
  final Widget child;

  const ArtworkBackdrop({super.key, required this.child});

  @override
  State<ArtworkBackdrop> createState() => _ArtworkBackdropState();
}

class _ArtworkBackdropState extends State<ArtworkBackdrop> {
  late final PlayerController _player = context.read<PlayerController>();
  late final PlayerStage _playerStage = context.read<PlayerStage>();
  late final TripStage _trip = context.read<TripStage>();
  late final LookChoice _choice = context.read<LookChoice>();
  late final Grain _grain = context.read<Grain>();
  late final ActorPainter _painter = ActorPainter(_grain);
  late final ArtworkStage _stage = ArtworkStage(
    clock: _playerStage.clock,
    policy: context.read<MotionPolicy>(),
    draw: _painter.draw,
  );

  /// The look on the ground that is behind the text now.
  late final LookChoice _worn;
  late Ground _ground;
  void Function()? _callOffLook;

  final GlobalKey _pageKey = GlobalKey(debugLabel: 'artwork page');
  final GlobalKey _middleKey = GlobalKey(debugLabel: 'artwork stage');

  @override
  void initState() {
    super.initState();
    _ground = _groundFor(Shot.of(_player.session));
    _worn = LookChoice([_lookNow()]);
    _choice.addListener(_wear);
    _player.addListener(_follow);
    _playerStage.ring.addListener(_drain);
    _trip.trip.addListener(_flight);
    _trip
      ..plateBox = _plateOnScreen
      ..plateTurn = (() => _stage.plateTurn)
      ..plateShows = (() => _exercise);
    _painter
      ..showsPlate = _trip.trip.value == null
      ..wear(_choice.look, _player.session.workout, _exercise);
    // The scenes need the page's layout, for where the big button is.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _follow();
    });
  }

  @override
  void dispose() {
    _callOffLook?.call();
    _choice.removeListener(_wear);
    _player.removeListener(_follow);
    _playerStage.ring.removeListener(_drain);
    _trip.trip.removeListener(_flight);
    _trip.plateBox = null;
    _stage.dispose();
    _painter.dispose();
    _worn.dispose();
    super.dispose();
  }

  /// The exercise on the plate: the one playing, or the last one that did.
  late Exercise _exercise =
      _player.session.current ?? _player.session.workout.exercises.last;

  Ground _groundFor(Shot shot) {
    Ground track(int track) =>
        groundOf(track, Color(_player.session.workout.cover));
    return switch (shot) {
      CoverShot(track: final at) || SetShot(track: final at) => track(at),
      RestShot() || FinishedShot() => Ground.night,
    };
  }

  /// Plays the scene for where the workout is now.
  void _follow() {
    final session = _player.session;
    _exercise = session.current ?? _exercise;
    // With its sets and reps as they are now.
    _painter.wear(
      _choice.look,
      session.workout,
      session.workout.exercise(_exercise.id),
    );
    final shot = Shot.of(session);
    if (shot == _stage.shot) return;
    final ground = _groundFor(shot);
    _drain();
    _stage.show(shot, ground: ground, button: _buttonRing);
    if (ground == _ground) return;
    _ground = ground;
    _callOffLook?.call();
    _callOffLook = _stage.engine.after(washReachesText, _wear);
  }

  Look _lookNow() => lookOnGround(_choice.look, lookOf(_ground));

  void _wear() => _worn.choose(_lookNow());

  void _drain() => _stage.drain(1 - (_playerStage.ring.pose['left'] ?? 1));

  /// The workout's cover flies in the plate's place.
  void _flight() {
    setState(() => _painter.showsPlate = _trip.trip.value == null);
  }

  RenderBox? get _page =>
      _pageKey.currentContext?.findRenderObject() as RenderBox?;

  Rect? _boxOf(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return MatrixUtils.transformRect(
      box.getTransformTo(_page),
      Offset.zero & box.size,
    );
  }

  /// Where the rest ring goes: round the big button, inside the room Playlift's own ring had.
  Rect get _buttonRing {
    final box = _boxOf(_playerStage.buttonKey);
    return Rect.fromCircle(
      center: box?.center ?? Offset.zero,
      radius: restRingSize / 2 - 10,
    );
  }

  Box? _plateOnScreen() {
    final page = _page;
    if (page == null || !page.attached || !page.hasSize) return null;
    final box = MatrixUtils.transformRect(
      page.getTransformTo(null),
      _stage.plateBox,
    );
    return (left: box.left, top: box.top, width: box.width, height: box.height);
  }

  void _place(Rect stage) => _stage.place = (
    middle: stage.center,
    scale: math.min(stage.width / _frame.width, stage.height / _frame.height),
  );

  @override
  Widget build(BuildContext context) => Stack(
    key: _pageKey,
    fit: StackFit.expand,
    children: [
      ExcludeSemantics(
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _ArtworkPainter(
              _stage.canvas,
              base: lookOf(_groundFor(Shot.of(_player.session))).base,
              stageBox: () => _boxOf(_middleKey),
              place: _place,
              placeNow: () => _stage.place,
              showsPlate: _painter.showsPlate,
            ),
            foregroundPainter: FilmPainter(_grain),
            size: Size.infinite,
          ),
        ),
      ),
      ChangeNotifierProvider<LookChoice>.value(
        value: _worn,
        child: Provider<ArtworkMiddle>.value(
          value: ArtworkMiddle(_middleKey),
          child: widget.child,
        ),
      ),
    ],
  );
}

/// Marks the room on the page the artwork is centred on.
class ArtworkMiddle {
  final GlobalKey _key;
  const ArtworkMiddle(this._key);
}

/// The room the artwork plays in, where Now playing leaves the page to it.
class ArtworkRoom extends StatelessWidget {
  const ArtworkRoom({super.key});

  @override
  Widget build(BuildContext context) =>
      SizedBox.expand(key: context.read<ArtworkMiddle>()._key);
}

class _ArtworkPainter extends CustomPainter {
  final CanvasWriter<Actor> _writer;
  final Color base;
  final Rect? Function() stageBox;
  final void Function(Rect stage) place;
  final StagePlace Function() placeNow;
  final bool showsPlate;

  _ArtworkPainter(
    this._writer, {
    required this.base,
    required this.stageBox,
    required this.place,
    required this.placeNow,
    required this.showsPlate,
  }) : super(repaint: _writer);

  @override
  void paint(Canvas canvas, Size size) {
    if (_writer.painted.isEmpty) {
      canvas.drawRect(Offset.zero & size, _basePaint);
    }
    final box = stageBox();
    if (box == null) return;
    place(box);
    final (:middle, :scale) = placeNow();
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(middle.dx, middle.dy)
      ..scale(scale);
    _writer.paint(canvas);
    canvas.restore();
  }

  Paint get _basePaint => Paint()..color = base;

  @override
  bool shouldRepaint(_ArtworkPainter old) =>
      !identical(old._writer, _writer) || old.showsPlate != showsPlate;
}

/// Even, faint dots over everything, as on a printed page.
class FilmPainter extends CustomPainter {
  final Grain _grain;
  late final Paint _film = Paint()
    ..shader = ImageShader(
      _grain.film,
      TileMode.repeated,
      TileMode.repeated,
      Matrix4.diagonal3Values(.6, .6, 1).storage,
    );

  FilmPainter(this._grain);

  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawRect(Offset.zero & size, _film);

  @override
  bool shouldRepaint(FilmPainter old) => !identical(old._grain, _grain);
}
