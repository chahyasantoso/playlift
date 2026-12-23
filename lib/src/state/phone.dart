import 'dart:async';

import 'package:flutter/foundation.dart';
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

  @override
  String toString() =>
      'Notice($title, $text, since: $since, holdEnds: $holdEnds, after: $after, '
      'restEnds: $restEnds, next: $next)';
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
final class RealPhone implements PhoneOut {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  /// The notifications' ids: the workout in progress, the rest being over, and a hold's time being
  /// up.
  static const _workoutId = 1;
  static const _restOverId = 2;
  static const _timeUpId = 3;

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
    if (_android != null) await _showWorkout(notice);
    if (notice.holdEnds case final ends?) {
      await _buzzAt(
        ends,
        id: _timeUpId,
        title: 'Time is up',
        body: notice.after,
      );
    }
    if (notice.restEnds case final ends?) {
      await _buzzAt(
        ends,
        id: _restOverId,
        title: 'Rest over',
        body: notice.next,
      );
    }
  });

  /// A notification that buzzes at [ends], in ms on the wall clock; none when that has gone by.
  Future<void> _buzzAt(
    int ends, {
    required int id,
    required String title,
    required String body,
  }) async {
    final at = tz.TZDateTime.fromMillisecondsSinceEpoch(tz.UTC, ends);
    if (!at.isAfter(tz.TZDateTime.now(tz.UTC))) return;
    final exact = await _android?.canScheduleExactNotifications() ?? true;
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: at,
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'rest_over',
          'Rest over',
          channelDescription:
              'A buzz when a rest or a hold ends and the app is away',
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.alarm,
          visibility: NotificationVisibility.public,
          // A buzz, like the app's own: whatever is playing isn't talked over.
          playSound: false,
          vibrationPattern: Int64List.fromList(const [0, 250, 150, 250]),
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
          'workout',
          'Workout in progress',
          channelDescription: 'The set or rest running while the app is away',
          importance: Importance.low,
          priority: Priority.low,
          category: AndroidNotificationCategory.progress,
          visibility: NotificationVisibility.public,
          playSound: false,
          enableVibration: false,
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
    await _plugin.cancel(id: _workoutId);
    await _plugin.cancel(id: _restOverId);
    await _plugin.cancel(id: _timeUpId);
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
