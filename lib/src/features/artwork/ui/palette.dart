import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../look/look.dart';
import '../motion/actor.dart';

/// A fill and the colour its shaded side goes to.
typedef Tone = ({Color fill, Color shade});

/// The colours of one ground.
final class GroundLook {
  /// The ground itself, and the bright edge it spreads with.
  final Color base;
  final Color rim;

  /// The huge number, and the discs behind the plate: close to the ground, so they read as part
  /// of it.
  final Color tint;

  /// Text and the button, and what is written on the button.
  final Color ink;
  final Color onInk;

  /// The floor below the line.
  final Tone floor;

  const GroundLook({
    required this.base,
    required this.rim,
    required this.tint,
    required this.ink,
    required this.onInk,
    required this.floor,
  });
}

const _plum = Color(0xFF3A0A29);
const cream = Color(0xFFFFF4DF);

/// The colours of [ground].
GroundLook lookOf(Ground ground) => switch (ground) {
  Ground.pink => const GroundLook(
    base: Color(0xFFFFB3CB),
    rim: Color(0xFFFFE3EA),
    tint: Color(0xFFFF9BBB),
    ink: _plum,
    onInk: cream,
    floor: (fill: Color(0xFFFF8DB0), shade: Color(0xFFF5679A)),
  ),
  Ground.yellow => const GroundLook(
    base: Color(0xFFFFC52F),
    rim: Color(0xFFFFF0B8),
    tint: Color(0xFFFFB30F),
    ink: _plum,
    onInk: cream,
    floor: (fill: Color(0xFFFFA51F), shade: Color(0xFFF58414)),
  ),
  Ground.mint => const GroundLook(
    base: Color(0xFF8FE3C4),
    rim: Color(0xFFDDF9EC),
    tint: Color(0xFF72D3B0),
    ink: _plum,
    onInk: cream,
    floor: (fill: Color(0xFF5BC9A2), shade: Color(0xFF36AE88)),
  ),
  Ground.lilac => const GroundLook(
    base: Color(0xFFCBB9FF),
    rim: Color(0xFFECE4FF),
    tint: Color(0xFFB7A1FF),
    ink: _plum,
    onInk: cream,
    floor: (fill: Color(0xFFAE95FF), shade: Color(0xFF9478F2)),
  ),
  Ground.night => const GroundLook(
    base: Color(0xFF0B4650),
    rim: Color(0xFF3FB5A8),
    tint: Color(0xFF13636A),
    ink: cream,
    onInk: Color(0xFF0B4650),
    floor: (fill: Color(0xFF0E535C), shade: Color(0xFF08363E)),
  ),
};

/// The colours of a still on a workout's own [cover] colour.
GroundLook posterLookOf(Color cover) => GroundLook(
  base: cover,
  rim: cover,
  tint: Color.lerp(cover, const Color(0xFFFFFFFF), .18)!,
  ink: _plum,
  onInk: cream,
  floor: (
    fill: Color.lerp(cover, const Color(0xFF000000), .1)!,
    shade: Color.lerp(cover, _plum, .3)!,
  ),
);

/// How far a ground's colour is from the plate's, at least, for the plate to stand out on it.
const _clear = .25;

/// The ground of [track] (from 0) in a workout whose cover is [cover]. The tracks take turns, so two
/// in a row never share one, and each cover starts at its own. A ground too close to the plate's
/// colour is left out, down to the two that are furthest from it.
Ground groundOf(int track, Color cover) {
  double apart(Ground ground) => _apart(lookOf(ground).base, cover);
  final byDistance = [
    for (final ground in Ground.values)
      if (ground != Ground.night) ground,
  ]..sort((a, b) => apart(b).compareTo(apart(a)));
  final grounds = [
    for (final (i, ground) in byDistance.indexed)
      if (i < 2 || apart(ground) > _clear) ground,
  ]..sort((a, b) => a.index.compareTo(b.index));
  final first = ((cover.r + cover.g + cover.b) * 255).round();
  return grounds[(first + track) % grounds.length];
}

double _apart(Color a, Color b) => math.sqrt(
  (math.pow(a.r - b.r, 2) + math.pow(a.g - b.g, 2) + math.pow(a.b - b.b, 2)) /
      3,
);

/// [look] as Now playing wears it on [ground]: the same lettering and shapes in the ground's colours.
Look lookOnGround(Look look, GroundLook ground) {
  Color mixed(double share) =>
      Color.alphaBlend(ground.ink.withValues(alpha: share), ground.base);
  return Look(
    name: look.name,
    page: ground.base,
    surface: mixed(.1),
    ink: ground.ink,
    dim: mixed(.78),
    accent: ground.ink,
    onAccent: ground.onInk,
    accentMark: ground.ink,
    line: mixed(.24),
    bars: ground.base.computeLuminance() > .4
        ? Brightness.dark
        : Brightness.light,
    display: look.display,
    body: look.body,
    shout: look.shout,
    radius: look.radius,
    plateRim: look.plateRim,
    plateFace: look.plateFace,
    plateGrooves: look.plateGrooves,
    plateLabel: look.plateLabel,
    plateTinted: look.plateTinted,
    button: look.button,
    card: look.card,
    cardInk: look.cardInk,
    tick: look.tick,
    mokoBody: look.mokoBody,
    mokoBelly: look.mokoBelly,
    mokoInk: look.mokoInk,
    mokoBar: look.mokoBar,
  );
}

const _slabTones = <Tone>[
  (fill: Color(0xFFFF8A2E), shade: Color(0xFFB83A12)),
  (fill: Color(0xFF7A1E4F), shade: Color(0xFF32051F)),
  (fill: Color(0xFF3550E8), shade: Color(0xFF14186E)),
];

/// The colours of the slab at [index].
Tone slabTone(int index) => _slabTones[index % _slabTones.length];

/// The colours of the band [index] places from the line.
Tone bandTone(int index) => switch (index) {
  -2 => (fill: const Color(0xFF7A1E4F), shade: const Color(0xFF32051F)),
  -1 => (fill: const Color(0xFFFF7FAB), shade: const Color(0xFFD23E77)),
  1 => (fill: const Color(0xFF3550E8), shade: const Color(0xFF14186E)),
  _ => (fill: const Color(0xFFFF7A1F), shade: const Color(0xFFB83A12)),
};

/// The fill of the disc [index] behind the plate, 0 the smallest, on [ground].
Color rippleFill(int index, GroundLook ground) =>
    Color.lerp(ground.tint, ground.base, (index * .26).clamp(0, 1))!;
