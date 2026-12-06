import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:svenska_dagligen/reminders.dart';
import 'package:svenska_dagligen/study_store.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'study_store_test.dart' show sampleDeck;

class FakeNotifications implements ReminderNotifications {
  bool allowed = true;
  bool launchedFromReminder = false;
  void Function()? onTap;
  final Map<int, tz.TZDateTime> pending = {};
  final Map<int, String> pendingCopy = {};

  tz.TZDateTime? get scheduledTime {
    final ordered = pending.values.toList()..sort();
    return ordered.firstOrNull;
  }

  tz.Location location = tz.UTC;

  @override
  Future<bool> initialize(void Function() onReminderTap) async {
    onTap = onReminderTap;
    return launchedFromReminder;
  }

  @override
  Future<bool> isAllowed() async => allowed;

  @override
  Future<bool> requestPermission() async => allowed;

  @override
  Future<tz.Location> localZone() async => location;

  @override
  Future<Set<int>> pendingIds() async => pending.keys.toSet();

  @override
  Future<void> cancel(int id) async {
    pending.remove(id);
    pendingCopy.remove(id);
  }

  @override
  Future<void> schedule(
    int id,
    tz.TZDateTime time, {
    String copy = reminderText,
  }) async {
    pending[id] = time;
    pendingCopy[id] = copy;
  }
}

void main() {
  sqfliteFfiInit();
  tzdata.initializeTimeZones();
  late StudyStore store;
  late FakeNotifications fake;
  late ReminderCoordinator reminders;
  final morning = DateTime.utc(2026, 11, 30, 7);

  setUp(() async {
    store = await StudyStore.open(
      sampleDeck(10),
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    fake = FakeNotifications();
    reminders = ReminderCoordinator(store, fake);
  });

  tearDown(() => store.close());

  Future<void> enable({int hour = 8, int minute = 0}) => store.saveSettings(
    ReminderSettings(enabled: true, hour: hour, minute: minute),
  );

  test('disabled or denied reminders clear any pending request', () async {
    await reminders.reconcile(morning);
    expect(fake.scheduledTime, isNull);
    await enable();
    await reminders.reconcile(morning);
    expect(fake.scheduledTime, tz.TZDateTime.utc(2026, 11, 30, 8));
    fake.allowed = false;
    await reminders.reconcile(morning);
    expect(fake.scheduledTime, isNull);
  });

  test(
    'completed Today moves the reminder to tomorrow while five remain',
    () async {
      await enable();
      final today = await store.loadToday(morning);
      for (final card in today.cards) {
        await store.openFront(morning, card.id);
        await store.answer(morning, card.id, AnswerOutcome.alreadyKnew);
      }
      await reminders.reconcile(morning);
      expect(fake.scheduledTime, tz.TZDateTime.utc(2026, 12, 1, 8));
      final tomorrow = DateTime.utc(2026, 12, 1);
      await store.loadToday(tomorrow);
      await store.openFront(tomorrow, 'card-5');
      await reminders.reconcile(DateTime.utc(2026, 12, 1, 7));
      expect(fake.scheduledTime, isNull);
    },
  );

  test(
    'a time edit replaces a pending request and avoids a second one that day',
    () async {
      await enable();
      await reminders.reconcile(morning);
      await enable(hour: 9, minute: 15);
      await reminders.reconcile(morning);
      expect(fake.scheduledTime, tz.TZDateTime.utc(2026, 11, 30, 9, 15));
      await enable(hour: 13);
      await reminders.reconcile(DateTime.utc(2026, 11, 30, 10));
      expect(fake.scheduledTime, tz.TZDateTime.utc(2026, 12, 1, 13));
    },
  );

  test('time zone change preserves the chosen wall time', () async {
    await enable(hour: 16);
    await reminders.reconcile(morning);
    fake.location = tz.getLocation('Europe/Stockholm');
    await reminders.reconcile(morning);
    expect(fake.scheduledTime?.location.name, 'Europe/Stockholm');
    expect(fake.scheduledTime?.hour, 16);
  });

  test(
    'a change in reminder copy replaces a pending request at the same time',
    () async {
      await enable();
      await reminders.reconcile(morning);
      const id = 20261130;
      final time = fake.pending[id];
      expect(time, isNotNull);
      expect(fake.pendingCopy[id], reminderText);

      await reminders.reconcile(
        morning,
        copy: '5 new Indonesian words for today',
      );

      expect(fake.pending[id], time);
      expect(fake.pendingCopy[id], '5 new Indonesian words for today');
    },
  );

  test(
    'a pending request with legacy reminder metadata is refreshed',
    () async {
      await enable();
      const id = 20261130;
      final time = tz.TZDateTime.utc(2026, 11, 30, 8);
      await store.saveReminderTime(id, time.millisecondsSinceEpoch);
      await fake.schedule(id, time, copy: 'Old notification body');

      await reminders.reconcile(morning);

      expect(fake.pending[id], time);
      expect(fake.pendingCopy[id], reminderText);
    },
  );

  test('alphabet reminders recur daily without reserving vocabulary', () async {
    await enable();
    const copy = 'Practise the Ukrainian alphabet today';
    await reminders.reconcile(morning, copy: copy, alphabetOnly: true);

    expect(fake.pendingCopy[20261130], copy);
    expect(fake.pendingCopy[20261201], copy);
    expect(fake.pending[20261201], tz.TZDateTime.utc(2026, 12, 1, 8));
    expect((await store.openFront(morning, 'card-0')).count, 0);
  });

  test('vocabulary eligibility uses the selected language store', () async {
    final directory = await Directory.systemTemp.createTemp('reminder-study-');
    addTearDown(() => directory.delete(recursive: true));
    final selected = await StudyStore.open(
      sampleDeck(3),
      factory: databaseFactoryFfi,
      path: '${directory.path}/selected.sqlite',
    );
    addTearDown(selected.close);
    await enable();

    expect(await reminders.reconcile(morning, studyStore: selected), isTrue);

    expect(fake.pending, isEmpty);
    expect((await store.openFront(morning, 'card-0')).count, 0);
    expect((await selected.openFront(morning, 'card-0')).count, 3);
  });
}
