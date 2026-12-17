import 'package:gerak/tools.dart' show MotionInputs, motionScene;
import 'package:gerak_flutter/gerak_flutter.dart';

import 'moko_motion.dart';
import 'motion_stage.dart';
import 'shelf_motion.dart';

/// The Library's motion: one engine for the cover flow, Moko on its stage and the split title. The
/// screen reads its nodes by name ([node]); the controller says where the shelf is turned, which
/// cover is lifted, how hard a swipe pulls and where Moko looks.
final class LibraryStage implements MotionStage {
  final FrameClock clock;

  /// Whether this stage made [clock], and so stops it when it goes.
  final bool _ownClock;

  @override
  final bool reduced;

  /// How many covers there are; cover `i` is the workout first written at place `i`.
  final int covers;

  final WidgetWriter _widgets = WidgetWriter();
  @override
  late final Engine<GerakNode> engine = createEngine(
    clock: clock,
    writer: _widgets,
  );
  final Map<String, GerakNode> _nodes = {};

  late final MotionInputs _shelf;
  late final MotionInputs _moko;

  LibraryStage({FrameClock? clock, required this.reduced, required this.covers})
    : _ownClock = clock == null,
      clock = clock ?? FrameClock() {
    final scene = motionScene<GerakNode>(engine, (name, _) => node(name));
    _shelf = shelfWith(scene, covers: covers, calm: reduced);
    _moko = mokoWith(scene, calm: reduced);
    // On the Library Moko stands breathing, bar down, watching the covers go by.
    _moko['rest']!();
  }

  @override
  GerakNode node(String name) =>
      _nodes.putIfAbsent(name, () => GerakNode(name: name));

  /// Cover [cover]'s node.
  GerakNode cover(int cover) => node('cover $cover');

  /// Puts cover [cover] at place [s] on the drum, 0 at the front.
  void place(int cover, double s) => _shelf['place']!(cover.toDouble(), s);

  /// Lifts cover [cover] off the drum to be moved, or sets it back.
  void lift(int cover, bool up) =>
      _shelf['lift']!(cover.toDouble(), up ? 1.0 : 0.0);

  /// The covers lean round by [degrees] as a swipe pulls them; 0 lets them stand again.
  void lean(double degrees) => _shelf['lean']!(degrees);

  /// Moko looks to the side, -1 left to 1 right, or ahead at 0.
  void look(double dir) => _moko['look']!(dir);

  /// Moko cheers: a cover was put down in its new place.
  void cheer([double after = 0]) => _moko['cheer']!(after);

  /// Stops the clock first, so nothing still moving writes to the closed writer.
  void dispose() {
    if (_ownClock) clock.stop();
    _widgets.dispose();
  }
}
