import 'package:flutter_test/flutter_test.dart';
import 'package:playlift/src/features/moko/ui/moko_art.dart';
import 'package:playlift/src/features/moko/ui/moko_pose.dart';

void main() {
  const body = MokoPart(
    file: 'body',
    width: 120,
    height: 110,
    pivotX: 60,
    pivotY: 55,
    atX: 0,
    atY: 10,
    restDeg: 0,
  );
  const eyes = MokoPart(
    file: 'eyes',
    width: 60,
    height: 20,
    pivotX: 30,
    pivotY: 10,
    atX: 0,
    atY: -20,
    restDeg: 0,
  );
  const arm = MokoPart(
    file: 'upper L',
    width: 30,
    height: 60,
    pivotX: 15,
    pivotY: 5,
    atX: -50,
    atY: 0,
    restDeg: 20,
  );

  test('a bone turns the 3D node the other way, about z', () {
    final pose = {'rotate': 65.0, 'x': -50.0, 'y': 0.0};
    expect(flatTurnOf(arm, pose), 45);
    final s = scenePoseOf('upper L', arm, pose, bodyPart: body, body: const {});
    expect(s['rotate'], -45);
    expect(s['x'], 0);
    expect(s['y'], 0);
  });

  test(
    'a bone moved down on screen moves down in glTF, in units of 100 px',
    () {
      final s = scenePoseOf(
        'upper L',
        arm,
        {'x': -30.0, 'y': 50.0},
        bodyPart: body,
        body: const {},
      );
      expect(s['x'], closeTo(0.2, 1e-9));
      expect(s['y'], closeTo(-0.5, 1e-9));
    },
  );

  test('the body flips y and keeps its squash', () {
    final b = {'y': 20.0, 'scaleY': 0.9, 'scaleX': 1.1};
    final s = scenePoseOf('body', body, b, bodyPart: body, body: b);
    expect(s, {'x': 0.0, 'y': -0.2, 'scaleX': 1.1, 'scaleY': 0.9});
  });

  test('the eyes ride on the squashed body', () {
    final b = {'y': 20.0, 'scaleY': 0.5};
    final s = scenePoseOf('eyes', eyes, const {}, bodyPart: body, body: b);
    // Eyes sit 30 px above the body's pivot; squashed by half they sit 15 above, then move 20 down.
    expect(s['y'], closeTo(-(20 + 15) / 100, 1e-9));
    expect(s['scaleY'], 0.5);
  });
}
