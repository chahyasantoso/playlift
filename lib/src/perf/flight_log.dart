import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../motion/trip_stage.dart';

/// Whether each flight between the Library and a page over it is written to the phone's log, with
/// its slow frames: only in a build made with `--dart-define=FLIGHTS=true`, to look for stutter
/// that comes and goes. Read it with `adb logcat -s flutter`, lines starting `FLIGHT`.
const flightLog = bool.fromEnvironment('FLIGHTS');

/// One frame as it was timed, in ms.
final class FrameNote {
  /// How far the flight was, 0 the Library and 1 the page, and the flight it was in.
  double p = 0;
  int flight = 0;

  /// The parts of the frame on the UI thread: the animations' tick, build, layout, paint, sending
  /// it off, and what ran after it.
  double tick = 0, build = 0, layout = 0, paint = 0, rest = 0, post = 0;

  /// How late the frame started after its vsync, as the UI thread was busy; the whole UI and GPU
  /// time; and the time from the last frame's vsync to this one's.
  double wait = 0, ui = 0, gpu = 0, since = 0;

  /// What happened in the frame, or since the one before it.
  final List<String> marks = [];

  FrameNote();

  bool slow(double period) =>
      ui > period || gpu > period || wait > period / 2 || since > period * 1.5;

  @override
  String toString() {
    String ms(double value) => value.toStringAsFixed(1);
    return 'p ${p.toStringAsFixed(2)} after ${ms(since)}, wait ${ms(wait)}, UI ${ms(ui)} '
        '(tick ${ms(tick)}, build ${ms(build)}, layout ${ms(layout)}, paint ${ms(paint)}, '
        'send ${ms(rest)}, post ${ms(post)}), GPU ${ms(gpu)}'
        '${marks.isEmpty ? '' : ' | ${marks.join('; ')}'}';
  }
}

/// The lines written for one flight: what it was, then each slow frame.
List<String> flightLines(String what, List<FrameNote> frames) {
  if (frames.isEmpty) return ['FLIGHT $what: no frames'];
  final steps = [for (final frame in frames.skip(1)) frame.since]..sort();
  final period = steps.isEmpty ? 16.7 : steps[steps.length ~/ 2];
  final slow = [
    for (final (i, frame) in frames.indexed)
      if (frame.slow(period)) (i, frame),
  ];
  double worst(double Function(FrameNote) of) =>
      frames.map(of).reduce((a, b) => a > b ? a : b);
  return [
    'FLIGHT $what: ${frames.length} frames of ${period.toStringAsFixed(1)} ms, '
        '${slow.length} slow, worst UI ${worst((f) => f.ui).toStringAsFixed(1)}, '
        'GPU ${worst((f) => f.gpu).toStringAsFixed(1)}',
    for (final (i, frame) in slow) 'FLIGHT   #$i $frame',
  ];
}

/// Notes what happens on the way of a flight, and writes each one down once it is over. Does
/// nothing unless [flightLog].
abstract final class FlightLog {
  static final Stopwatch _clock = Stopwatch()..start();
  static final List<String> _marks = [];
  static final Map<int, FrameNote> _open = {};
  static final List<FrameNote> _flight = [];
  static TripStage? _trip;
  static String _what = '';
  static int _count = 0;
  static int _now = 0;
  static double _landed = 0;
  static double _lastVsync = 0;
  static Finalizer<Object>? _swept;

  static double get _ms => _clock.elapsedMicroseconds / 1000;

  /// Notes that [what] happened now.
  static void mark(String what) {
    if (!flightLog) return;
    if (_marks.length < 40) _marks.add(what);
  }

  /// Follows [trip]'s flights.
  static void follow(TripStage trip) {
    if (!flightLog || identical(_trip, trip)) return;
    _trip = trip;
    trip.trip.addListener(_changed);
    SchedulerBinding.instance.addTimingsCallback(_timed);
    _swept = Finalizer((_) {
      mark('garbage collected');
      _watchSweep();
    });
    _watchSweep();
  }

  // A small object nobody keeps: once it is gone, the memory was swept.
  static void _watchSweep() => _swept?.attach(Object(), 0);

  static void _changed() {
    final trip = _trip!;
    final on = trip.trip.value;
    if (on == null) {
      mark('landed');
      _landed = _ms;
      final flight = _now;
      // The frames right after the landing count too, and their times come in up to a second late.
      Timer(const Duration(milliseconds: 250), () {
        if (_now == flight) _now = 0;
      });
      Timer(const Duration(milliseconds: 1800), () => _write(flight));
      return;
    }
    if (_now != 0) mark('set off before the last one was done');
    _now = ++_count;
    mark('set off');
    _what =
        '$_count ${trip.p < 0.5 ? 'open' : 'back from'} ${on.kind.name} "${on.workout.title}", '
        '${_count == 1 ? 'the first' : '${((_ms - _landed) / 1000).toStringAsFixed(1)} s after the last'}';
    _names[_count] = _what;
  }

