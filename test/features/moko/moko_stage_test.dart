import 'package:flutter_test/flutter_test.dart';
import 'package:playlift/src/features/moko/domain/moko_stage.dart';

void main() {
  test('each form starts at its level', () {
    expect(MokoStage.at(1), MokoStage.hatchling);
    expect(MokoStage.at(4), MokoStage.hatchling);
    expect(MokoStage.at(5), MokoStage.young);
    expect(MokoStage.at(9), MokoStage.young);
    expect(MokoStage.at(10), MokoStage.adult);
    expect(MokoStage.at(19), MokoStage.adult);
    expect(MokoStage.at(20), MokoStage.ascended);
    expect(MokoStage.at(99), MokoStage.ascended);
  });

  test('forms are numbered 1 to 4 and grow bigger', () {
    expect([for (final s in MokoStage.values) s.number], [1, 2, 3, 4]);
    for (var i = 1; i < MokoStage.values.length; i++) {
      expect(
        MokoStage.values[i].scale,
        greaterThan(MokoStage.values[i - 1].scale),
      );
    }
  });
}
