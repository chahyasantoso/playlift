import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:wakelock_plus/wakelock_plus.dart';

/// What the phone shows in the app's place while a workout is in progress and the app is out of
/// sight.
@immutable
final class Notice {
  /// The workout and its exercise: "Arm day · Bicep curl".
  final String title;

  /// Where it is: "Set 2 of 3", "Rest, then set 3 of 3".
  final String text;

  /// When the set running now started, in ms on the wall clock; its clock counts up from it.
  final int? since;

  /// When the hold running now is over, in ms on the wall clock: the notice counts down to it, and
  /// the phone buzzes then with [after].
  final int? holdEnds;

  /// What the end of the hold brings: "Rest, then set 3 of 3".
  final String after;

  /// When the rest running now (or the one after the hold) ends, in ms on the wall clock: the notice
  /// counts down to it, and the phone buzzes then with [next].
  final int? restEnds;

  /// What comes after the rest: "Bicep curl, set 3 of 3".
  final String next;

  const Notice({
    required this.title,
    required this.text,
    this.since,
    this.holdEnds,
    this.after = '',
    this.restEnds,
    this.next = '',
  });

  /// The hold's end and the rest's, in order, each with what the notice shows until then.
  List<NoticeEnd> get ends => [
    if (holdEnds case final at?)
      NoticeEnd(at: at, text: text, title: 'Time is up', body: after),
    if (restEnds case final at?)
      NoticeEnd(
        at: at,
        text: holdEnds == null ? text : after,
        title: 'Rest over',
        body: next,
      ),
  ];

  @override
  String toString() =>
      'Notice($title, $text, since: $since, holdEnds: $holdEnds, after: $after, '
      'restEnds: $restEnds, next: $next)';
}

/// An end the phone buzzes for while the app is out of sight.
@immutable
final class NoticeEnd {
  /// When it comes, in ms on the wall clock.
  final int at;

  /// What the notice shows until then.
  final String text;

  /// What the buzz says.
  final String title;
  final String body;

  const NoticeEnd({
    required this.at,
    required this.text,
    required this.title,
    required this.body,
  });
}

/// What a workout asks of the phone beyond the app's own screen: the phone itself, or a recorder
/// in tests.
abstract interface class PhoneOut {
  /// Keeps the screen on, or lets it sleep as usual.
  void keepAwake(bool on);

  /// Asks, once, to be allowed to send notifications.
  void askToNotify();

  /// The app went out of sight: [notice] stands in for it.
  void away(Notice notice);

  /// The app is back (or the workout is over): what [away] put up goes.
  void back();
}

/// The phone: a wake lock, and notifications on Android and iOS. Anywhere else, only the wake lock.
///
/// On Android a service (`WorkoutService.kt`) counts a hold or a rest down and buzzes as it ends, as
/// some phones freeze an app that is out of sight, and its scheduled notifications with it. Where the
/// phone won't run it, and on iOS, the buzz is a scheduled notification.
final class RealPhone implements PhoneOut {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const _service = MethodChannel('playlift/workout');

  /// The notifications' ids: the workout in progress, and the buzz of each of [Notice.ends].
  static const _workoutId = 1;
  static const _buzzIds = {'Rest over': 2, 'Time is up': 3};

  /// The workout in progress, silent.
  static const _workoutChannel = AndroidNotificationChannel(
    'workout',
    'Workout in progress',
    description: 'The set or rest running while the app is away',
    importance: Importance.low,
    playSound: false,
    enableVibration: false,
  );

  /// A buzz, like the app's own: whatever is playing isn't talked over.
  static final _buzzChannel = AndroidNotificationChannel(
    'rest_over',
    'Rest over',
    description: 'A buzz when a rest or a hold ends and the app is away',
    importance: Importance.high,
    playSound: false,
    vibrationPattern: Int64List.fromList(const [0, 250, 150, 250]),
  );

  /// Drawn in one colour: `android/app/src/main/res/drawable/ic_stat_plate.xml`.
  static const _icon = 'ic_stat_plate';

  static bool get _notifies =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// What was asked last, so a quick lock and unlock is answered in order.
  Future<void> _last = Future.value();
  bool _ready = false;

