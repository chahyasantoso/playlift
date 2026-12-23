import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' as gerak show Element;
import 'package:gerak/tools.dart' show motionScene;
import 'package:gerak_flutter/gerak_flutter.dart';

import '../domain/workout.dart';
import '../features/moko/motion/moko_motion.dart';
import 'motion_stage.dart';
import 'moves.dart';
import 'plate_motion.dart';
import 'trip_motion.dart';

/// Where the Library's covers are drawn, for the trip to take one off the drum: the front
/// cover's box on screen, and its latest picture. The cover flow gives one while it is up.
abstract interface class CoverSource {
  /// Cover [cover]'s box on screen, or null while it is not laid out.
  Box? rectOf(int cover);

  /// Cover [cover]'s latest picture, [CoverPicture.ratio] pixels to each logical pixel and
  /// reaching [CoverPicture.bleed] past the cover on every side; null until it is painted. Read
  /// it each time it is drawn: the picture is replaced when the cover changes.
  CoverPicture? pictureOf(int cover);
}

/// A cover's picture, as [CoverSource.pictureOf] gives it.
typedef CoverPicture = ({
  ui.Image image,
  double ratio,
  double bleed,
  double size,
});

/// Where a trip goes from the Library: onto Now playing's plate, with Moko hopping along, or
/// into the editor, the cover alone.
enum TripKind { play, edit }

/// One trip from the Library: the cover that flies and the workout it opens, and the nodes the
/// flying cover and Moko move on.
final class Trip {
  final TripKind kind;
  final int cover;
  final Workout workout;

  /// A new workout's flight: the blank sleeve turns into the new album as it lands.
  final bool fresh;
  final GerakNode coverNode;
  final GerakNode mokoNode;

  Trip._(this.kind, this.cover, this.workout, {this.fresh = false})
    : coverNode = GerakNode(name: 'trip cover'),
      mokoNode = GerakNode(name: 'trip moko');
}

/// The motion between the Library and Now playing. It sits above both pages and outlives them:
/// the Library's page sinks back as Now playing rises over it, the workout's cover leaves the drum
/// and flies round onto the plate, and Moko hops down from its stage to its spot in front of the
/// plate. Back, from the button, the edge swipe or the phone's back gesture, plays the same in
/// reverse, as far as the finger takes it.
///
/// Everything follows one value, the route's own animation: 0 the Library, 1 Now playing
/// ([routeTo]). The flying cover and Moko are only up while a trip is on ([trip]); the screens
/// hide their own cover, plate and Moko meanwhile, and show them again where the flyers land.
///
/// With reduced motion the pages only cross-fade, and nothing flies.
final class TripStage implements MotionStage {
  final FrameClock clock;
  final bool _ownClock;

  /// The policy the engine starts with; the page keeps it in step with the phone's setting.
  final MotionPolicy _policy;

  /// Whether motion is reduced: the engine's policy, now.
  @override
  bool get reduced => engine.policy.isReduced;

  final WidgetWriter _widgets = WidgetWriter();
  @override
  late final Engine<GerakNode> engine = createEngine(
    clock: clock,
    writer: _widgets,
    policy: _policy,
  );
  final Map<String, GerakNode> _nodes = {};

  late final _route = engine.value(0);

  /// The trip that is on, or null between trips.
  final ValueNotifier<Trip?> trip = ValueNotifier(null);

  /// Where the Library's covers are drawn, while the Library is up.
  CoverSource? covers;

  /// The exercise the plate shows now, while Now playing is up; the flying cover lands showing
  /// it, and leaves from it.
  Exercise Function()? plateShows;

  /// Moko on the Library's stage, the plate, and Moko in front of it: the trip's ends.
  final libraryMoko = GlobalKey(debugLabel: 'library moko');
  final playerPlate = GlobalKey(debugLabel: 'player plate');
  final playerMoko = GlobalKey(debugLabel: 'player moko');

  /// The editor's cover: where the cover lands on the way into the editor.
  final editorCover = GlobalKey(debugLabel: 'editor cover');

  gerak.Element<GerakNode>? _coverFlyer;
  gerak.Element<GerakNode>? _mokoFlyer;

