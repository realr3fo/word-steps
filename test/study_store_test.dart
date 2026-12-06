import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:svenska_dagligen/deck.dart';
import 'package:svenska_dagligen/study_store.dart';

List<CardEntry> sampleDeck(int count) => List.generate(
  count,
  (i) => CardEntry(
    id: 'card-$i',
    word: 'ord $i',
    gloss: 'word $i',
    example: 'Ett exempel.',
    partOfSpeech: 'verb',
  ),
);

void main() {
  sqfliteFfiInit();
  final monday = DateTime(2026, 11, 30);
  late Directory temp;
  late StudyStore store;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('svenska-test-');
    store = await StudyStore.open(
      sampleDeck(7),
      factory: databaseFactoryFfi,
      path: '${temp.path}/study.sqlite',
    );
  });

  tearDown(() async {
    await store.close();
    await temp.delete(recursive: true);
  });

  test('Indonesian exposes its first card only on interactive entry', () async {
    final path = '${temp.path}/indonesian.sqlite';
    final indonesian = await StudyStore.open(
      sampleDeck(7),
      factory: databaseFactoryFfi,
      path: path,
    );
    addTearDown(indonesian.close);
    await indonesian.loadToday(monday);
    expect(await indonesian.unseenCount(), 7);
    expect(
      (await indonesian.loadToday(monday, openFirstCard: true)).currentExposed,
      isTrue,
    );
    expect(await indonesian.unseenCount(), 6);
    final later = DateTime(2026, 12, 3);
    expect(
      (await indonesian.loadToday(later, openFirstCard: true)).currentExposed,
      isFalse,
    );
    expect(await indonesian.unseenCount(), 6);
    expect(await store.unseenCount(), 7);
  });

  test(
    'opening a front exposes it once and persists it across relaunch',
    () async {
      expect((await store.loadToday(monday)).count, 5);
      expect(await store.unseenCount(), 7);
      await Future.wait([
        store.openFront(monday, 'card-0'),
        store.openFront(monday, 'card-0'),
      ]);
      expect(await store.unseenCount(), 6);
      await store.close();
      store = await StudyStore.open(
        sampleDeck(7),
        factory: databaseFactoryFfi,
        path: '${temp.path}/study.sqlite',
      );
      final today = await store.loadToday(monday);
      expect(today.current?.id, 'card-0');
      expect(today.currentExposed, isTrue);
      await Future.wait([
        store.answer(monday, 'card-0', AnswerOutcome.stillLearning),
        store.answer(monday, 'card-0', AnswerOutcome.skip),
      ]);
      final advanced = await store.loadToday(monday);
      expect(advanced.answered, 1);
      expect(advanced.current?.id, 'card-1');
      expect(advanced.currentExposed, isFalse);
      expect(
        await store.recordedOutcome(monday, 'card-0'),
        AnswerOutcome.stillLearning,
      );
    },
  );

  test(
    'a deck update replaces unopened slots and keeps seen history',
    () async {
      final tuesday = DateTime(2026, 12, 1);
      await store.loadToday(monday);
      await store.openFront(monday, 'card-0');
      await store.answer(monday, 'card-0', AnswerOutcome.stillLearning);
      await store.loadToday(tuesday);
      await store.openFront(tuesday, 'card-1');
      await store.close();

      store = await StudyStore.open(
        [
          for (final card in sampleDeck(7))
            CardEntry.fromJson({
              'id': card.id,
              'word': card.word,
              'gloss': card.gloss,
              'example': card.example,
              'partOfSpeech': card.partOfSpeech,
              'availableForStudy': false,
            }),
          for (var index = 0; index < 5; index++)
            CardEntry(
              id: 'easy-$index',
              word: 'lätt $index',
              gloss: 'easy $index',
              example: 'Det är lätt.',
              partOfSpeech: 'adjective',
            ),
        ],
        factory: databaseFactoryFfi,
        path: '${temp.path}/study.sqlite',
      );

      final updated = await store.loadToday(tuesday);
      expect(updated.cards.map((card) => card.id), [
        'card-1',
        'easy-0',
        'easy-1',
        'easy-2',
        'easy-3',
      ]);
      expect(updated.currentExposed, isTrue);
      expect(await store.unseenCount(), 5);
      expect(
        (await store.loadLessonHistory())['2026-11-30']?.single.id,
        'card-0',
      );
      expect(
        await store.recordedOutcome(monday, 'card-0'),
        AnswerOutcome.stillLearning,
      );
      final followingDay = await store.loadToday(DateTime(2026, 12, 2));
      expect(followingDay.cards.first.id, 'easy-0');
    },
  );

  test(
    'levels keep independent daily sessions and remember the choice',
    () async {
      await store.close();
      final deck = [
        ...sampleDeck(7),
        const CardEntry(
          id: 'advanced-1',
          word: 'belägga',
          gloss: 'to substantiate',
          example: 'Hon belägger påståendet.',
          partOfSpeech: 'verb',
          level: StudyLevel.advanced,
        ),
      ];
      Future<StudyStore> reopen() => StudyStore.open(
        deck,
        factory: databaseFactoryFfi,
        path: '${temp.path}/study.sqlite',
      );
      store = await reopen();
      await store.loadToday(monday);
      await store.openFront(monday, 'card-0');
      await store.answer(monday, 'card-0', AnswerOutcome.alreadyKnew);
      await store.selectLevel(StudyLevel.advanced);
      final advanced = await store.loadToday(monday);
      expect(advanced.current?.id, 'advanced-1');
      expect(advanced.answered, 0);
      expect(await store.loadLessonHistory(), isEmpty);
      await store.close();
      store = await reopen();
      expect(store.level, StudyLevel.advanced);
      await store.selectLevel(StudyLevel.beginner);
      expect((await store.loadToday(monday)).current?.id, 'card-1');
      expect(
        (await store.loadLessonHistory()).values.single.single.id,
        'card-0',
      );
    },
  );

  test(
    'optional review uses 1, 3 and 7 days without spending new cards',
    () async {
      DateTime day(int offset) => DateTime(2026, 11, 30 + offset);
      await store.loadToday(monday);
      await store.openFront(monday, 'card-0');
      await store.answer(monday, 'card-0', AnswerOutcome.stillLearning);
      expect(await store.dueReviews(day(0)), isEmpty);
      expect((await store.dueReviews(day(1))).single.id, 'card-0');
      await store.recordReview(day(1), 'card-0', remembered: true);
      expect(await store.dueReviews(day(3)), isEmpty);
      expect((await store.dueReviews(day(4))).single.id, 'card-0');
      await store.recordReview(day(4), 'card-0', remembered: true);
      expect(await store.dueReviews(day(10)), isEmpty);
      expect((await store.dueReviews(day(11))).single.id, 'card-0');
      await store.recordReview(day(11), 'card-0', remembered: false);
      expect((await store.dueReviews(day(12))).single.id, 'card-0');
      expect(await store.unseenCount(), 6);
    },
  );

  test(
    'upgrade keeps version-one history and queues Still learning cards',
    () async {
      await store.loadToday(monday);
      await store.openFront(monday, 'card-0');
      await store.answer(monday, 'card-0', AnswerOutcome.stillLearning);
      await store.close();

      final path = '${temp.path}/study.sqlite';
      final legacy = await databaseFactoryFfi.openDatabase(path);
      await legacy.execute('DROP TABLE reviews');
      await legacy.execute('DROP TABLE preferences');
      await legacy.setVersion(1);
      await legacy.close();

      store = await StudyStore.open(
        sampleDeck(7),
        factory: databaseFactoryFfi,
        path: path,
      );
      expect(store.level, StudyLevel.beginner);
      expect(
        (await store.loadLessonHistory()).values.single.single.id,
        'card-0',
      );
      expect(
        (await store.dueReviews(DateTime(2026, 12, 1))).single.id,
        'card-0',
      );
      expect((await store.loadToday(monday)).current?.id, 'card-1');
    },
  );

  test('each review visit offers at most three due cards', () async {
    await store.loadToday(monday);
    for (var index = 0; index < 4; index++) {
      await store.openFront(monday, 'card-$index');
      await store.answer(monday, 'card-$index', AnswerOutcome.stillLearning);
    }
    final tuesday = DateTime(2026, 12, 1);
    expect((await store.dueReviews(tuesday)).map((card) => card.id), [
      'card-0',
      'card-1',
      'card-2',
    ]);
    await store.recordReview(tuesday, 'card-0', remembered: true);
    expect((await store.dueReviews(tuesday)).map((card) => card.id), [
      'card-1',
      'card-2',
      'card-3',
    ]);
  });

  test('only an existing installation gets a notice for a new build', () async {
    expect(await store.registerOpenedVersion('1.2.0 (build 5)'), isFalse);
    await store.loadToday(monday);
    expect(await store.registerOpenedVersion('1.2.0 (build 5)'), isFalse);
    await store.close();
    store = await StudyStore.open(
      sampleDeck(7),
      factory: databaseFactoryFfi,
      path: '${temp.path}/study.sqlite',
    );
    expect(await store.registerOpenedVersion('1.2.0 (build 6)'), isTrue);
    expect(await store.registerOpenedVersion('1.2.0 (build 6)'), isFalse);
  });

  test(
    'learned words distinguishes completed reviews from already known words',
    () async {
      DateTime day(int offset) => DateTime(2026, 11, 30 + offset);
      await store.loadToday(monday);
      await store.openFront(monday, 'card-0');
      await store.answer(monday, 'card-0', AnswerOutcome.stillLearning);
      await store.openFront(monday, 'card-1');
      await store.answer(monday, 'card-1', AnswerOutcome.alreadyKnew);
      expect((await store.learnedWords()).learned, isEmpty);
      for (final offset in [1, 4, 11]) {
        await store.recordReview(day(offset), 'card-0', remembered: true);
      }
      final words = await store.learnedWords();
      expect(words.learned.single.id, 'card-0');
      expect(words.alreadyKnew.single.id, 'card-1');
      expect(await store.dueReviews(day(99)), isEmpty);
    },
  );

  test('unreached cards return to the pool after a gap', () async {
    await store.loadToday(monday);
    await store.openFront(monday, 'card-0');
    final later = DateTime(2026, 12, 4);
    final today = await store.loadToday(later);
    expect(today.current?.id, 'card-1');
    expect(today.count, 5);
    expect(await store.unseenCount(), 6);

    for (var i = 1; i <= 5; i++) {
      await store.openFront(later, 'card-$i');
      await store.answer(later, 'card-$i', AnswerOutcome.alreadyKnew);
    }
    expect((await store.loadToday(later)).complete, isTrue);
    final nextDay = DateTime(2026, 12, 5);
    expect((await store.loadToday(nextDay)).count, 1);
    await store.openFront(nextDay, 'card-6');
    await store.answer(nextDay, 'card-6', AnswerOutcome.skip);
    expect((await store.loadToday(nextDay)).complete, isTrue);
    expect((await store.loadToday(DateTime(2026, 12, 6))).count, 0);
    expect((await store.loadToday(later)).complete, isTrue);
  });

  test(
    'reminder preferences default to 08:00 and persist across relaunch',
    () async {
      final defaults = await store.loadSettings();
      expect(defaults.enabled, isFalse);
      expect(defaults.hour, 8);
      expect(defaults.minute, 0);
      await store.saveSettings(
        const ReminderSettings(enabled: true, hour: 21, minute: 5),
      );
      await store.close();
      store = await StudyStore.open(
        sampleDeck(7),
        factory: databaseFactoryFfi,
        path: '${temp.path}/study.sqlite',
      );
      final saved = await store.loadSettings();
      expect(saved.enabled, isTrue);
      expect(saved.hour, 21);
      expect(saved.minute, 5);
    },
  );
}
