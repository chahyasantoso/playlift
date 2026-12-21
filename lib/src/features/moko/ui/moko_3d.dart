import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_scene/scene.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_scene/gerak_scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../domain/moko_stage.dart';
import '../motion/moko_motion.dart';
import 'moko_art.dart';
import 'moko_pose.dart';

/// Whether this phone draws Moko in real-time 3D. flutter_scene needs Flutter GPU; where it can't
/// start, or a model won't load, Moko is drawn in 2.5D instead and nothing else changes.
abstract final class Moko3d {
  static bool _tried = false;
  static bool _on = false;

  /// True once [start] has readied flutter_scene. Tests never start it, so they draw 2.5D.
  static bool get on => _on;

  /// Readies flutter_scene, once. False when this phone can't draw it.
  static Future<bool> start() async {
    if (_tried) return _on;
    _tried = true;
    try {
      await Scene.initializeStaticResources().timeout(
        const Duration(seconds: 6),
      );
      _on = true;
    } catch (_) {
      _on = false;
    }
    return _on;
  }

  /// Stops drawing in 3D from now on, after a model failed.
  static void giveUp() => _on = false;

  static final Map<MokoStage, Uint8List> _bytes = {};

  /// A fresh copy of [stage]'s model (a node can live in one scene only).
  static Future<Node> model(MokoStage stage) async {
    final bytes = _bytes[stage] ??= Uint8List.sublistView(
      await rootBundle.load('$mokoAssets/stage${stage.number}.glb'),
    );
    return Node.fromGlbBytes(bytes);
  }
}

/// The parts in the 3D model, each named as its rig node's part.
const _modelParts = [
  'body',
  'eyes',
  'upper L',
  'upper R',
  'lower L',
  'lower R',
  'bar',
  'hand L',
  'hand R',
];

/// How far around the Moko box the 3D view reaches, in px, so horns and tail aren't cut off.
const _viewSize = 380.0;

/// Moko drawn in real-time 3D at [stage], posed every frame from the same rig nodes as the 2.5D
/// body (see `moko_pose.dart`). Shows [fallback] while the model loads, and for good if it fails.
class Moko3dBody extends StatefulWidget {
  final MokoStage stage;
  final MokoArt art;
  final GerakNode Function(String part) node;

  /// How far Moko has turned about its upright axis, in turns, for the evolution's turn-in.
  final double turn;
  final Widget fallback;

  const Moko3dBody({
    super.key,
    required this.stage,
    required this.art,
    required this.node,
    required this.fallback,
    this.turn = 0,
  });

  @override
  State<Moko3dBody> createState() => _Moko3dBodyState();
}

class _Moko3dBodyState extends State<Moko3dBody> {
  final Scene _scene = Scene();
  final SceneWriter _writer = SceneWriter();
  final Node _turner = Node(name: 'moko turn');
  Node? _model;
  Map<String, Node> _parts = {};
  Listenable? _listening;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _scene.add(_turner);
    _load();
  }

  @override
  void didUpdateWidget(Moko3dBody old) {
    super.didUpdateWidget(old);
    if (old.stage != widget.stage) _load();
    // flutter_scene's world is right-handed from 0.25, so the turn that 0.24 drew is the negative
    // way about y.
    _turner.rotation = vm.Quaternion.axisAngle(
      vm.Vector3(0, 1, 0),
      -widget.turn * 2 * 3.141592653589793,
    );
  }

  Future<void> _load() async {
    final stage = widget.stage;
    try {
      final model = await Moko3d.model(stage);
      if (!mounted || widget.stage != stage) return;
      final old = _model;
      if (old != null) _turner.remove(old);
      _turner.add(model);
      _model = model;
      _parts = {
        for (final name in _modelParts)
          if (model.getChildByName(name) case final Node part) name: part,
      };
      _listen();
      _write();
      setState(() {});
    } catch (_) {
      Moko3d.giveUp();
      if (mounted) setState(() => _failed = true);
    }
  }

  void _listen() {
    _listening?.removeListener(_write);
    final merged = Listenable.merge([
      for (final name in _modelParts) widget.node(name),
    ]);
    merged.addListener(_write);
    _listening = merged;
  }

  /// Copies each rig node's pose onto its part.
  void _write() {
    final bodyPart = widget.art.parts['body']!;
    final body = widget.node('body').pose;
    for (final MapEntry(key: name, value: part) in _parts.entries) {
      _writer.write(
        part,
        scenePoseOf(
          name,
          widget.art.parts[name]!,
          widget.node(name).pose,
          bodyPart: bodyPart,
          body: body,
        ),
      );
    }
  }

  @override
  void dispose() {
    _listening?.removeListener(_write);
    _writer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed || _model == null) return widget.fallback;
    // The view's middle is the Moko box's middle, which is the model's origin.
    return SizedBox(
      width: mokoWidth,
      height: mokoHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: mokoWidth / 2 - _viewSize / 2,
            top: mokoHeight / 2 - _viewSize / 2,
            width: _viewSize,
            height: _viewSize,
            child: IgnorePointer(
              child: SceneView(
                _scene,
                camera: OrthographicCamera(
                  projection: OrthographicProjection(
                    size: const OrthographicSize.height(_viewSize / mokoUnitPx),
                  ),
                  // In front of Moko's face: its model is the one 0.24 drew under a mirror.
                  position: vm.Vector3(0, 0, -10),
                  target: vm.Vector3.zero(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
