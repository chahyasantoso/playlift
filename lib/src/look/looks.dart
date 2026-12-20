import 'package:flutter/widgets.dart';

import 'look.dart';

/// Every look the app has, in the Look menu's order. To add one, make a [Look] below and list it.
final looks = [player, gallery];

/// "Player", picked on Dec 9: a sporty black with one orange, tall condensed capitals (Anton),
/// a dark iron plate with the workout's colour on its face, and a round Rep button.
const player = Look(
  name: 'Player',
  page: Color(0xFF0B0B0C),
  surface: Color(0xFF17171A),
  ink: Color(0xFFF4F1EA),
  dim: Color(0xFF8D8A85),
  accent: Color(0xFFFF5A1F),
  onAccent: Color(0xFF0B0B0C),
  accentMark: Color(0xFFFF5A1F),
  line: Color(0xFF2A2A2E),
  bars: Brightness.light,
  display: TextStyle(fontFamily: 'Anton', height: 1.0, letterSpacing: 0.5),
  body: TextStyle(
    fontFamily: 'Roboto',
    fontSize: 13,
    height: 1.3,
    letterSpacing: 0.4,
  ),
  shout: true,
  radius: 18,
  plateRim: Color(0xFF26262A),
  plateFace: Color(0xFF1B1B1E),
  plateGrooves: Color(0x33FFFFFF),
  plateLabel: Color(0xFFF4F1EA),
  plateTinted: true,
  button: ButtonShape.round,
  card: Color(0xFF1E1E22),
  cardInk: Color(0xFFF4F1EA),
  tick: Color(0xFFFF5A1F),
  mokoBody: Color(0xFFFF8A3D),
  mokoBelly: Color(0xFFFFD2A8),
  mokoInk: Color(0xFF1A1208),
  mokoBar: Color(0xFFD9D6CF),
);

/// "Gallery", from the first round of looks: off-white paper, black ink, one lime, plain bold type
/// in sentence case, a pale plate with no cover colour and a squircle Rep button. It is here to
/// show that the look switches without the screens or the motion changing.
const gallery = Look(
  name: 'Gallery',
  page: Color(0xFFF3F1EC),
  surface: Color(0xFFFFFFFF),
  ink: Color(0xFF111111),
  dim: Color(0xFF77746E),
  accent: Color(0xFFC6F432),
  onAccent: Color(0xFF111111),
  // Lime is too pale to read on paper (1.3:1), so text and lines take the ink and lime stays a fill.
  accentMark: Color(0xFF111111),
  line: Color(0xFFDDD9D0),
  bars: Brightness.dark,
  display: TextStyle(
    fontFamily: 'Roboto',
    fontWeight: FontWeight.w800,
    height: 1.05,
    letterSpacing: -0.8,
  ),
  body: TextStyle(fontFamily: 'Roboto', fontSize: 13, height: 1.3),
  shout: false,
  radius: 28,
  plateRim: Color(0xFF111111),
  plateFace: Color(0xFFE9E6DF),
  plateGrooves: Color(0x22000000),
  plateLabel: Color(0xFF111111),
  plateTinted: false,
  button: ButtonShape.squircle,
  card: Color(0xFFFFFFFF),
  cardInk: Color(0xFF111111),
  tick: Color(0xFF111111),
  mokoBody: Color(0xFF8FD14F),
  mokoBelly: Color(0xFFE4F5C9),
  mokoInk: Color(0xFF111111),
  mokoBar: Color(0xFF111111),
);