  static final Map<int, String> _names = {};

  static void _write(int flight) {
    final frames = [
      for (final frame in _flight)
        if (frame.flight == flight) frame,
    ];
    _flight.removeWhere((frame) => frame.flight <= flight);
    // print, not debugPrint: it is written in a release build too, and not held back.
    // ignore: avoid_print
    flightLines(_names.remove(flight) ?? '$flight', frames).forEach(print);
  }

  static void _timed(List<ui.FrameTiming> timings) {
    for (final timing in timings) {
      final vsync =
          timing.timestampInMicroseconds(ui.FramePhase.vsyncStart) / 1000;
      final since = vsync - _lastVsync;
      _lastVsync = vsync;
      final note = _open.remove(timing.frameNumber);
      if (note == null || note.flight == 0) continue;
      note
        ..since = since
        ..wait = timing.vsyncOverhead.inMicroseconds / 1000
        ..ui = timing.buildDuration.inMicroseconds / 1000
        ..gpu = timing.rasterDuration.inMicroseconds / 1000;
      _flight.add(note);
    }
    if (_open.length > 600) _open.clear();
  }
}

/// The app's binding with each part of a frame timed, for [FlightLog].
final class FlightBinding extends WidgetsFlutterBinding {
  static WidgetsBinding ensureInitialized() {
    if (_made == null) FlightBinding();
    return WidgetsBinding.instance;
  }

  static FlightBinding? _made;

  FrameNote? _frame;
  double _began = 0, _drew = 0, _sent = 0;

  @override
  void initInstances() {
    super.initInstances();
    _made = this;
  }

  @override
  PipelineOwner createRootPipelineOwner() => _TimedOwner(this);

  @override
  BinaryMessenger createBinaryMessenger() =>
      _NotedMessenger(super.createBinaryMessenger());

  @override
  void handleBeginFrame(Duration? rawTimeStamp) {
    _began = FlightLog._ms;
    _frame = FrameNote();
    super.handleBeginFrame(rawTimeStamp);
    _frame!.tick = FlightLog._ms - _began;
  }

  @override
  void drawFrame() {
    _drew = FlightLog._ms;
    super.drawFrame();
    _sent = FlightLog._ms;
    final frame = _frame;
    if (frame == null) return;
    frame.rest = _sent - _drew - frame.build - frame.layout - frame.paint;
  }

  @override
  void handleDrawFrame() {
    super.handleDrawFrame();
    final frame = _frame;
    if (frame == null) return;
    frame
      ..post = FlightLog._ms - _sent
      ..p = FlightLog._trip?.p ?? 0
      ..flight = FlightLog._now
      ..marks.addAll(FlightLog._marks);
    FlightLog._marks.clear();
    // Only now: while the frame begins, the engine still gives the last one's number.
    FlightLog._open[platformDispatcher.frameData.frameNumber] = frame;
    _frame = null;
  }
}

/// The root of the render trees, timing their layout and paint.
final class _TimedOwner extends PipelineOwner {
  final FlightBinding binding;

  _TimedOwner(this.binding) : super(onSemanticsUpdate: (_) {});

  @override
  void flushLayout() {
    final from = FlightLog._ms;
    binding._frame?.build = from - binding._drew;
    super.flushLayout();
    binding._frame?.layout = FlightLog._ms - from;
  }

  @override
  void flushPaint() {
    final from = FlightLog._ms;
    super.flushPaint();
    binding._frame?.paint = FlightLog._ms - from;
  }
}

/// Notes each message to and from the phone's side, which on Android runs on the UI thread too.
final class _NotedMessenger implements BinaryMessenger {
  final BinaryMessenger inner;

  const _NotedMessenger(this.inner);

  @override
  Future<ByteData?>? send(String channel, ByteData? message) {
    FlightLog.mark('to $channel');
    return inner.send(channel, message);
  }

  @override
  void setMessageHandler(String channel, MessageHandler? handler) =>
      inner.setMessageHandler(
        channel,
        handler == null
            ? null
            : (message) {
                FlightLog.mark('from $channel');
                return handler(message);
              },
      );

  @override
  // ignore: deprecated_member_use
  Future<void> handlePlatformMessage(
    String channel,
    ByteData? data,
    ui.PlatformMessageResponseCallback? callback,
    // ignore: deprecated_member_use
  ) => inner.handlePlatformMessage(channel, data, callback);
}
