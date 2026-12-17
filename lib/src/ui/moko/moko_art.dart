import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../domain/moko_stage.dart';

/// Reads one asset's bytes: the app's bundle, or the files on disk in a test.
typedef MokoBytes = Future<ByteData> Function(String path);

Future<ByteData> _bundle(String path) => rootBundle.load(path);

const mokoAssets = 'assets/moko';

/// One of Moko's 2.5D parts, as `tool/moko/parts.py` rendered it, in logical px: the picture's
/// size, the point it turns about (its pivot) within the picture, where that pivot sits in the Moko
/// box at the bottom of a rep (from the box's middle, y down), and the angle it was rendered at.
@immutable
class MokoPart {
  final String file;
  final double width;
  final double height;
  final double pivotX;
  final double pivotY;
  final double atX;
  final double atY;
  final double restDeg;

  const MokoPart({
    required this.file,
    required this.width,
    required this.height,
    required this.pivotX,
    required this.pivotY,
    required this.atX,
    required this.atY,
    required this.restDeg,
  });

  factory MokoPart.fromJson(Map<String, dynamic> j) => MokoPart(
    file: j['file'] as String,
    width: (j['width'] as num).toDouble(),
    height: (j['height'] as num).toDouble(),
    pivotX: (j['pivotX'] as num).toDouble(),
    pivotY: (j['pivotY'] as num).toDouble(),
    atX: (j['atX'] as num).toDouble(),
    atY: (j['atY'] as num).toDouble(),
    restDeg: (j['restDeg'] as num).toDouble(),
  );
}

/// The turn frames' size and the point on the floor under Moko's middle, in logical px.
@immutable
class MokoTurn {
  final int frames;
  final double width;
  final double height;
  final double pivotX;
  final double pivotY;

  const MokoTurn({
    required this.frames,
    required this.width,
    required this.height,
    required this.pivotX,
    required this.pivotY,
  });

  factory MokoTurn.fromJson(Map<String, dynamic> j) => MokoTurn(
    frames: j['frames'] as int,
    width: (j['width'] as num).toDouble(),
    height: (j['height'] as num).toDouble(),
    pivotX: (j['pivotX'] as num).toDouble(),
    pivotY: (j['pivotY'] as num).toDouble(),
  );
}

/// The parts Moko is drawn from, back to front.
const mokoPartNames = [
  'shadow',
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

/// One form's 2.5D pictures, decoded: its parts, and its turn frames once [MokoArt.loadTurn] has
/// read them (they're bigger, and only the evolution and the Library's turn use them).
class MokoArt {
  final MokoStage stage;
  final Map<String, MokoPart> parts;
  final Map<String, ui.Image> images;
  final MokoTurn turn;
  List<ui.Image>? turnFrames;

  MokoArt._(this.stage, this.parts, this.images, this.turn);

  static final Map<MokoStage, MokoArt> _art = {};
  static Map<String, dynamic>? _table;

  /// Ticks whenever more pictures are ready, so a view waiting on them can draw.
  static final ValueNotifier<int> ready = ValueNotifier(0);

  /// The form's pictures, or null while they load.
  static MokoArt? of(MokoStage stage) => _art[stage];

  /// Reads and decodes [stage]'s parts, once.
  static Future<MokoArt> load(
    MokoStage stage, {
    MokoBytes bytes = _bundle,
  }) async {
    final known = _art[stage];
    if (known != null) return known;
    _table ??= jsonDecode(
      utf8.decode((await bytes('$mokoAssets/parts.json')).buffer.asUint8List()),
    ) as Map<String, dynamic>;
    final info = _table!['${stage.number}'] as Map<String, dynamic>;
    final parts = {
      for (final name in mokoPartNames)
        name: MokoPart.fromJson(info[name] as Map<String, dynamic>),
    };
    final images = <String, ui.Image>{};
    for (final MapEntry(:key, :value) in parts.entries) {
      images[key] = await _decode(
        bytes,
        '$mokoAssets/stage${stage.number}/${value.file}',
      );
    }
    final art = _art[stage] ??= MokoArt._(
      stage,
      parts,
      images,
      MokoTurn.fromJson(info['turn'] as Map<String, dynamic>),
    );
    ready.value++;
    return art;
  }

  /// Reads every form's parts.
  static Future<void> loadAll({MokoBytes bytes = _bundle}) async {
    for (final stage in MokoStage.values) {
      await load(stage, bytes: bytes);
    }
  }

  /// Reads [stage]'s turn frames, once.
  static Future<void> loadTurn(
    MokoStage stage, {
    MokoBytes bytes = _bundle,
  }) async {
    final art = await load(stage, bytes: bytes);
    if (art.turnFrames != null) return;
    art.turnFrames = [
      for (var k = 0; k < art.turn.frames; k++)
        await _decode(
          bytes,
          '$mokoAssets/stage${stage.number}/turn_${k.toString().padLeft(2, '0')}.png',
        ),
    ];
    ready.value++;
  }

  static Future<ui.Image> _decode(MokoBytes bytes, String path) async {
    final data = await bytes(path);
    final codec = await ui.instantiateImageCodec(Uint8List.sublistView(data));
    return (await codec.getNextFrame()).image;
  }
}
