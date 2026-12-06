import 'dart:async';

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'alphabet_screen.dart';
import 'blitz_screen.dart';
import 'deck.dart';
import 'reminders.dart';
import 'review_screen.dart';
import 'settings_screen.dart';
import 'study_screen.dart';
import 'study_store.dart';
import 'study_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final store = await StudyStore.open(await loadDeck());
    runApp(
      SvenskaApp(
        store: store,
        reminders: ReminderCoordinator(store, DeviceReminderNotifications()),
        loadVersion: _installedVersion,
      ),
    );
  } catch (error, stack) {
    debugPrint('Could not open study data: $error\n$stack');
    runApp(
      const MaterialApp(
        title: 'Word Steps',
        home: Scaffold(
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Could not open study data. Close and reopen the app to try again.',
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<String> _installedVersion() async {
  final info = await PackageInfo.fromPlatform();
  return '${info.version} (build ${info.buildNumber})';
}

class SvenskaApp extends StatefulWidget {
  const SvenskaApp({
    required this.store,
    required this.reminders,
    this.clock = DateTime.now,
    this.loadVersion,
    this.openLanguage,
    super.key,
  });

  final StudyStore store;
  final ReminderCoordinator reminders;
  final DateTime Function() clock;
  final Future<String> Function()? loadVersion;
  final Future<StudyStore> Function(StudyLanguage)? openLanguage;

  @override
  State<SvenskaApp> createState() => _SvenskaAppState();
}

class _SvenskaAppState extends State<SvenskaApp> {
  Future<void> _selectAppearance(StudyAppearance appearance) async {
    await widget.store.selectAppearance(appearance);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Word Steps',
    debugShowCheckedModeBanner: false,
    theme: studyTheme(Brightness.light),
    darkTheme: studyTheme(Brightness.dark),
    themeMode: ThemeMode.values.byName(widget.store.appearance.name),
    home: _Home(
      store: widget.store,
      reminders: widget.reminders,
      clock: widget.clock,
      loadVersion: widget.loadVersion,
      openLanguage: widget.openLanguage,
      onAppearanceChanged: _selectAppearance,
    ),
  );
}

class _Home extends StatefulWidget {
  const _Home({
    required this.store,
    required this.reminders,
    required this.clock,
    required this.loadVersion,
    required this.openLanguage,
    required this.onAppearanceChanged,
  });

  final StudyStore store;
  final ReminderCoordinator reminders;
  final DateTime Function() clock;
  final Future<String> Function()? loadVersion;
  final Future<StudyStore> Function(StudyLanguage)? openLanguage;
  final Future<void> Function(StudyAppearance) onAppearanceChanged;

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> with WidgetsBindingObserver {
  StudyDay? _day;
  StudyLanguage _language = StudyLanguage.swedish;
  final _languageStores = <StudyLanguage, StudyStore>{};
  Set<String> _knownLetters = {};
  bool _wordsUnlocked = false;

  StudyStore get _studyStore => _languageStores[_language] ?? widget.store;

  bool get _alphabetLocked =>
      _language == StudyLanguage.ukrainian && !_wordsUnlocked;

  ReminderSettings _settings = const ReminderSettings();
  Timer? _midnight;
  bool _busy = false;
  bool _showSettings = false;
  bool _studying = false;
  bool _flipped = false;
  bool _refreshPending = false;
  bool _reminderOpenPending = false;
  bool _notificationReady = false;
  bool _permissionAllowed = false;
  bool _reminderError = false;
  String? _version;
  String? _studyError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_run(_launch));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _requestRefresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _midnight?.cancel();
    super.dispose();
  }

  Future<void> _launch() async {
    var fromReminder = false;
    try {
      fromReminder = await widget.reminders.notifications.initialize(
        _openFromReminder,
      );
      _notificationReady = true;
    } catch (error, stack) {
      _reportReminderError(error, stack);
    }
    final savedLanguage = await widget.store.readPreference('study_language');
    final language = StudyLanguage.values.firstWhere(
      (language) => language.code == savedLanguage,
      orElse: () => StudyLanguage.swedish,
    );
    await _useLanguage(language, save: false);
    _settings = await widget.store.loadSettings();
    final showUpdate = await _readVersion();
    fromReminder = fromReminder || _reminderOpenPending;
    _reminderOpenPending = false;
    await _refreshDay(
      openFromReminder: fromReminder,
      restoreCard: !fromReminder,
    );
    if (showUpdate && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Updated to $_version')));
    }
  }

  Future<void> _useLanguage(
    StudyLanguage language, {
    required bool save,
  }) async {
    StudyStore? store;
    if (language != StudyLanguage.swedish) {
      store = _languageStores[language];
      if (store == null) {
        final open = widget.openLanguage;
        store = open != null
            ? await open(language)
            : await StudyStore.open(
                await loadDeck(language),
                databaseName: 'study-${language.code}.sqlite',
              );
        _languageStores[language] = store;
      }
    }
    final unlocked = await store?.readPreference('alphabet_ready') == 'true';
    final letters = await store?.readPreference('known_letters') ?? '';
    if (save) {
      await widget.store.writePreference('study_language', language.code);
    }
    _language = language;
    _wordsUnlocked = unlocked;
    _knownLetters = letters.isEmpty ? {} : letters.split(',').toSet();
  }

  Future<void> _selectLanguage(StudyLanguage language) async {
    if (language == _language) return;
    await _useLanguage(language, save: true);
    if (!mounted) return;
    Navigator.of(
      context,
      rootNavigator: true,
    ).popUntil((route) => route.isFirst);
    setState(() {
      _showSettings = false;
      _studying = false;
      _flipped = false;
      _day = null;
    });
    await _refreshDay(restoreCard: true);
  }

  Future<void> _recordLetter(String letter) async {
    final updated = {..._knownLetters, letter};
    await _studyStore.writePreference('known_letters', updated.join(','));
    if (mounted) setState(() => _knownLetters = updated);
  }

  Future<void> _unlockWords() async {
    if (!_alphabetLocked) return;
    await _studyStore.writePreference('alphabet_ready', 'true');
    if (!mounted) return;
    setState(() => _wordsUnlocked = true);
    await _refreshDay();
  }

  AlphabetScreen _alphabetScreen() => AlphabetScreen(
    knownLetters: _knownLetters,
    wordsUnlocked: _wordsUnlocked,
    recordLetter: _recordLetter,
    onReady: () => unawaited(_run(_unlockWords)),
  );

  void _showAlphabet() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Alphabet practice')),
          body: SafeArea(top: false, child: _alphabetScreen()),
        ),
      ),
    );
  }

  Future<bool> _readVersion() async {
    final load = widget.loadVersion;
    if (load == null) return false;
    try {
      final version = await load();
      _version = version;
      return await widget.store.registerOpenedVersion(version);
    } catch (error) {
      debugPrint('Could not read the app version: $error');
      return false;
    }
  }

  void _openFromReminder() {
    _reminderOpenPending = true;
    _requestRefresh();
  }

  void _requestRefresh() {
    _refreshPending = true;
    if (!_busy && mounted) unawaited(_run(_processRefresh));
  }

  Future<void> _processRefresh() async {
    final open = _reminderOpenPending;
    _reminderOpenPending = false;
    _refreshPending = false;
    await _refreshDay(openFromReminder: open);
  }

  Future<void> _refreshDay({
    bool openFromReminder = false,
    bool restoreCard = false,
  }) async {
    final now = widget.clock();
    if (_alphabetLocked) {
      if (!mounted) return;
      if (openFromReminder) {
        Navigator.of(
          context,
          rootNavigator: true,
        ).popUntil((route) => route.isFirst);
      }
      setState(() {
        if (openFromReminder) _showSettings = false;
        _studying = false;
        _flipped = false;
        _day = null;
      });
      _armMidnight();
      unawaited(_syncReminders());
      return;
    }
    var next = await _studyStore.loadToday(
      now,
      openFirstCard: _language == StudyLanguage.indonesian && restoreCard,
    );
    final current = next.current;
    if (openFromReminder && current != null) {
      next = await _studyStore.openFront(now, current.id);
    }
    if (!mounted) return;
    if (localDayKey(widget.clock()) != next.date) {
      _requestRefresh();
      return;
    }

    if (openFromReminder) {
      Navigator.of(
        context,
        rootNavigator: true,
      ).popUntil((route) => route.isFirst);
    }
    setState(() {
      if (_day?.date != next.date) {
        _studying = false;
        _flipped = false;
      }
      if (openFromReminder) {
        _showSettings = false;
        _studying = next.currentExposed;
        _flipped = false;
      } else if (restoreCard) {
        _studying = next.currentExposed;
      }
      _day = next;
    });
    _armMidnight();
    unawaited(_syncReminders());
  }

  void _armMidnight() {
    _midnight?.cancel();
    final now = widget.clock();
    final next = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(next.difference(now), _requestRefresh);
  }

  Future<void> _start() async {
    final now = widget.clock();
    final current = _day?.current;
    if (current == null || localDayKey(now) != _day?.date) {
      await _refreshDay();
      return;
    }
    final next = await _studyStore.openFront(now, current.id);
    if (!mounted) return;
    if (localDayKey(widget.clock()) != next.date) {
      await _refreshDay();
      return;
    }
    setState(() {
      _day = next;
      _studying = next.currentExposed;
      _flipped = false;
    });
    unawaited(_syncReminders());
  }

  void _flip() {
    if (_busy) return;
    if (localDayKey(widget.clock()) != _day?.date) {
      _requestRefresh();
      return;
    }
    setState(() => _flipped = !_flipped);
  }

  Future<void> _answer(String cardId, AnswerOutcome choice) async {
    final now = widget.clock();
    if (!_flipped ||
        _day?.current?.id != cardId ||
        localDayKey(now) != _day?.date) {
      await _refreshDay();
      return;
    }

    var next = await _studyStore.answer(now, cardId, choice);
    if (localDayKey(widget.clock()) != next.date) {
      await _refreshDay();
      return;
    }
    final current = next.current;
    if (current != null) {
      next = await _studyStore.openFront(now, current.id);
    }
    if (!mounted) return;
    if (localDayKey(widget.clock()) != next.date) {
      await _refreshDay();
      return;
    }
    setState(() {
      _day = next;
      _studying = next.currentExposed;
      _flipped = false;
    });
    unawaited(_syncReminders());
  }

  Future<void> _saveSettings(ReminderSettings settings) async {
    await widget.store.saveSettings(settings);
    if (!mounted) return;
    final newlyEnabled = settings.enabled && !_settings.enabled;
    setState(() => _settings = settings);
    if (newlyEnabled && _notificationReady) {
      try {
        await widget.reminders.notifications.requestPermission();
      } catch (error, stack) {
        _reportReminderError(error, stack);
        return;
      }
    }
    unawaited(_syncReminders());
  }

  Future<void> _syncReminders() async {
    if (!_notificationReady) return;
    try {
      final alphabetOnly = _alphabetLocked;
      final allowed = await widget.reminders.reconcile(
        widget.clock(),
        studyStore: _studyStore,
        alphabetOnly: alphabetOnly,
        copy: alphabetOnly
            ? 'Practise the Ukrainian alphabet today'
            : '5 new ${_language.label} words for today',
      );
      if (!mounted) return;
      setState(() {
        _permissionAllowed = allowed;
        _reminderError = false;
      });
    } catch (error, stack) {
      _reportReminderError(error, stack);
    }
  }

  void _reportReminderError(Object error, StackTrace stack) {
    debugPrint('Could not update reminders: $error\n$stack');
    if (mounted) setState(() => _reminderError = true);
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy || !mounted) return;
    setState(() {
      _busy = true;
      _studyError = null;
    });
    try {
      await action();
    } catch (error, stack) {
      debugPrint('Could not update study data: $error\n$stack');
      if (mounted) {
        setState(
          () => _studyError = 'Could not load your progress. Try again.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        if (_refreshPending) unawaited(_run(_processRefresh));
      }
    }
  }

  void _showToday() {
    setState(() {
      _showSettings = false;
      _studying = false;
      _flipped = false;
    });
    if (localDayKey(widget.clock()) != _day?.date) _requestRefresh();
  }

  void _showHistory() {
    final today = widget.clock();
    final lessons = _studyStore.loadLessonHistory();
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => LessonHistoryScreen(today: today, lessons: lessons),
      ),
    );
  }

  Future<void> _selectLevel(StudyLevel level) async {
    await _studyStore.selectLevel(level);
    if (!mounted) return;
    _showToday();
    await _refreshDay();
  }

  void _showReview() {
    final store = _studyStore;
    final due = store.dueReviews(widget.clock());
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ReviewScreen(
          due: due,
          onRate: (id, remembered) =>
              store.recordReview(widget.clock(), id, remembered: remembered),
        ),
      ),
    );
  }

  void _browseAdvanced() {
    final deck = _studyStore.activeDeck;
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => AdvancedDeckScreen(cards: deck)),
    );
  }

  void _showBlitz() {
    final deck = _studyStore.activeDeck;
    Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => BlitzScreen(cards: deck)));
  }

  void _showLearned() {
    final words = _studyStore.learnedWords();
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => LearnedWordsScreen(words: words)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final day = _day;
    final card = day?.current;
    final showCard = _studying && card != null && !_showSettings;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 66,
        title: _showSettings
            ? const Text('Settings')
            : const Text('Word Steps'),
        titleTextStyle: Theme.of(context).textTheme.titleLarge?.copyWith(
          color: Theme.of(context).colorScheme.onSurface,
          fontWeight: FontWeight.w700,
        ),
        leadingWidth: 96,
        automaticallyImplyLeading: false,
        leading: _showSettings || showCard
            ? TextButton(
                onPressed: _busy ? null : _showToday,
                child: const Text('Today'),
              )
            : null,
        actions: [
          if (!_showSettings && !showCard)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: TextButton.icon(
                onPressed: _busy
                    ? null
                    : () => setState(() => _showSettings = true),
                icon: const Icon(Icons.settings_outlined, size: 19),
                label: const Text('Settings'),
              ),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: _studyError != null
            ? StudyPage(
                children: [
                  Text(_studyError!),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () =>
                        unawaited(_run(day == null ? _launch : _refreshDay)),
                    child: const Text('Try again'),
                  ),
                ],
              )
            : _showSettings
            ? SettingsScreen(
                settings: _settings,
                language: _language,
                onLanguageChanged: (language) =>
                    unawaited(_run(() => _selectLanguage(language))),
                busy: _busy,
                permissionAllowed: _permissionAllowed,
                reminderError: _reminderError,
                onChanged: (value) =>
                    unawaited(_run(() => _saveSettings(value))),
                level: _studyStore.level,
                version: _version,
                appearance: widget.store.appearance,
                onAppearanceChanged: (appearance) => unawaited(
                  _run(() => widget.onAppearanceChanged(appearance)),
                ),
                onLevelChanged: (level) =>
                    unawaited(_run(() => _selectLevel(level))),
              )
            : _alphabetLocked
            ? _alphabetScreen()
            : day == null
            ? const Center(child: CircularProgressIndicator())
            : showCard
            ? FlashcardScreen(
                day: day,
                card: card,
                flipped: _flipped,
                busy: _busy,
                onFlip: _flip,
                onAnswer: (outcome) =>
                    unawaited(_run(() => _answer(card.id, outcome))),
              )
            : TodayScreen(
                day: day,
                language: _language,
                onAlphabet: _language == StudyLanguage.ukrainian
                    ? _showAlphabet
                    : null,
                busy: _busy,
                onStart: () => unawaited(_run(_start)),
                onHistory: _showHistory,
                onReview: _showReview,
                onBlitz: _showBlitz,
                onLearned: _showLearned,
                level: _studyStore.level,
                onBrowse: _browseAdvanced,
              ),
      ),
    );
  }
}
