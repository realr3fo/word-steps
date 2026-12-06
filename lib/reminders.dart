import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'study_store.dart';

const reminderText = '5 new Swedish words for today';
const _reminderPayload = 'today';
// iOS caps pending local requests at 64; replenished when the app is opened.
const _reminderWindowDays = 60;

abstract interface class ReminderNotifications {
  Future<bool> initialize(void Function() onReminderTap);
  Future<bool> isAllowed();
  Future<bool> requestPermission();
  Future<tz.Location> localZone();
  Future<Set<int>> pendingIds();
  Future<void> cancel(int id);
  Future<void> schedule(
    int id,
    tz.TZDateTime time, {
    String copy = reminderText,
  });
}

class ReminderCoordinator {
  ReminderCoordinator(this.store, this.notifications);

  final StudyStore store;
  final ReminderNotifications notifications;
  Future<void> _previous = Future.value();

  Future<bool> reconcile(
    DateTime instant, {
    StudyStore? studyStore,
    String copy = reminderText,
    bool alphabetOnly = false,
  }) {
    final reconciliation = _previous.then(
      (_) => _updateSchedule(instant, studyStore ?? store, copy, alphabetOnly),
    );
    _previous = reconciliation.then<void>((_) {}, onError: (Object _) {});
    return reconciliation;
  }

  Future<bool> _updateSchedule(
    DateTime instant,
    StudyStore studyStore,
    String copy,
    bool alphabetOnly,
  ) async {
    final settings = await store.loadSettings();
    final allowed = settings.enabled && await notifications.isAllowed();
    final saved = await store.reminderTimes();
    final savedCopy = await store.reminderCopies();
    final pending = await notifications.pendingIds();
    final desired = <int, tz.TZDateTime>{};
    final epoch = instant.millisecondsSinceEpoch;
    if (allowed) {
      final zone = await notifications.localZone();
      final now = tz.TZDateTime.from(instant, zone);
      var eligibleToday = true;
      var eligibleLater = true;
      if (!alphabetOnly) {
        final today = await studyStore.loadToday(now);
        eligibleToday = today.count == dailyLimit && !today.started;
        eligibleLater = await studyStore.unseenCount() >= dailyLimit;
      }
      for (var offset = 0; offset < _reminderWindowDays; offset++) {
        final eligible = offset == 0 ? eligibleToday : eligibleLater;
        if (!eligible) continue;

        final at = tz.TZDateTime(
          zone,
          now.year,
          now.month,
          now.day + offset,
          settings.hour,
          settings.minute,
        );
        final id = at.year * 10000 + at.month * 100 + at.day;
        final previouslyScheduled = saved[id];
        final alreadyDue =
            previouslyScheduled != null && previouslyScheduled <= epoch;
        if (at.isAfter(now) && !alreadyDue) desired[id] = at;
      }
    }

    for (final id in pending.difference(desired.keys.toSet())) {
      await notifications.cancel(id);
    }
    for (final entry in saved.entries) {
      // Preserve elapsed requests so an edit cannot send a second alert that day.
      if (!desired.containsKey(entry.key) && entry.value > epoch) {
        await store.saveReminderTime(entry.key, null);
      }
    }
    for (final entry in desired.entries) {
      final scheduledEpoch = entry.value.millisecondsSinceEpoch;
      if (pending.contains(entry.key) &&
          saved[entry.key] == scheduledEpoch &&
          savedCopy[entry.key] == copy) {
        continue;
      }
      await notifications.schedule(entry.key, entry.value, copy: copy);
      await store.saveReminderTime(entry.key, scheduledEpoch, copy: copy);
    }
    return allowed;
  }
}

class DeviceReminderNotifications implements ReminderNotifications {
  final _plugin = FlutterLocalNotificationsPlugin();

  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<bool> initialize(void Function() onReminderTap) async {
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) {
        if (response.payload == _reminderPayload) onReminderTap();
      },
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    return launch?.didNotificationLaunchApp == true &&
        launch?.notificationResponse?.payload == _reminderPayload;
  }

  @override
  Future<bool> isAllowed() async =>
      await _android?.areNotificationsEnabled() ??
      (await _ios?.checkPermissions())?.isEnabled ??
      false;

  @override
  Future<bool> requestPermission() async =>
      await _android?.requestNotificationsPermission() ??
      await _ios?.requestPermissions(alert: true, sound: true) ??
      false;

  @override
  Future<tz.Location> localZone() async {
    final info = await FlutterTimezone.getLocalTimezone();
    return tz.getLocation(info.identifier);
  }

  @override
  Future<Set<int>> pendingIds() async =>
      (await _plugin.pendingNotificationRequests())
          .map((request) => request.id)
          .toSet();

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);

  @override
  Future<void> schedule(
    int id,
    tz.TZDateTime time, {
    String copy = reminderText,
  }) => _plugin.zonedSchedule(
    id: id,
    body: copy,
    scheduledDate: time,
    notificationDetails: const NotificationDetails(
      android: AndroidNotificationDetails(
        'daily_study',
        'Daily study reminders',
        channelDescription: 'Reminders to practise your selected language.',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    ),
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    payload: _reminderPayload,
  );
}
