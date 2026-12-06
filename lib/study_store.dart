import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'deck.dart';

const dailyLimit = 5;

String localDayKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

enum AnswerOutcome { alreadyKnew, stillLearning, skip }

enum StudyAppearance {
  system('System'),
  light('Light'),
  dark('Dark');

  const StudyAppearance(this.label);

  final String label;
}

const reviewLimit = 3;
const _reviewIntervals = [1, 3, 7];

typedef LearnedWords = ({List<CardEntry> learned, List<CardEntry> alreadyKnew});

String _daysAfter(DateTime date, int days) =>
    localDayKey(DateTime(date.year, date.month, date.day + days));

class StudyDay {
  const StudyDay({
    required this.date,
    required this.cards,
    required this.answered,
    required this.currentExposed,
  });

  final String date;
  final List<CardEntry> cards;
  final int answered;
  final bool currentExposed;

  int get count => cards.length;
  bool get complete => answered == count;
  bool get started => answered > 0 || currentExposed;
  CardEntry? get current => complete ? null : cards[answered];
}

class ReminderSettings {
  const ReminderSettings({
    this.enabled = false,
    this.hour = 8,
    this.minute = 0,
  });

  final bool enabled;
  final int hour;
  final int minute;
}

class StudyStore {
  StudyStore._(this._db, List<CardEntry> deck, this._level, this._appearance)
    : _deck = {for (final card in deck) card.id: card};

  final Database _db;
  final Map<String, CardEntry> _deck;
  StudyLevel _level;
  StudyAppearance _appearance;

  StudyLevel get level => _level;
  StudyAppearance get appearance => _appearance;

  List<CardEntry> get activeDeck => _newCards({}, _level).toList();

  String _lessonKey(DateTime date) => _level == StudyLevel.beginner
      ? localDayKey(date)
      : 'advanced/${localDayKey(date)}';

