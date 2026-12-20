import 'package:flutter_test/flutter_test.dart';
import 'package:playlift/src/features/moko/state/moko_growth.dart';
import 'package:playlift/src/state/workout_store.dart';

void main() {
  test(
    'a first run starts the demo Moko just short of its next form',
    () async {
      final growth = await MokoGrowth.load(MemorySaver());
      expect(growth.level, 4);
      expect(growth.points, 70);
      expect(growth.finished, 0);
    },
  );

  test('a finished workout is written; the next run reads it back', () async {
    final saver = MemorySaver();
    final growth = await MokoGrowth.load(saver);
    final gain = growth.add('arm', 36);
    expect(gain, (fromLevel: 4, fromPoints: 70, toLevel: 5, toPoints: 6));
    expect(gain.levelledUp, isTrue);
    expect(gain.evolves, isTrue);

    final again = await MokoGrowth.load(saver);
    expect(again.level, 5);
    expect(again.points, 6);
    expect(again.finished, 1);
    expect(again.lastFinished, 'arm');
  });

  test('a level-up inside one form does not evolve Moko', () {
    final growth = MokoGrowth(level: 6, points: 90);
    final gain = growth.add('leg', 20);
    expect(gain.levelledUp, isTrue);
    expect(gain.evolves, isFalse);
  });

  test('what cannot be read starts Moko afresh', () async {
    for (final bad in [
      'not json',
      '{"level": 0, "points": 1, "finished": 0}',
      '{"level": 3, "points": 100, "finished": 0}',
      '[1, 2]',
    ]) {
      final growth = await MokoGrowth.load(MemorySaver(bad));
      expect(growth.level, 4, reason: bad);
      expect(growth.points, 70, reason: bad);
    }
  });
}