  void _then(Future<void> Function() run) {
    if (!_notifies) return;
    _last = _last.then((_) async {
      try {
        if (!_ready) {
          await _plugin.initialize(
            settings: const InitializationSettings(
              android: AndroidInitializationSettings(_icon),
              // Asked for at the first rest or hold instead ([askToNotify]).
              iOS: DarwinInitializationSettings(
                requestAlertPermission: false,
                requestBadgePermission: false,
                requestSoundPermission: false,
              ),
            ),
          );
          _ready = true;
        }
        await run();
      } on Object catch (error) {
        // A phone that won't notify is no reason to stop the workout.
        debugPrint('Playlift: notifications failed ($error)');
      }
    });
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  void keepAwake(bool on) {
    unawaited(
      WakelockPlus.toggle(enable: on).catchError((Object error) {
        debugPrint('Playlift: the screen could not be kept on ($error)');
      }),
    );
  }

  @override
  void askToNotify() => _then(() async {
    await _android?.requestNotificationsPermission();
    await _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, sound: true);
  });

  @override
  void away(Notice notice) => _then(() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final ends = [
      for (final end in notice.ends)
        if (end.at > now) end,
    ];
    if (_android case final android?) {
      if (ends.isNotEmpty && await _serve(android, notice.title, ends)) return;
      await _showWorkout(notice);
    }
    for (final end in ends) {
      await _buzzAt(end);
    }
  });

  /// Has the service count down to [ends] and buzz; false when the phone won't run it.
  Future<bool> _serve(
    AndroidFlutterLocalNotificationsPlugin android,
    String title,
    List<NoticeEnd> ends,
  ) async {
    await android.createNotificationChannel(_workoutChannel);
    await android.createNotificationChannel(_buzzChannel);
    try {
      return await _service.invokeMethod<bool>('away', {
            'title': title,
            'workoutId': _workoutId,
            'workoutChannel': _workoutChannel.id,
            'buzzChannel': _buzzChannel.id,
            'ends': [
              for (final end in ends)
                {
                  'at': end.at,
                  'text': end.text,
                  'id': _buzzIds[end.title],
                  'title': end.title,
                  'body': end.body,
                },
            ],
          }) ??
          false;
    } on Exception catch (error) {
      debugPrint('Playlift: the workout service failed ($error)');
      return false;
    }
  }

  /// Schedules a notification that buzzes as [end] comes.
  Future<void> _buzzAt(NoticeEnd end) async {
    final exact = await _android?.canScheduleExactNotifications() ?? true;
    await _plugin.zonedSchedule(
      id: _buzzIds[end.title]!,
      title: end.title,
      body: end.body,
      scheduledDate: tz.TZDateTime.fromMillisecondsSinceEpoch(tz.UTC, end.at),
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _buzzChannel.id,
          _buzzChannel.name,
          channelDescription: _buzzChannel.description,
          importance: _buzzChannel.importance,
          priority: Priority.high,
          category: AndroidNotificationCategory.alarm,
          visibility: NotificationVisibility.public,
          playSound: _buzzChannel.playSound,
          vibrationPattern: _buzzChannel.vibrationPattern,
        ),
        iOS: const DarwinNotificationDetails(
          interruptionLevel: InterruptionLevel.active,
        ),
      ),
    );
  }

  /// The workout in progress, silent and there to stay until the app is back; a rest's, or a
  /// hold's, leaves by itself as it ends, when "Rest over" or "Time is up" takes its place.
  Future<void> _showWorkout(Notice notice) {
    final ends = notice.holdEnds ?? notice.restEnds;
    final since = notice.since;
    return _plugin.show(
      id: _workoutId,
      title: notice.title,
      body: notice.text,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _workoutChannel.id,
          _workoutChannel.name,
          channelDescription: _workoutChannel.description,
          importance: _workoutChannel.importance,
          priority: Priority.low,
          category: AndroidNotificationCategory.progress,
          visibility: NotificationVisibility.public,
          playSound: _workoutChannel.playSound,
          enableVibration: _workoutChannel.enableVibration,
          onlyAlertOnce: true,
          ongoing: true,
          autoCancel: false,
          showWhen: ends != null || since != null,
          when: ends ?? since,
          usesChronometer: ends != null || since != null,
          chronometerCountDown: ends != null,
          timeoutAfter: ends == null
              ? null
              : (ends - DateTime.now().millisecondsSinceEpoch).clamp(
                  1,
                  1 << 31,
                ),
        ),
      ),
    );
  }

  @override
  void back() => _then(() async {
    if (_android != null) await _service.invokeMethod<void>('back');
    for (final id in [_workoutId, ..._buzzIds.values]) {
      await _plugin.cancel(id: id);
    }
  });
}

/// Keeps what it was asked to do, for tests.
final class RecordedPhone implements PhoneOut {
  bool awake = false;
  int asked = 0;

  /// What stands in for the app now, or null while it is in sight.
  Notice? notice;

  @override
  void keepAwake(bool on) => awake = on;

  @override
  void askToNotify() => asked++;

  @override
  void away(Notice notice) => this.notice = notice;

  @override
  void back() => notice = null;
}