  Future<void> selectLevel(StudyLevel level) async {
    await _db.insert('preferences', {
      'key': 'level',
      'value': level.name,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    _level = level;
  }

  Future<void> selectAppearance(StudyAppearance appearance) async {
    await _db.insert('preferences', {
      'key': 'appearance',
      'value': appearance.name,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    _appearance = appearance;
  }

  Future<bool> registerOpenedVersion(String version) => _db.transaction((
    txn,
  ) async {
    final previous = await txn.query(
      'preferences',
      where: "key = 'app_version'",
    );
    if (previous.isNotEmpty && previous.single['value'] == version) {
      return false;
    }
    final hasPreviousVersion =
        previous.isNotEmpty ||
        (await txn.query('study_days', columns: ['day'], limit: 1)).isNotEmpty;
    await txn.insert('preferences', {
      'key': 'app_version',
      'value': version,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    return hasPreviousVersion;
  });

  Future<String?> readPreference(String key) async {
    final rows = await _db.query(
      'preferences',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [key],
    );
    return rows.isEmpty ? null : rows.single['value'] as String;
  }

  Future<void> writePreference(String key, String value) async {
    await _db.insert('preferences', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<StudyStore> open(
    List<CardEntry> deck, {
    DatabaseFactory? factory,
    String? path,
    String databaseName = 'study.sqlite',
  }) async {
    final dbFactory = factory ?? databaseFactory;
    final db = await dbFactory.openDatabase(
      path ?? p.join(await dbFactory.getDatabasesPath(), databaseName),
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: (db, _) async {
          await db.execute('CREATE TABLE study_days (day TEXT PRIMARY KEY)');
          await db.execute('''
            CREATE TABLE study_slots (
              day TEXT NOT NULL,
              slot INTEGER NOT NULL,
              card_id TEXT NOT NULL,
              outcome TEXT,
              PRIMARY KEY (day, slot),
              UNIQUE (day, card_id)
            )
          ''');
          await db.execute('''
            CREATE TABLE exposures (
              card_id TEXT PRIMARY KEY,
              day TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE reminder_settings (
              id INTEGER PRIMARY KEY,
              enabled INTEGER NOT NULL,
              hour INTEGER NOT NULL,
              minute INTEGER NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE scheduled_reminders (
              id INTEGER PRIMARY KEY,
              epoch_ms INTEGER NOT NULL
            )
          ''');
          await _createReviewTables(db);
        },
        onUpgrade: (db, oldVersion, _) async {
          if (oldVersion < 2) {
            await _createReviewTables(db);
            await db.execute('''
              INSERT INTO reviews (card_id, step, due_day)
              SELECT card_id, 0, date(day, '+1 day')
              FROM study_slots
              WHERE outcome = 'stillLearning'
            ''');
          }
        },
      ),
    );
    final preferences = {
      for (final row in await db.query('preferences')) row['key']: row['value'],
    };
    final level = preferences['level'] == 'advanced'
        ? StudyLevel.advanced
        : StudyLevel.beginner;
    final appearance = StudyAppearance.values.firstWhere(
      (mode) => mode.name == preferences['appearance'],
      orElse: () => StudyAppearance.system,
    );
    return StudyStore._(db, deck, level, appearance);
  }

  static Future<void> _createReviewTables(Database db) async {
    await db.execute(
      'CREATE TABLE preferences (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
    );
    await db.execute('''
      CREATE TABLE reviews (
        card_id TEXT PRIMARY KEY,
        step INTEGER NOT NULL,
        due_day TEXT NOT NULL
      )
    ''');
  }

  Future<void> close() => _db.close();

  Future<StudyDay> loadToday(DateTime date, {bool openFirstCard = false}) =>
      _db.transaction((txn) async {
        final day = _lessonKey(date);
        await _reserveDay(txn, day, _level);
        final today = await _loadDay(txn, day);
        final current = today.current;
        if (openFirstCard &&
            current != null &&
            (await txn.query(
              'exposures',
              columns: ['card_id'],
              limit: 1,
            )).isEmpty) {
          await txn.insert('exposures', {'card_id': current.id, 'day': day});
          return _loadDay(txn, day);
        }
        return today;
      });

  Future<Map<String, List<CardEntry>>> loadLessonHistory() async {
    final level = _level;
    final rows = await _db.rawQuery('''
      SELECT exposures.day, exposures.card_id
      FROM exposures
      JOIN study_slots AS slots
        ON slots.day = exposures.day AND slots.card_id = exposures.card_id
      ORDER BY exposures.day DESC, slots.slot
    ''');
    final lessons = <String, List<CardEntry>>{};
    for (final row in rows) {
      final card = _deck[row['card_id']];
      if (card != null && card.level == level) {
        final date = (row['day'] as String).split('/').last;
        lessons.putIfAbsent(date, () => []).add(card);
      }
    }
    return lessons;
  }

  Future<StudyDay> openFront(DateTime date, String cardId) =>
      _db.transaction((txn) async {
        final day = _lessonKey(date);
        final today = await _loadDay(txn, day);
        if (today.current?.id == cardId && !today.currentExposed) {
          await txn.insert('exposures', {'card_id': cardId, 'day': day});
          return _loadDay(txn, day);
        }
        return today;
      });

  Future<StudyDay> answer(
    DateTime date,
    String cardId,
    AnswerOutcome outcome,
  ) => _db.transaction((txn) async {
    final day = _lessonKey(date);
    final today = await _loadDay(txn, day);
    if (today.current?.id == cardId && today.currentExposed) {
      await txn.update(
        'study_slots',
        {'outcome': outcome.name},
        where: 'day = ? AND card_id = ?',
        whereArgs: [day, cardId],
      );
      if (outcome == AnswerOutcome.stillLearning) {
        await txn.insert('reviews', {
          'card_id': cardId,
          'step': 0,
          'due_day': _daysAfter(date, _reviewIntervals.first),
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      return _loadDay(txn, day);
    }
    return today;
  });

  Future<AnswerOutcome?> recordedOutcome(DateTime date, String cardId) async {
    final rows = await _db.query(
      'study_slots',
      columns: ['outcome'],
      where: 'day = ? AND card_id = ?',
      whereArgs: [_lessonKey(date), cardId],
    );
    if (rows.isEmpty || rows.single['outcome'] == null) return null;
    return AnswerOutcome.values.byName(rows.single['outcome'] as String);
  }

  Future<int> unseenCount() async {
    final level = _level;
    final exposed = await _exposedIds(_db);
    return _newCards(exposed, level).length;
  }

  Future<List<CardEntry>> dueReviews(DateTime date) async {
    final level = _level;
    final rows = await _db.query(
      'reviews',
      columns: ['card_id'],
      where: 'due_day <= ? AND step < ?',
      whereArgs: [localDayKey(date), _reviewIntervals.length],
      orderBy: 'due_day, card_id',
    );
    return rows
        .map((row) => _deck[row['card_id']])
        .whereType<CardEntry>()
        .where((card) => card.level == level)
        .take(reviewLimit)
        .toList();
  }

  Future<LearnedWords> learnedWords() async {
    final level = _level;
    final rows = await _db.rawQuery(
      '''
      SELECT card_id, 'learned' AS category FROM reviews WHERE step = ?
      UNION
      SELECT card_id, 'known' AS category FROM study_slots
      WHERE outcome = 'alreadyKnew'
      ORDER BY card_id
    ''',
      [_reviewIntervals.length],
    );
    final learned = <CardEntry>[];
    final alreadyKnew = <CardEntry>[];
    for (final row in rows) {
      final card = _deck[row['card_id']];
      if (card != null && card.level == level) {
        (row['category'] == 'learned' ? learned : alreadyKnew).add(card);
      }
    }
    return (learned: learned, alreadyKnew: alreadyKnew);
  }

  Future<void> recordReview(
    DateTime date,
    String cardId, {
    required bool remembered,
  }) => _db.transaction((txn) async {
    if (_deck[cardId]?.level != _level) return;
    final rows = await txn.query(
      'reviews',
      where: 'card_id = ? AND due_day <= ? AND step < ?',
      whereArgs: [cardId, localDayKey(date), _reviewIntervals.length],
    );
    if (rows.isEmpty) return;
    final step = remembered ? (rows.single['step'] as int) + 1 : 0;
    await txn.update(
      'reviews',
      {
        'step': step,
        'due_day': step < _reviewIntervals.length
            ? _daysAfter(date, _reviewIntervals[step])
            : localDayKey(date),
      },
      where: 'card_id = ?',
      whereArgs: [cardId],
    );
  });

  Future<ReminderSettings> loadSettings() async {
    final rows = await _db.query('reminder_settings', where: 'id = 1');
    if (rows.isEmpty) return const ReminderSettings();
    final row = rows.single;
    return ReminderSettings(
      enabled: row['enabled'] == 1,
      hour: row['hour'] as int,
      minute: row['minute'] as int,
    );
  }

  Future<void> saveSettings(ReminderSettings settings) async {
    await _db.insert('reminder_settings', {
      'id': 1,
      'enabled': settings.enabled ? 1 : 0,
      'hour': settings.hour,
      'minute': settings.minute,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<Map<int, int>> reminderTimes() async => {
    for (final row in await _db.query('scheduled_reminders'))
      row['id'] as int: row['epoch_ms'] as int,
  };

  Future<Map<int, String?>> reminderCopies() async => {
    for (final row in await _db.query(
      'preferences',
      where: "key GLOB 'reminder-copy-*'",
    ))
      int.parse((row['key'] as String).substring('reminder-copy-'.length)):
          row['value'] as String,
  };

  Future<void> saveReminderTime(int id, int? epochMs, {String? copy}) =>
      _db.transaction((txn) async {
        final key = 'reminder-copy-$id';
        if (epochMs == null) {
          await txn.delete(
            'scheduled_reminders',
            where: 'id = ?',
            whereArgs: [id],
          );
        } else {
          await txn.insert('scheduled_reminders', {
            'id': id,
            'epoch_ms': epochMs,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
        if (epochMs == null || copy == null) {
          await txn.delete('preferences', where: 'key = ?', whereArgs: [key]);
        } else {
          await txn.insert('preferences', {
            'key': key,
            'value': copy,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      });

  Future<void> _reserveDay(
    Transaction txn,
    String day,
    StudyLevel level,
  ) async {
    final slots = await txn.rawQuery(
      '''
      SELECT slots.slot, slots.card_id, exposures.day AS exposed_on
      FROM study_slots AS slots
      LEFT JOIN exposures ON exposures.card_id = slots.card_id
      WHERE slots.day = ?
      ORDER BY slots.slot
    ''',
      [day],
    );
    final reserved = <String>{};
    var nextSlot = 0;
    final batch = txn.batch();
    for (final row in slots) {
      final cardId = row['card_id'] as String;
      final slot = row['slot'] as int;
      final exposedOn = row['exposed_on'];
      if (exposedOn == day ||
          (exposedOn == null && _deck[cardId]?.availableForStudy == true)) {
        reserved.add(cardId);
        nextSlot = slot + 1;
      } else {
        // A deck update can retire an unopened card. Keep every shown card.
        batch.delete(
          'study_slots',
          where: 'day = ? AND slot = ?',
          whereArgs: [day, slot],
        );
      }
    }
    if (reserved.length == dailyLimit) return;

    final unavailable = await _exposedIds(txn);
    unavailable.addAll(reserved);
    final available = _newCards(
      unavailable,
      level,
    ).take(dailyLimit - reserved.length);
    batch.insert('study_days', {
      'day': day,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
    for (final card in available) {
      batch.insert('study_slots', {
        'day': day,
        'slot': nextSlot++,
        'card_id': card.id,
      });
    }
    await batch.commit(noResult: true);
  }

  Iterable<CardEntry> _newCards(Set<String> unavailable, StudyLevel level) =>
      _deck.values.where(
        (card) =>
            card.level == level &&
            card.availableForStudy &&
            !unavailable.contains(card.id),
      );

  Future<Set<String>> _exposedIds(DatabaseExecutor db) async => {
    for (final row in await db.query('exposures', columns: ['card_id']))
      row['card_id'] as String,
  };

  Future<StudyDay> _loadDay(DatabaseExecutor db, String day) async {
    final rows = await db.rawQuery(
      '''
      SELECT slots.card_id, slots.outcome, exposures.day AS exposed_on
      FROM study_slots AS slots
      LEFT JOIN exposures ON exposures.card_id = slots.card_id
      WHERE slots.day = ? AND (exposures.day IS NULL OR exposures.day = slots.day)
      ORDER BY slots.slot
    ''',
      [day],
    );
    final cards = <CardEntry>[];
    var answered = 0;
    var currentExposed = false;
    for (final row in rows) {
      final card = _deck[row['card_id']];
      if (card == null) continue;
      cards.add(card);
      if (row['outcome'] != null) {
        answered++;
      } else if (cards.length == answered + 1) {
        currentExposed = row['exposed_on'] != null;
      }
    }
    return StudyDay(
      date: day.split('/').last,
      cards: List.unmodifiable(cards),
      answered: answered,
      currentExposed: currentExposed,
    );
  }
}
