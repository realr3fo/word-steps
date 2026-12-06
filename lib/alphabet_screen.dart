import 'package:flutter/material.dart';

import 'study_screen.dart';

typedef Letter = ({String upper, String lower, String hint});

const alphabet = <Letter>[
  (upper: 'А', lower: 'а', hint: '“a” as in father.'),
  (upper: 'Б', lower: 'б', hint: '“b” as in book.'),
  (
    upper: 'В',
    lower: 'в',
    hint: 'Usually “v” as in van. The capital looks like English B.',
  ),
  (
    upper: 'Г',
    lower: 'г',
    hint: 'A voiced “h”. Try saying h while your vocal cords vibrate.',
  ),
  (
    upper: 'Ґ',
    lower: 'ґ',
    hint: 'A hard “g” as in go. Look for the small hook.',
  ),
  (upper: 'Д', lower: 'д', hint: '“d” as in day.'),
  (upper: 'Е', lower: 'е', hint: '“e” as in bed.'),
  (
    upper: 'Є',
    lower: 'є',
    hint:
        '“ye” as in yes at the start of a word. After a consonant it usually softens it and adds an “e” sound.',
  ),
  (upper: 'Ж', lower: 'ж', hint: '“zh”, like the middle sound in vision.'),
  (upper: 'З', lower: 'з', hint: '“z” as in zoo.'),
  (
    upper: 'И',
    lower: 'и',
    hint:
        'Close to the short “i” in bit, with the tongue slightly farther back.',
  ),
  (upper: 'І', lower: 'і', hint: '“ee” as in see, but short.'),
  (upper: 'Ї', lower: 'ї', hint: '“yee” as in yeast. Look for the two dots.'),
  (
    upper: 'Й',
    lower: 'й',
    hint: '“y” as in yes. Look for the curved mark on top.',
  ),
  (upper: 'К', lower: 'к', hint: '“k” as in kite.'),
  (upper: 'Л', lower: 'л', hint: '“l” as in lamp.'),
  (upper: 'М', lower: 'м', hint: '“m” as in map.'),
  (
    upper: 'Н',
    lower: 'н',
    hint: '“n” as in night. The capital looks like English H.',
  ),
  (
    upper: 'О',
    lower: 'о',
    hint: 'A pure “o”, like the start of the vowel in go.',
  ),
  (upper: 'П', lower: 'п', hint: '“p” as in pen.'),
  (
    upper: 'Р',
    lower: 'р',
    hint: 'A tapped or rolled “r”. The capital looks like English P.',
  ),
  (upper: 'С', lower: 'с', hint: '“s” as in sun. It looks like English C.'),
  (upper: 'Т', lower: 'т', hint: '“t” as in top.'),
  (
    upper: 'У',
    lower: 'у',
    hint: '“oo” as in food, but short. The lowercase looks like English y.',
  ),
  (upper: 'Ф', lower: 'ф', hint: '“f” as in fish.'),
  (
    upper: 'Х',
    lower: 'х',
    hint: '“kh”, like the ch in Scottish loch. It looks like English X.',
  ),
  (upper: 'Ц', lower: 'ц', hint: '“ts”, like the end of cats.'),
  (upper: 'Ч', lower: 'ч', hint: '“ch” as in chop.'),
  (upper: 'Ш', lower: 'ш', hint: '“sh” as in ship.'),
  (
    upper: 'Щ',
    lower: 'щ',
    hint: '“shch”, like the sounds across fresh cheese.',
  ),
  (
    upper: 'Ь',
    lower: 'ь',
    hint:
        'Soft sign. It has no sound of its own. In кінь (horse), ь makes the preceding н soft.',
  ),
  (
    upper: 'Ю',
    lower: 'ю',
    hint:
        '“yoo” as in you at the start of a word. After a consonant it usually softens it and adds an “oo” sound.',
  ),
  (
    upper: 'Я',
    lower: 'я',
    hint:
        '“ya” as in yard at the start of a word. After a consonant it usually softens it and adds an “a” sound.',
  ),
];

const alphabetGroups = [
  (name: 'Familiar shapes and sounds', letters: 'АЕІКМОТ'),
  (name: 'English lookalikes', letters: 'ВНРСУХ'),
  (name: 'Dotted and marked letters', letters: 'ГҐИЇЙ'),
  (name: 'More consonants', letters: 'БДЗЛПФ'),
  (name: 'Hushing sounds and pairs', letters: 'ЖЦЧШЩ'),
  (name: 'Y sounds and the soft sign', letters: 'ЄЬЮЯ'),
];

class AlphabetScreen extends StatefulWidget {
  const AlphabetScreen({
    required this.knownLetters,
    required this.wordsUnlocked,
    required this.recordLetter,
    required this.onReady,
    super.key,
  });

  final Set<String> knownLetters;
  final bool wordsUnlocked;
  final Future<void> Function(String) recordLetter;
  final VoidCallback onReady;

  @override
  State<AlphabetScreen> createState() => _AlphabetScreenState();
}

class _AlphabetScreenState extends State<AlphabetScreen> {
  final _matchedHere = <String>{};

