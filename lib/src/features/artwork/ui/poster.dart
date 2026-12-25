import 'package:flutter/widgets.dart';
import 'package:gerak/tools.dart' show motionScene;
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../../../domain/workout.dart';
import '../../../look/look.dart';
import '../domain/shot.dart';
import '../motion/actor.dart';
import '../motion/artwork.dart';
import '../motion/cast.dart' show actorProp;
import 'actor_painter.dart';
import 'artwork_backdrop.dart' show FilmPainter;
import 'grain.dart';
import 'palette.dart';

/// When in the first set the still is taken, in ms: everything has landed.
const _stillAt = 1400.0;

/// The picture on a workout's cover: a still of its first exercise's artwork, on the cover's own
/// colour.
class ArtworkPoster extends StatefulWidget {
  final Workout workout;

  const ArtworkPoster({super.key, required this.workout});

  @override
  State<ArtworkPoster> createState() => _ArtworkPosterState();
}

class _ArtworkPosterState extends State<ArtworkPoster> {
  late final Grain _grain = context.read<Grain>();
  late ActorPainter _painter;
  late CanvasWriter<Actor> _canvas;

  @override
  void initState() {
    super.initState();
    _take();
  }

  @override
  void didUpdateWidget(ArtworkPoster old) {
    super.didUpdateWidget(old);
    if (old.workout == widget.workout) return;
    _painter.dispose();
    _take();
  }

  @override
  void dispose() {
    _painter.dispose();
    super.dispose();
  }

  /// Runs the artwork up to the still, with nothing on screen.
  void _take() {
    final look = posterLookOf(Color(widget.workout.cover));
    _painter = ActorPainter(_grain, lookOf: (_) => look);
    if (widget.workout.exercises.firstOrNull case final exercise?) {
      _painter.wear(context.read<LookChoice>().look, widget.workout, exercise);
    }
    _canvas = CanvasWriter(
      draw: (canvas, actor, pose) {
        // The cover has a title of its own.
        if (actor is! NumberActor) _painter.draw(canvas, actor, pose);
      },
      selfFade: true,
    );
    createTimeline<Actor>(
      clock: FrameClock(),
      writer: _canvas,
      ms: _stillAt,
      label: (actor) => '$actor',
      build: (engine) =>
          Artwork(
            motionScene(engine, (_, props) => props![actorProp]! as Actor),
          ).show(
            Shot.posterOf(widget.workout),
            ground: Ground.pink,
            ring: (x: 0, y: 0, r: 0, width: 0),
          ),
    ).seek(_stillAt);
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _PosterPainter(_canvas),
    foregroundPainter: FilmPainter(_grain),
    size: Size.infinite,
  );
}

class _PosterPainter extends CustomPainter {
  final CanvasWriter<Actor> _canvas;

  const _PosterPainter(this._canvas);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(size.width * .54, size.height * .36)
      ..scale(size.width / 700);
    _canvas.paint(canvas);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PosterPainter old) => !identical(old._canvas, _canvas);
}