  /// Whether Moko is on (see `features/moko`): only then does Moko hop across with the cover.
  final bool moko;

  /// [route] is where the trip starts: 1 when the app opens straight into Now playing.
  TripStage({
    FrameClock? clock,
    this._policy = MotionPolicy.full,
    double route = 0,
    this.moko = false,
  }) : _ownClock = clock == null,
       clock = clock ?? FrameClock() {
    _route.set(route, jump: true);
    final scene = motionScene<GerakNode>(engine, (name, _) => node(name));
    // The Moko that flies stands breathing, bar down, as it does on both screens.
    if (moko) mokoWith(scene, calm: reduced).rest();
    engine
        .element(node('library page'), libraryPageAt(route, calm: reduced))
        .run(posed, libraryPageAt, time: _route);
    engine
        .element(node('player page'), playerPageAt(route, calm: reduced))
        .run(posed, playerPageAt, time: _route);
    engine
        .element(node('editor page'), editorPageAt(0, calm: reduced))
        .run(posed, editorPageAt, time: _route);
  }

  /// The node named [name]. Moko's parts here are the flying Moko's, named apart from the
  /// Moko on each screen (`trip moko body` for `moko body`), so the two are never taken for one.
  @override
  GerakNode node(String name) => _nodes.putIfAbsent(
    name,
    () => GerakNode(name: name.startsWith('moko ') ? 'trip $name' : name),
  );

  /// The route's animation is at [p]: 0 the Library, 1 Now playing.
  void routeTo(double p) => _route.set(p, jump: true);

  /// Where the route's animation is now, as [routeTo] last set it.
  double get p => _route.current;

  /// A trip starts, for [cover] and its [workout]: the flyers take the place of the cover and the
  /// plate, and of Moko on both screens. Nothing flies with reduced motion, nor when a trip is
  /// already on.
  void begin(int cover, Workout workout) {
    if (reduced || trip.value != null) return;
    final next = Trip._(TripKind.play, cover, workout);
    final ends = TripEnds(
      cover: () => covers?.rectOf(cover),
      plate: () => _boxOf(playerPlate),
      mokoFrom: () => _boxOf(libraryMoko),
      mokoTo: () => _boxOf(playerMoko),
    );
    final coverAt = coverFollow(ends, tilt: plateTilt);
    final p = _route.current;
    _coverFlyer = engine.element(next.coverNode, coverAt(p))
      ..run(onValue, coverAt, time: _route);
    if (moko) {
      final mokoAt = mokoFollow(ends);
      _mokoFlyer = engine.element(next.mokoNode, mokoAt(p))
        ..run(onValue, mokoAt, time: _route);
    }
    trip.value = next;
  }

  /// A trip into the editor starts, for [cover] and its [workout]: only the cover flies, from the
  /// drum onto the editor's cover. [fresh] for a new workout's blank sleeve.
  void beginEdit(int cover, Workout workout, {bool fresh = false}) {
    if (reduced || trip.value != null) return;
    final next = Trip._(TripKind.edit, cover, workout, fresh: fresh);
    final coverAt = editFollow(
      () => covers?.rectOf(cover),
      () => _boxOf(editorCover),
    );
    _coverFlyer = engine.element(next.coverNode, coverAt(_route.current))
      ..run(onValue, coverAt, time: _route);
    trip.value = next;
  }

  /// The trip is over: the flyers go, and the screens show their own cover, plate and Moko again.
  void end() {
    _coverFlyer?.remove(now: true);
    _mokoFlyer?.remove(now: true);
    _coverFlyer = _mokoFlyer = null;
    trip.value = null;
  }

  /// The box of [key]'s widget on screen, or null while it is not laid out.
  static Box? _boxOf(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    final rect = MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
    return (
      left: rect.left,
      top: rect.top,
      width: rect.width,
      height: rect.height,
    );
  }

  /// The engine stops for good and closes its writer; then the clock stops, if this stage made it.
  void dispose() {
    engine.dispose();
    if (_ownClock) clock.stop();
    trip.dispose();
  }
}
