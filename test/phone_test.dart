import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playlift/src/state/phone.dart';

/// What the app asks of Android as it goes out of sight: the service, or else notifications.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const service = MethodChannel('playlift/workout');
  const plugin = MethodChannel('dexterous.com/flutter/local_notifications');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// Every call to either channel, in order.
  late List<MethodCall> calls;

  /// Whether the phone lets the service run.
  late bool runs;

  List<String> names() => [for (final call in calls) call.method];

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    calls = [];
    runs = true;
    messenger
      ..setMockMethodCallHandler(service, (call) async {
        calls.add(call);
        return call.method == 'away' ? runs : null;
      })
      ..setMockMethodCallHandler(plugin, (call) async {
        calls.add(call);
        return switch (call.method) {
          'initialize' || 'canScheduleExactNotifications' => true,
          _ => null,
        };
      });
  });

  tearDown(() {
    messenger
      ..setMockMethodCallHandler(service, null)
      ..setMockMethodCallHandler(plugin, null);
    debugDefaultTargetPlatformOverride = null;
  });

  int inSeconds(int seconds) =>
      DateTime.now().millisecondsSinceEpoch + seconds * 1000;

  test(
    'a hold and the rest after it: the service counts both down and buzzes',
    () async {
      final hold = inSeconds(45);
      final rest = inSeconds(105);
      RealPhone().away(
        Notice(
          title: 'Core day · Plank hold',
          text: 'Set 1 of 3, 0:45',
          holdEnds: hold,
          after: 'Rest, then set 2 of 3',
          restEnds: rest,
          next: 'Plank hold, set 2 of 3',
        ),
      );
      await pumpEventQueue();

      final asked = calls.singleWhere((call) => call.method == 'away');
      expect(asked.arguments, {
        'title': 'Core day · Plank hold',
        'workoutId': 1,
        'workoutChannel': 'workout',
        'buzzChannel': 'rest_over',
        'ends': [
          {
            'at': hold,
            'text': 'Set 1 of 3, 0:45',
            'id': 3,
            'title': 'Time is up',
            'body': 'Rest, then set 2 of 3',
          },
          {
            'at': rest,
            'text': 'Rest, then set 2 of 3',
            'id': 2,
            'title': 'Rest over',
            'body': 'Plank hold, set 2 of 3',
          },
        ],
      });
      // Its channels are there first, and nothing buzzes twice.
      expect(names(), [
        'initialize',
        'createNotificationChannel',
        'createNotificationChannel',
        'away',
      ]);
    },
  );

  test('the service not allowed: the buzz is scheduled instead', () async {
    runs = false;
    RealPhone().away(
      Notice(
        title: 'Arm day · Bicep curl',
        text: 'Rest, then set 3 of 3',
        restEnds: inSeconds(60),
        next: 'Bicep curl, set 3 of 3',
      ),
    );
    await pumpEventQueue();
    expect(
      names(),
      containsAllInOrder(<String>['away', 'show', 'zonedSchedule']),
    );
    expect(names().where((name) => name == 'zonedSchedule'), hasLength(1));
  });

  test('a set counted in reps has no end: only its notice shows', () async {
    RealPhone().away(
      Notice(
        title: 'Arm day · Bicep curl',
        text: 'Set 1 of 3',
        since: inSeconds(-20),
      ),
    );
    await pumpEventQueue();
    expect(names(), ['initialize', 'show']);
  });

  test('a rest already over is not buzzed for again', () async {
    RealPhone().away(
      Notice(
        title: 'Arm day · Bicep curl',
        text: 'Set 2 of 3 · Ready',
        restEnds: inSeconds(-5),
      ),
    );
    await pumpEventQueue();
    expect(names(), ['initialize', 'show']);
  });

  test('away and right back: the service stops after it started', () async {
    RealPhone()
      ..away(
        Notice(
          title: 'Arm day · Bicep curl',
          text: 'Rest, then set 3 of 3',
          restEnds: inSeconds(60),
        ),
      )
      ..back();
    await pumpEventQueue();
    expect(names().sublist(names().indexOf('away')), [
      'away',
      'back',
      'cancel',
      'cancel',
      'cancel',
    ]);
  });
}