  Future<void> _openPractice(String name, List<Letter> letters) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => _LetterPractice(
          title: name,
          letters: letters,
          recordLetter: (letter) async {
            await widget.recordLetter(letter);
            if (mounted) setState(() => _matchedHere.add(letter));
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final known = {...widget.knownLetters, ..._matchedHere};
    return StudyPage(
      children: [
        Text(
          'Alphabet practice',
          style: theme.textTheme.displaySmall?.copyWith(
            color: theme.colorScheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '${known.length} of ${alphabet.length} letters matched',
          style: theme.textTheme.bodyLarge,
        ),
        const SizedBox(height: 10),
        LinearProgressIndicator(
          value: known.length / alphabet.length,
          semanticsLabel: 'Letters matched',
        ),
        const SizedBox(height: 18),
        for (final group in alphabetGroups)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              group.letters.split('').every(known.contains)
                  ? Icons.check_circle_outline
                  : Icons.translate,
            ),
            title: Text(group.name),
            subtitle: Text(group.letters.split('').join('  ')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _openPractice(
              group.name,
              alphabet
                  .where((letter) => group.letters.contains(letter.upper))
                  .toList(),
            ),
          ),
        const Divider(height: 28),
        OutlinedButton.icon(
          onPressed: () => _openPractice(
            'English lookalikes',
            ['В', 'Н', 'Р', 'С', 'У', 'Х', 'Б', 'П', 'И', 'І']
                .map(
                  (upper) =>
                      alphabet.firstWhere((letter) => letter.upper == upper),
                )
                .toList(),
          ),
          icon: const Icon(Icons.refresh),
          label: const Text('Extra lookalike practice'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push<void>(
            MaterialPageRoute(builder: (_) => const _AlphabetChart()),
          ),
          icon: const Icon(Icons.list_alt_outlined),
          label: const Text('Alphabet chart'),
        ),
        if (!widget.wordsUnlocked) ...[
          const SizedBox(height: 22),
          FilledButton(
            onPressed: widget.onReady,
            child: const Text('I’m ready for words'),
          ),
        ],
      ],
    );
  }
}

class _AlphabetChart extends StatelessWidget {
  const _AlphabetChart();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Alphabet chart')),
    body: SafeArea(
      top: false,
      child: StudyPage(
        children: [
          for (final letter in alphabet)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${letter.upper} ${letter.lower}'),
              subtitle: Text(letter.hint),
            ),
        ],
      ),
    ),
  );
}

class _LetterPractice extends StatefulWidget {
  const _LetterPractice({
    required this.title,
    required this.letters,
    required this.recordLetter,
  });

  final String title;
  final List<Letter> letters;
  final Future<void> Function(String) recordLetter;

  @override
  State<_LetterPractice> createState() => _LetterPracticeState();
}

class _LetterPracticeState extends State<_LetterPractice> {
  int _index = 0;
  bool _quiz = false;
  bool _correct = false;
  bool _saving = false;
  String? _feedback;
  List<Letter> _choices = [];

  void _startQuiz() {
    final letter = widget.letters[_index];
    final others = widget.letters.where((choice) => choice != letter).toList()
      ..shuffle();
    setState(() {
      _quiz = true;
      _choices = [letter, ...others.take(2)]..shuffle();
    });
  }

  Future<void> _answer(Letter choice) async {
    if (_saving || _correct) return;
    final letter = widget.letters[_index];
    if (choice != letter) {
      setState(() => _feedback = 'Try again.');
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.recordLetter(letter.upper);
      if (!mounted) return;
      setState(() {
        _correct = true;
        _feedback =
            'Correct. ${letter.upper} and ${letter.lower} are the same letter.';
      });
    } catch (error) {
      debugPrint('Could not save alphabet progress: $error');
      if (mounted) {
        setState(() => _feedback = 'Could not save your answer. Try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _next() {
    setState(() {
      _index++;
      _quiz = false;
      _correct = false;
      _feedback = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final done = _index == widget.letters.length;
    final letter = done ? null : widget.letters[_index];
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        top: false,
        child: StudyPage(
          children: [
            if (letter == null) ...[
              Text('Group complete', style: theme.textTheme.headlineMedium),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => setState(() => _index = 0),
                child: const Text('Practise again'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Back to alphabet'),
              ),
            ] else ...[
              Text('Letter ${_index + 1} of ${widget.letters.length}'),
              const SizedBox(height: 14),
              Card(
                margin: EdgeInsets.zero,
                color: theme.colorScheme.surfaceContainerHigh,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      if (_quiz)
                        const Text('Choose the matching lowercase letter.'),
                      Text(
                        _quiz
                            ? letter.upper
                            : '${letter.upper} ${letter.lower}',
                        style: theme.textTheme.displayLarge,
                      ),
                      if (!_quiz)
                        Text(letter.hint, style: theme.textTheme.bodyLarge),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              if (!_quiz)
                FilledButton(
                  onPressed: _startQuiz,
                  child: const Text('Try a match'),
                )
              else ...[
                for (final choice in _choices)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: OutlinedButton(
                      key: ValueKey('match-${choice.upper}'),
                      onPressed: _saving || _correct
                          ? null
                          : () => _answer(choice),
                      child: Text(
                        choice.lower,
                        style: theme.textTheme.headlineSmall,
                      ),
                    ),
                  ),
                if (_feedback case final feedback?)
                  Semantics(liveRegion: true, child: Text(feedback)),
                if (_correct) ...[
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _next,
                    child: Text(
                      _index + 1 == widget.letters.length
                          ? 'Finish group'
                          : 'Next letter',
                    ),
                  ),
                ],
              ],
            ],
          ],
        ),
      ),
    );
  }
}
