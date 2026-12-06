import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:svenska_dagligen/deck.dart';
import 'package:svenska_dagligen/main.dart';
import 'package:svenska_dagligen/reminders.dart';
import 'package:svenska_dagligen/study_store.dart';

import 'study_store_test.dart' show sampleDeck;
import 'reminders_test.dart' show FakeNotifications;

void main() {
  sqfliteFfiInit();

  Future<StudyStore> present(
    WidgetTester tester,
    int count, {
    FakeNotifications? fake,
    List<CardEntry>? deck,
    Future<void> Function(StudyStore)? seed,
    Future<String> Function()? loadVersion,
    Future<StudyStore> Function(StudyLanguage)? openLanguage,
  }) async {
    late StudyStore store;
    await tester.runAsync(() async {
      store = await StudyStore.open(
        deck ?? sampleDeck(count),
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
      await seed?.call(store);
    });
    addTearDown(store.close);
    await tester.pumpWidget(
      SvenskaApp(
        store: store,
        reminders: ReminderCoordinator(store, fake ?? FakeNotifications()),
        clock: () => DateTime(2026, 11, 30, 7),
        loadVersion: loadVersion,
        openLanguage: openLanguage,
      ),
    );
    await flush(tester);
    return store;
  }

  testWidgets(
    'a one-word session hides English until flip and records progress',
    (tester) async {
      await present(tester, 1);
      expect(find.text('1 new word'), findsOneWidget);
      await tester.tap(find.text('Start studying'));
      await flush(tester);
      expect(find.text('ord 0'), findsOneWidget);
      expect(find.text('word 0'), findsNothing);
      expect(find.text('Ett exempel.'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('flippable-word-card')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(find.text('word 0'), findsNothing);
      await tester.pumpAndSettle();
      expect(find.text('word 0'), findsOneWidget);
      expect(find.text('Ett exempel.'), findsOneWidget);
      expect(find.text('Already knew it'), findsOneWidget);
      expect(find.text('Still learning'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('flippable-word-card')));
      await tester.pumpAndSettle();
      expect(find.text('word 0'), findsNothing);
      expect(find.text('Still learning'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('flippable-word-card')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Skip'));
      await flush(tester);
      expect(find.text('You’re done for today'), findsOneWidget);
    },
  );

  testWidgets(
    'Blitz passes five cards and loops without spending daily words',
    (tester) async {
      final store = await present(tester, 7);
      final blitz = find.text('Blitz mode');
      await tester.ensureVisible(blitz);
      await tester.tap(blitz);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('flippable-word-card')));
      await tester.pumpAndSettle();
      expect(find.text('word 0'), findsOneWidget);
      expect(find.text('Still learning'), findsNothing);
      for (var index = 1; index <= 6; index++) {
        await tester.tap(find.text('Next card'));
        await tester.pumpAndSettle();
        expect(find.text('ord $index'), findsOneWidget);
      }
      await tester.tap(find.text('Start another pass'));
      await tester.pumpAndSettle();
      expect(find.text('ord 0'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('5 new words'), findsOneWidget);
      expect(await tester.runAsync(store.unseenCount), 7);
      expect(await tester.runAsync(store.loadLessonHistory), isEmpty);
    },
  );

  testWidgets('a noun article is revealed only after flipping', (tester) async {
    await present(
      tester,
      1,
      deck: const [
        CardEntry(
          id: 'receipt',
          word: 'kvitto',
          gloss: 'a receipt',
          example: 'Spara kvittot.',
          partOfSpeech: 'noun',
          article: 'ett',
        ),
      ],
    );
    await tester.tap(find.text('Start studying'));
    await flush(tester);
    expect(find.text('kvitto'), findsOneWidget);
    expect(find.text('ett kvitto'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('flippable-word-card')));
    await tester.pumpAndSettle();
    expect(find.text('ett kvitto'), findsOneWidget);
  });

  testWidgets('zero words shows deck completion with no study action', (
    tester,
  ) async {
    await present(tester, 0);
    expect(find.text('You’ve seen every word'), findsOneWidget);
    expect(find.text('Start studying'), findsNothing);
  });

  testWidgets('lesson history rereads seen cards without changing progress', (
    tester,
  ) async {
    final yesterday = DateTime(2026, 11, 29);
    final today = DateTime(2026, 11, 30);
    final store = await present(
      tester,
      7,
      seed: (store) async {
        await store.loadToday(DateTime(2026, 11, 28));
        await store.loadToday(yesterday);
        await store.openFront(yesterday, 'card-0');
        await store.answer(yesterday, 'card-0', AnswerOutcome.stillLearning);
        await store.openFront(yesterday, 'card-1');
      },
    );
    await tester.tap(find.text('Start studying'));
    await flush(tester);
    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Lesson history'));
    await tester.tap(find.text('Lesson history'));
    await flush(tester);

    expect(find.text('Saturday, November 28, 2026'), findsNothing);
    await tester.tap(find.text('Yesterday'));
    await tester.pumpAndSettle();
    expect(find.text('ord 0'), findsOneWidget);
    expect(find.text('ord 1'), findsOneWidget);
    expect(find.text('word 0'), findsOneWidget);
    expect(find.text('ord 3'), findsNothing);
    expect(find.text('Still learning'), findsNothing);
    await tester.tap(find.text('Yesterday'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    expect(find.text('ord 2'), findsOneWidget);
    expect(find.text('word 2'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Continue studying'), findsOneWidget);
    expect(await tester.runAsync(store.unseenCount), 4);
    expect(
      await tester.runAsync(() => store.recordedOutcome(yesterday, 'card-0')),
      AnswerOutcome.stillLearning,
    );
    expect(
      await tester.runAsync(() => store.recordedOutcome(today, 'card-2')),
      isNull,
    );
  });

  testWidgets(
    'Settings enables the full advanced deck without exposing cards',
    (tester) async {
      final store = await present(
        tester,
        1,
        deck: [
          ...sampleDeck(1),
          const CardEntry(
            id: 'advanced',
            word: 'belägga',
            gloss: 'to substantiate',
            example: 'Hon belägger påståendet.',
            partOfSpeech: 'verb',
            level: StudyLevel.advanced,
          ),
        ],
      );
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButton<StudyLevel>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Advanced · Gymnasial nivå 3').last);
      await flush(tester);
      final browse = find.text('Browse exam vocabulary');
      await tester.ensureVisible(browse);
      await tester.tap(browse);
      await tester.pumpAndSettle();
      expect(find.text('belägga'), findsOneWidget);
      expect(find.text('to substantiate'), findsOneWidget);
      expect(await tester.runAsync(store.unseenCount), 1);
    },
  );

  testWidgets('due reviews offer recall practice and save an answer', (
    tester,
  ) async {
    final priorDay = DateTime(2026, 11, 29);
    final store = await present(
      tester,
      2,
      seed: (store) async {
        await store.loadToday(priorDay);
        await store.openFront(priorDay, 'card-0');
        await store.answer(priorDay, 'card-0', AnswerOutcome.stillLearning);
      },
    );
    await tester.ensureVisible(find.text('Review words'));
    await tester.tap(find.text('Review words'));
    await flush(tester);
    expect(find.text('ord 0'), findsOneWidget);
    expect(find.text('word 0'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('flippable-word-card')));
    await tester.pumpAndSettle();
    expect(find.text('word 0'), findsOneWidget);
    await tester.tap(find.text('Remembered'));
    await flush(tester);
    expect(find.text('Review complete.'), findsOneWidget);
    expect(await tester.runAsync(store.unseenCount), 1);
  });

  testWidgets('an upgraded installation shows its actual version in Settings', (
    tester,
  ) async {
    await present(
      tester,
      1,
      seed: (store) async {
        await store.loadToday(DateTime(2026, 11, 29));
      },
      loadVersion: () async => '1.2.0 (build 5)',
    );
    expect(find.text('Updated to 1.2.0 (build 5)'), findsOneWidget);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Version 1.2.0 (build 5)'), findsOneWidget);
  });

  testWidgets(
    'Today opens the learned vocabulary record for the current level',
    (tester) async {
      final priorDay = DateTime(2026, 11, 29);
      await present(
        tester,
        2,
        seed: (store) async {
          await store.loadToday(priorDay);
          await store.openFront(priorDay, 'card-0');
          await store.answer(priorDay, 'card-0', AnswerOutcome.alreadyKnew);
        },
      );
      final learned = find.text('Learned words');
      await tester.ensureVisible(learned);
      await tester.tap(learned);
      await flush(tester);
      expect(find.text('Already knew (1)'), findsOneWidget);
      expect(find.text('ord 0'), findsOneWidget);
      expect(find.text('Learned in review (0)'), findsOneWidget);
    },
  );

  testWidgets(
    'appearance follows the system by default and can be overridden',
    (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final store = await present(tester, 1);
      Brightness brightness() =>
          Theme.of(tester.element(find.byType(Scaffold).first)).brightness;
      expect(brightness(), Brightness.dark);
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Appearance'), findsOneWidget);
      await tester.tap(find.text('Light'));
      await flush(tester);
      expect(brightness(), Brightness.light);
      expect(store.appearance.name, 'light');
      await tester.tap(find.text('System'));
      await flush(tester);
      expect(brightness(), Brightness.dark);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await tester.pumpAndSettle();
      expect(brightness(), Brightness.light);
      await tester.tap(find.text('Dark'));
      await flush(tester);
      expect(brightness(), Brightness.dark);
      expect(store.appearance, StudyAppearance.dark);
    },
  );

  testWidgets(
    'switching languages preserves independent study and manual alphabet gate',
    (tester) async {
      final fake = FakeNotifications();
      final directory = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('word-steps-languages-'),
      ))!;
      addTearDown(() => directory.delete(recursive: true));
      final stores = <StudyLanguage, StudyStore>{};
      final swedish = await present(
        tester,
        5,
        fake: fake,
        openLanguage: (language) async {
          final store = await StudyStore.open(
            await loadDeck(language),
            factory: databaseFactoryFfi,
            path: '${directory.path}/${language.code}.sqlite',
          );
          stores[language] = store;
          addTearDown(store.close);
          return store;
        },
      );

      Future<void> switchTo(String label) async {
        await tester.tap(find.text('Settings'));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(DropdownButton<StudyLanguage>));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label).last);
        await flush(tester);
      }

      await switchTo('Ukrainian');
      expect(find.text('Alphabet practice'), findsOneWidget);
      final ukrainian = stores[StudyLanguage.ukrainian]!;
      fake.onTap?.call();
      await flush(tester);
      expect(find.text('Alphabet practice'), findsOneWidget);
      expect(await tester.runAsync(ukrainian.unseenCount), 35);

      await switchTo('Indonesian');
      expect(find.byKey(const ValueKey('flippable-word-card')), findsOneWidget);
      final indonesian = stores[StudyLanguage.indonesian]!;
      expect(await tester.runAsync(indonesian.unseenCount), 34);
      expect(
        await tester.runAsync(() => swedish.readPreference('study_language')),
        'id',
      );
      expect(await tester.runAsync(swedish.unseenCount), 5);

      await tester.tap(find.text('Today'));
      await tester.pumpAndSettle();
      await switchTo('Ukrainian');
      final ready = find.text('I’m ready for words');
      await tester.ensureVisible(ready);
      await tester.tap(ready);
      await flush(tester);
      expect(find.text('5 new words'), findsOneWidget);
      expect(
        await tester.runAsync(() => ukrainian.readPreference('alphabet_ready')),
        'true',
      );

      await switchTo('Swedish');
      expect(find.text('5 new words'), findsOneWidget);
      expect(await tester.runAsync(swedish.unseenCount), 5);
    },
  );

  testWidgets('a cold reminder tap opens the Swedish front immediately', (
    tester,
  ) async {
    final fake = FakeNotifications()..launchedFromReminder = true;
    final store = await present(tester, 5, fake: fake);
    expect(find.text('ord 0'), findsOneWidget);
    expect(find.byKey(const ValueKey('flippable-word-card')), findsOneWidget);
    expect(await tester.runAsync(store.unseenCount), 4);
  });

  testWidgets('a warm reminder tap resumes the front from Settings', (
    tester,
  ) async {
    final fake = FakeNotifications();
    await present(tester, 5, fake: fake);
    expect(find.text('5 new words'), findsOneWidget);
    await tester.tap(find.text('Start studying'));
    await flush(tester);
    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Daily reminder'), findsOneWidget);
    await tester.ensureVisible(find.text('Reminder time'));
    await tester.tap(find.text('Reminder time'));
    await tester.pumpAndSettle();
    expect(find.byType(TimePickerDialog), findsOneWidget);
    fake.onTap?.call();
    await flush(tester);
    expect(find.byType(TimePickerDialog), findsNothing);
    expect(find.text('ord 0'), findsOneWidget);
    expect(find.byKey(const ValueKey('flippable-word-card')), findsOneWidget);
  });
}

Future<void> flush(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 8)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}
