import 'package:flutter_test/flutter_test.dart';
import 'package:playlift/src/perf/flight_log.dart';

FrameNote _frame({double ui = 4, double wait = 1, double since = 8.3}) =>
    FrameNote()
      ..ui = ui
      ..gpu = 3
      ..wait = wait
      ..since = since;

/// The log a `FLIGHTS` build writes: the slow frames of a flight, and nothing of the others.
void main() {
  test('a smooth flight is one line', () {
    final lines = flightLines('1 open', [
      for (var i = 0; i < 40; i++) _frame(),
    ]);
    expect(lines, [
      'FLIGHT 1 open: 40 frames of 8.3 ms, 0 slow, worst UI 4.0, GPU 3.0',
    ]);
  });

  test(
    'a frame that was long, late or missed is written with what happened',
    () {
      final lines = flightLines('2 open', [
        for (var i = 0; i < 10; i++) _frame(),
        _frame(ui: 30)..marks.add('built Now playing'),
        _frame(wait: 12),
        _frame(since: 25),
        for (var i = 0; i < 10; i++) _frame(),
      ]);
      expect(lines, hasLength(4));
      expect(lines.first, contains('3 slow, worst UI 30.0'));
      expect(lines[1], contains('#10'));
      expect(lines[1], endsWith('| built Now playing'));
    },
  );

  test('is off unless a build asks for it', () => expect(flightLog, isFalse));
}
