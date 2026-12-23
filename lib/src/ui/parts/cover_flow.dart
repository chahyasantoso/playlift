import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart'
    show MaterialLocalizations, ThemeData;
import 'package:provider/provider.dart';

import '../../domain/workout.dart';
import '../../look/look.dart';
import '../../motion/library_stage.dart';
import '../../motion/shelf_motion.dart';
import '../../motion/trip_motion.dart';
import '../../motion/trip_stage.dart';
import '../../perf/flight_log.dart';
import '../../state/library_controller.dart';
import 'cover_face.dart';

/// How far the eye is from the covers, in px: the shared perspective of the drum.
const coverDistance = 900.0;

/// The Library's cover flow: every workout's cover, bent round the drum it stands on and seen
/// through one perspective. Each cover is built as a normal widget, kept hidden in a [Snapshot],
/// and its picture drawn on a [BentMesh] through its node's transform, nearest last. With reduced
/// motion the covers stay flat.
///
/// The whole flow takes the gestures, and traces each one back to the cover under the finger: a
/// drag sideways turns the drum (or moves a held cover), a tap brings a cover round or opens the
/// front one, a long press lifts the front cover.
class CoverFlow extends StatefulWidget {
  /// The covers' width and height, in px.
  final double size;

  const CoverFlow({super.key, required this.size});

  @override
  State<CoverFlow> createState() => _CoverFlowState();
}

class _CoverFlowState extends State<CoverFlow> implements CoverSource {
  late final LibraryStage _stage = context.read<LibraryStage>();
  late final LibraryController _controller = context.read<LibraryController>();
  late final List<SnapshotImage> _images = [
    for (var i = 0; i < _stage.covers; i++) SnapshotImage(),
  ];
  late final TripStage _trip = context.read<TripStage>();

  /// The live covers as last built, by workout: an unchanged one is given back as it was, so
  /// Flutter neither builds nor paints it again and its [Snapshot] keeps the picture it has.
  /// Taking every picture again as the front changes costs a dropped frame in every swipe.
  final Map<Workout, Widget> _faces = {};
  late Widget _blank = _blankOf(widget.size);
  late BentMesh _mesh;
  bool? _calm;
  Look? _look;

  /// The covers' text style, from the look itself. Material's own fades from one look to the next,
  /// and would take every cover's picture again on each frame of it.
  late TextStyle _words;
  final _layerKey = GlobalKey(debugLabel: 'cover flow layer');
  double _pressDx = 0;

  /// How far each cover's picture reaches past its box, so its shadow bends with it.
  static const _bleed = 24.0;

  BentMesh _meshOf(double size) => BentMesh(
    Size(size + 2 * _bleed, size + 2 * _bleed),
    // Calm, the covers stand flat: a drum so wide it does not bend them.
    radius: _calm! ? 1e6 : drumRadius,
    columns: _calm! ? 1 : 18,
    rows: _calm! ? 1 : 4,
  );

