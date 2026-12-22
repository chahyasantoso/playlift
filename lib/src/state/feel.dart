import 'dart:async';
import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'workout_store.dart';

/// The moments the phone answers with a buzz, and for some the plate's click.
enum Cue {
  /// Play was pressed: a light tap, and the plate's click as it spins up.
  play,

  /// Play was pressed before a hold: a light tap, as there is still time to get in place.
  ready,

  /// A hold reached its goal: a firm double pulse, and the plate's click as it settles.
  timeUp,

  /// Done (or Log) was pressed: a firm tap, and the plate's click as it settles.
  done,

  /// A rest ended and the next set started by itself: a double pulse, and the spin-up click.
  autoplay,

  /// A rest ended and nothing plays by itself: the double pulse alone.
  restOver,

  /// A rest, a hold or the time to get in place has 3, 2 or 1 seconds left: a light tick, and a soft one to hear.
  countdown,

  /// − or + changed the reps or the rest: a tick.
  nudge,

  /// Another cover came to the Library's front as the drum turned: the lightest tick.
  cover,
}

/// What actually buzzes and clicks: the phone, or a recorder in tests.
abstract interface class FeelOut {
  void buzz(Cue cue);

  /// The plate's click: [up] as it spins up, otherwise as it settles.
  void click({required bool up});

  /// The countdown's soft tick.
  void tick();
}

/// Buzzes with the phone's haptics, and clicks with the short sounds in `assets/sounds`
/// (made by `tool/sound/click.py`). The clicks follow the phone's silent switch.
final class PhoneFeel implements FeelOut {
  AudioPlayer? _up;
  AudioPlayer? _down;
  AudioPlayer? _tick;

  @override
  void buzz(Cue cue) {
    switch (cue) {
      case Cue.play || Cue.ready || Cue.countdown:
        HapticFeedback.lightImpact();
      case Cue.done:
        HapticFeedback.heavyImpact();
      case Cue.timeUp:
        HapticFeedback.heavyImpact();
        Timer(const Duration(milliseconds: 130), HapticFeedback.heavyImpact);
      case Cue.autoplay || Cue.restOver:
        HapticFeedback.mediumImpact();
        Timer(const Duration(milliseconds: 110), HapticFeedback.mediumImpact);
      case Cue.nudge || Cue.cover:
        HapticFeedback.selectionClick();
    }
  }

  @override
  void click({required bool up}) {
    final player = up
        ? (_up ??= _player('sounds/plate_up.wav'))
        : (_down ??= _player('sounds/plate_down.wav'));
    unawaited(
      _play(player, up ? 'sounds/plate_up.wav' : 'sounds/plate_down.wav'),
    );
  }

  @override
  void tick() {
    const asset = 'sounds/rest_tick.wav';
    unawaited(_play(_tick ??= _player(asset), asset));
  }

  static AudioPlayer _player(String asset) {
    final player = AudioPlayer()
      ..setPlayerMode(PlayerMode.lowLatency)
      ..setReleaseMode(ReleaseMode.stop)
      // Nobody asks how far a click has got. Left on, it asks the phone on every frame, and for
      // good: in low latency mode a player never hears that its sound is over.
      ..positionUpdater = null;
    // Quiet when the phone is on silent, and under any music that is playing.
    player.setAudioContext(
      AudioContextConfig(
        respectSilence: true,
        focus: AudioContextConfigFocus.mixWithOthers,
      ).build(),
    );
    return player;
  }

  static Future<void> _play(AudioPlayer player, String asset) async {
    try {
      await player.stop();
      await player.play(AssetSource(asset), volume: 0.7);
    } on Object {
      // A click that can't play is no reason to stop the workout.
    }
  }
}

/// Keeps what it was asked to do, for tests.
final class RecordedFeel implements FeelOut {
  final List<String> heard = [];

  @override
  void buzz(Cue cue) => heard.add('buzz ${cue.name}');

  @override
  void click({required bool up}) => heard.add(up ? 'click up' : 'click down');

  @override
  void tick() => heard.add('tick');
}

/// How the app feels and what it remembers about the user's first run: whether the plate clicks,
/// whether the next set plays by itself after a rest, and whether the first-run guide was seen
/// and the phone's notifications asked for. All are kept on the phone.
class Feel extends ChangeNotifier {
  final FeelOut out;
  final WorkoutSaver? saver;
  bool _sound;
  bool _autoplay;
  bool _guided;
  bool _asked;

  Feel({
    FeelOut? out,
    this.saver,
    bool sound = true,
    bool autoplay = true,
    bool guided = false,
    bool asked = false,
  }) : out = out ?? RecordedFeel(),
       // ignore: prefer_initializing_formals
       _sound = sound,
       // ignore: prefer_initializing_formals
       _autoplay = autoplay,
       // ignore: prefer_initializing_formals
       _asked = asked,
       // ignore: prefer_initializing_formals
       _guided = guided;

  /// The feel kept under [saver], answered by the phone.
  static Future<Feel> load(WorkoutSaver saver) async {
    final json = await saver.read();
    var sound = true;
    var autoplay = true;
    var guided = false;
    var asked = false;
    if (json != null) {
      try {
        final map = jsonDecode(json) as Map<String, Object?>;
        sound = map['sound'] as bool? ?? true;
        autoplay = map['autoplay'] as bool? ?? true;
        guided = map['guided'] as bool? ?? false;
        asked = map['asked'] as bool? ?? false;
      } on Object {
        // A broken record starts afresh.
      }
    }
    return Feel(
      out: PhoneFeel(),
      saver: saver,
      sound: sound,
      autoplay: autoplay,
      guided: guided,
      asked: asked,
    );
  }

  /// Whether the plate clicks on Play and Done.
  bool get sound => _sound;

  /// Whether the next set plays by itself when a rest ends; otherwise it waits on Play.
  bool get autoplay => _autoplay;

  /// Whether the first-run guide on Now playing has been seen.
  bool get guided => _guided;

  /// Whether the phone's leave to send notifications has been asked for.
  bool get asked => _asked;

  set autoplay(bool on) {
    if (on == _autoplay) return;
    _autoplay = on;
    _changed();
  }

  /// The phone's leave to send notifications was asked for: it isn't asked for again.
  void markAsked() {
    if (_asked) return;
    _asked = true;
    _changed();
  }

  set sound(bool on) {
    if (on == _sound) return;
    _sound = on;
    _changed();
  }

  /// The guide was seen (or skipped): it won't show by itself again.
  void markGuided() {
    if (_guided) return;
    _guided = true;
    _changed();
  }

  /// The phone answers [cue]: always a buzz, and the plate's click on a set's start or end
  /// while the sound is on.
  void cue(Cue cue) {
    out.buzz(cue);
    if (!_sound) return;
    switch (cue) {
      case Cue.play || Cue.autoplay:
        out.click(up: true);
      case Cue.done || Cue.timeUp:
        out.click(up: false);
      case Cue.countdown:
        out.tick();
      case Cue.nudge || Cue.ready || Cue.restOver || Cue.cover:
        break;
    }
  }

  void _changed() {
    notifyListeners();
    saver?.write(
      jsonEncode({
        'sound': _sound,
        'autoplay': _autoplay,
        'guided': _guided,
        'asked': _asked,
      }),
    );
  }
}
