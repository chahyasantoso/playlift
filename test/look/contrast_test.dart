import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playlift/src/look/looks.dart';

/// WCAG's contrast ratio of [a] on [b], from 1 to 21.
double contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  for (final look in looks) {
    group(look.name, () {
      test('the accent reads where it is text or a line', () {
        for (final (name, paper) in [
          ('page', look.page),
          ('surface', look.surface),
          ('card', look.card),
        ]) {
          expect(
            contrast(look.accentMark, paper),
            greaterThanOrEqualTo(4.5),
            reason: 'accentMark on $name',
          );
        }
      });

      test('text on the accent reads', () {
        expect(contrast(look.onAccent, look.accent), greaterThanOrEqualTo(4.5));
      });

      test('Undo stands out on its bar, which is in the ink', () {
        expect(contrast(look.accent, look.ink), greaterThanOrEqualTo(2.5));
      });

      test("a done row's tick and quiet text read on the sheet", () {
        expect(contrast(look.card, look.tick), greaterThanOrEqualTo(3));
        expect(contrast(look.tick, look.surface), greaterThanOrEqualTo(3));
        expect(contrast(look.dim, look.surface), greaterThanOrEqualTo(4.5));
      });
    });
  }
}