  @override
  void initState() {
    super.initState();
    // The trip to Now playing takes its cover off this drum.
    _trip.covers = this;
    if (flightLog) {
      for (final (i, image) in _images.indexed) {
        image.addListener(() => flights.note('cover $i pictured'));
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final look = Look.of(context);
    if (look != _look) {
      _look = look;
      // With the line heights for the language, as Theme.of gives it once the fade is over.
      final theme = look.theme;
      final script = MaterialLocalizations.of(context).scriptCategory;
      _words = ThemeData.localize(
        theme,
        theme.typography.geometryThemeFor(script),
      ).textTheme.bodyMedium!;
    }
    final calm = context.watch<MotionPolicy>().isReduced;
    if (calm == _calm) return;
    _calm = calm;
    _mesh = _meshOf(widget.size);
  }

  @override
  Box? rectOf(int cover) {
    final layer = _layerKey.currentContext?.findRenderObject();
    if (layer is! RenderBox || !layer.attached || !layer.hasSize) return null;
    final matrix = _matrixOf(layer.size, _stage.cover(cover));
    final size = widget.size;
    final corners = [
      for (final (x, y) in [(0.0, 0.0), (size, 0.0), (0.0, size), (size, size)])
        MatrixUtils.transformPoint(matrix, Offset(_bleed + x, _bleed + y)),
    ];
    final onLayer = Rect.fromPoints(corners.first, corners.first);
    final bounds = corners.fold(
      onLayer,
      (rect, p) => rect.expandToInclude(Rect.fromPoints(p, p)),
    );
    final rect = MatrixUtils.transformRect(layer.getTransformTo(null), bounds);
    return (
      left: rect.left,
      top: rect.top,
      width: rect.width,
      height: rect.height,
    );
  }

  @override
  CoverPicture? pictureOf(int cover) {
    final picture = _images[cover];
    final image = picture.image;
    if (image == null) return null;
    return (
      image: image,
      ratio: picture.ratio,
      bleed: _bleed,
      size: widget.size,
    );
  }

  @override
  void didUpdateWidget(CoverFlow old) {
    super.didUpdateWidget(old);
    if (old.size == widget.size) return;
    _mesh = _meshOf(widget.size);
    _faces.clear();
    _blank = _blankOf(widget.size);
  }

  /// Every workout's live cover, building only those that are new or changed.
  List<Widget> _facesOf(List<Workout> workouts) {
    final faces = [
      for (final (i, workout) in workouts.indexed)
        _faces[workout] ?? _faceOf(i, workout),
    ];
    _faces
      ..clear()
      ..addAll({
        for (final (i, workout) in workouts.indexed) workout: faces[i],
      });
    return faces;
  }

  // The live covers are only pictures to draw; they sit far off screen (placed there, not moved),
  // so their text never lies under the title or another screen's letters.
  Widget _faceOf(int cover, Workout workout) => Positioned(
    key: ValueKey<String>('cover ${workout.id}'),
    left: -4000,
    child: Snapshot(
      image: _images[cover],
      bleed: _bleed,
      child: CoverFace(workout: workout, size: widget.size),
    ),
  );

  Widget _blankOf(double size) => Positioned(
    key: const ValueKey<String>('cover blank'),
    left: -4000,
    child: Snapshot(
      image: _images[blankCover],
      bleed: _bleed,
      child: BlankFace(size: size),
    ),
  );

  @override
  void dispose() {
    if (_trip.covers == this) _trip.covers = null;
    for (final image in _images) {
      image.dispose();
    }
    super.dispose();
  }

  /// Every cover as drawn this frame, furthest first.
  List<_Shown> _shown(Size layer) {
    final shown = [
      for (var i = 0; i < _stage.covers; i++)
        _Shown(
          i,
          _stage.cover(i),
          _images[i],
          _matrixOf(layer, _stage.cover(i)),
          _mesh,
        ),
    ];
    shown.sort((a, b) => a.depth.compareTo(b.depth));
    return shown;
  }

  Matrix4 _matrixOf(Size layer, GerakNode node) {
    final size = widget.size;
    final middle = layer.center(Offset.zero);
    final half = size / 2;
    return Matrix4.translationValues(middle.dx, middle.dy, 0)
      ..multiply(Matrix4.identity()..setEntry(3, 2, -1 / coverDistance))
      ..multiply(Matrix4.translationValues(-half, -half, 0))
      ..multiply(Matrix4.translationValues(half, half, 0))
      ..multiply(node.transform ?? Matrix4.identity())
      ..multiply(Matrix4.translationValues(-half - _bleed, -half - _bleed, 0));
  }

  /// The shelf place of the cover under [at], nearest first, or null.
  int? _placeAt(Offset at, Size layer) {
    for (final shown in _shown(layer).reversed) {
      if (shown.node.opacity <= 0.05) continue;
      final spot = shown.locate(at);
      if (spot == null) continue;
      final inCover = Rect.fromLTWH(_bleed, _bleed, widget.size, widget.size);
      if (!inCover.contains(spot)) continue;
      final place = _controller.placeOfCover(shown.cover);
      if (place != null) return place;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    // A workout made or changed in the editor shows on its cover.
    final workouts = context.watch<LibraryController>().workouts;
    flights.note('built the covers');
    final faces = _facesOf(workouts);
    return LayoutBuilder(
      builder: (context, box) {
        final layer = box.biggest;
        return GestureDetector(
          key: const ValueKey<String>('cover flow'),
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) {
            final place = _placeAt(d.localPosition, layer);
            if (place != null) {
              _controller.tap(place);
            } else if (_controller.holding) {
              _controller.drop();
            }
          },
          onLongPressStart: (d) {
            _pressDx = 0;
            final place = _placeAt(d.localPosition, layer);
            if (place != null) _controller.hold(place);
          },
          onLongPressMoveUpdate: (d) {
            final dx = d.offsetFromOrigin.dx;
            _controller.dragBy(dx - _pressDx);
            _pressDx = dx;
          },
          onLongPressEnd: (_) => _controller.holdEnded(),
          onHorizontalDragUpdate: (d) => _controller.dragBy(d.delta.dx),
          onHorizontalDragEnd: (d) =>
              _controller.release(d.velocity.pixelsPerSecond.dx),
          // The whole area takes swipes, and the covers turn about its middle.
          child: SizedBox.fromSize(
            key: _layerKey,
            size: layer,
            child: DefaultTextStyle(
              style: _words,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  ...faces,
                  _blank,
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _BentPainter(
                        shown: () => _shown(layer),
                        // The cover on its way to or from Now playing is drawn by the trip.
                        away: () => _trip.trip.value?.cover,
                        repaint: Listenable.merge([
                          _trip.trip,
                          for (var i = 0; i < _stage.covers; i++)
                            _stage.cover(i),
                          ..._images,
                        ]),
                        label: (cover) => cover < workouts.length
                            ? _label(workouts[cover])
                            : 'New workout',
                        onTap: (cover) {
                          final place = _controller.placeOfCover(cover);
                          if (place != null) _controller.tap(place);
                        },
                        direction: Directionality.of(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  static String _label(Workout workout) =>
      '${workout.title}, ${workout.exercises.length} exercises';
}

/// One cover as drawn this frame.
final class _Shown {
  final int cover;
  final GerakNode node;
  final SnapshotImage image;
  final Matrix4 matrix;
  final BentMesh mesh;
  late final List<Offset> projected = mesh.project(matrix);
  late final List<double> nearness = [
    for (final point in mesh.points) nearnessOf(matrix, point),
  ];

  _Shown(this.cover, this.node, this.image, this.matrix, this.mesh);

  /// The cover's depth on the drum: the larger, the nearer.
  double get depth => node.pose['depth'] ?? 0;

  Offset? locate(Offset at) => mesh.locate(at, projected, nearness: nearness);
}

class _BentPainter extends CustomPainter {
  final List<_Shown> Function() shown;
  final int? Function() away;
  final String Function(int cover) label;
  final void Function(int cover) onTap;
  final TextDirection direction;

  _BentPainter({
    required this.shown,
    required this.away,
    required Listenable repaint,
    required this.label,
    required this.onTap,
    required this.direction,
  }) : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    flights.note('drew the covers');
    final gone = away();
    for (final cover in shown()) {
      if (cover.cover == gone) continue;
      final image = cover.image.image;
      final opacity = cover.node.opacity;
      if (image == null || opacity <= 0) continue;
      final ratio = cover.image.ratio;
      final vertices = ui.Vertices(
        VertexMode.triangles,
        cover.projected,
        textureCoordinates: [for (final p in cover.mesh.flat) p * ratio],
        indices: cover.mesh.triangles,
      );
      final paint = Paint()
        ..shader = ImageShader(
          image,
          TileMode.clamp,
          TileMode.clamp,
          Matrix4.identity().storage,
          filterQuality: FilterQuality.medium,
        )
        // White, modulated, leaves the picture as it is, faded by the node's opacity.
        ..color = Color.fromRGBO(255, 255, 255, math.min(opacity, 1));
      canvas.drawVertices(vertices, BlendMode.modulate, paint);
      vertices.dispose();
    }
  }

  @override
  SemanticsBuilderCallback get semanticsBuilder =>
      (size) => [
        for (final cover in shown().reversed)
          if (cover.node.opacity > 0.3 && cover.image.image != null)
            CustomPainterSemantics(
              key: ValueKey(cover.node),
              rect: BentMesh.bounds(cover.projected),
              properties: SemanticsProperties(
                label: label(cover.cover),
                textDirection: direction,
                button: true,
                onTap: () => onTap(cover.cover),
              ),
            ),
      ];

  @override
  bool shouldRepaint(_BentPainter old) => true;

  @override
  bool shouldRebuildSemantics(_BentPainter old) => true;
}
