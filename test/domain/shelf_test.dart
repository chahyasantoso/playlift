import 'package:flutter_test/flutter_test.dart';
import 'package:playlift/src/domain/shelf.dart';
import 'package:playlift/src/domain/workout.dart';

void main() {
  final shelf = Shelf.of(library);

  test('starts in the library order with the first workout at the front', () {
    expect(shelf.order, ['arm', 'leg', 'push', 'pull', 'core']);
    expect(shelf.front, 'arm');
    expect(shelf.held, isNull);
  });

  test('focus stays within the shelf', () {
    expect(shelf.focusOn(3).front, 'pull');
    expect(shelf.focusOn(-2).focus, 0);
    final end = shelf.focusOn(9);
    expect(end.focus, 5, reason: 'the spare place, after the last workout');
    expect(end.onSpare, isTrue);
    expect(end.hold(), same(end));
  });

  test('holding lifts the front workout and keeps the front on it', () {
    final held = shelf.focusOn(1).hold();
    expect(held.held, 'leg');
    expect(held.focusOn(3).front, 'leg');
  });

  test('a held workout moves one place at a time and the front follows', () {
    final moved = shelf.focusOn(1).hold().shift(1);
    expect(moved.order, ['arm', 'push', 'leg', 'pull', 'core']);
    expect(moved.front, 'leg');
    final twice = moved.shift(2);
    expect(twice.order, ['arm', 'push', 'pull', 'core', 'leg']);
    expect(twice.focus, 4);
  });

  test('a held workout stops at either end', () {
    final first = shelf.hold().shift(-1);
    expect(first.order, shelf.order);
    final last = shelf.focusOn(4).hold().shift(3);
    expect(last.order, shelf.order);
  });

  test('shifting with nothing held changes nothing', () {
    expect(shelf.shift(1), same(shelf));
  });

  test('dropping puts the workout down in its new place', () {
    final dropped = shelf.hold().shift(2).drop();
    expect(dropped.held, isNull);
    expect(dropped.order, ['leg', 'push', 'arm', 'pull', 'core']);
    expect(dropped.front, 'arm');
    expect(dropped.focusOn(0).front, 'leg');
  });
}
