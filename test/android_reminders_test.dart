import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:svenska_dagligen/reminders.dart';
import 'package:timezone/timezone.dart' as tz;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  test(
    'Android registers permission and routes notification payloads',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      addTearDown(() {
        debugDefaultTargetPlatformOverride = null;
        messenger.setMockMethodCallHandler(channel, null);
        channel.setMethodCallHandler(null);
      });
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return switch (call.method) {
          'initialize' => true,
          'requestNotificationsPermission' => true,
          'areNotificationsEnabled' => false,
          'getNotificationAppLaunchDetails' => {
            'notificationLaunchedApp': true,
            'notificationResponse': {
              'notificationResponseType': 0,
              'payload': 'today',
            },
          },
          _ => null,
        };
      });

      final notifications = DeviceReminderNotifications();
      var taps = 0;
      expect(await notifications.initialize(() => taps++), isTrue);
      expect(await notifications.isAllowed(), isFalse);
      expect(await notifications.requestPermission(), isTrue);
      await notifications.schedule(
        20261205,
        tz.TZDateTime.now(tz.UTC).add(const Duration(days: 1)),
      );

      final setup = calls.singleWhere((call) => call.method == 'initialize');
      expect(setup.arguments['defaultIcon'], 'ic_notification');
      final schedule = calls.singleWhere(
        (call) => call.method == 'zonedSchedule',
      );
      expect(schedule.arguments['body'], reminderText);
      expect(schedule.arguments['payload'], 'today');
      expect(
        schedule.arguments['platformSpecifics']['scheduleMode'],
        'inexactAllowWhileIdle',
      );

      const codec = StandardMethodCodec();
      await messenger.handlePlatformMessage(
        channel.name,
        codec.encodeMethodCall(
          const MethodCall('didReceiveNotificationResponse', {
            'notificationResponseType': 0,
            'payload': 'today',
          }),
        ),
        (_) {},
      );
      expect(taps, 1);
    },
  );
}
