import 'package:flutter/material.dart';

import 'deck.dart';
import 'study_screen.dart';
import 'study_store.dart';

class ReviewScreen extends StatefulWidget {
  const ReviewScreen({required this.due, required this.onRate, super.key});

  final Future<List<CardEntry>> due;
  final Future<void> Function(String id, bool remembered) onRate;

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  int _index = 0;
  bool _flipped = false;
  bool _saving = false;
  bool _failed = false;

  Future<void> _rate(CardEntry card, bool remembered) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await widget.onRate(card.id, remembered);
      if (!mounted) return;
      setState(() {
        _index++;
        _flipped = false;
      });
    } catch (error) {
      debugPrint('Could not save review: $error');
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Review words')),
    body: SafeArea(
      top: false,
      child: FutureBuilder<List<CardEntry>>(
        future: widget.due,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const StudyPage(
              children: [
                Text('Could not load reviews. Go back and try again.'),
              ],
            );
          }
          final cards = snapshot.data;
          if (cards == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (_index == cards.length) {
            return StudyPage(
              children: [
                Text(
                  cards.isEmpty
                      ? 'No words are due for review.'
                      : 'Review complete.',
                ),
              ],
            );
          }
          final card = cards[_index];
          return StudyPage(
            children: [
              Text('Word ${_index + 1} of ${cards.length}'),
              const SizedBox(height: 16),
              WordPanel(
                key: ValueKey(card.id),
                card: card,
                flipped: _flipped,
                onFlip: _saving
                    ? null
                    : () => setState(() => _flipped = !_flipped),
              ),
              const SizedBox(height: 16),
              if (_failed) const Text('Could not save your answer. Try again.'),
              if (_flipped) ...[
                FilledButton(
                  onPressed: _saving ? null : () => _rate(card, true),
                  child: const Text('Remembered'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: _saving ? null : () => _rate(card, false),
                  child: const Text('Try again tomorrow'),
                ),
              ],
            ],
          );
        },
      ),
    ),
  );
}

class AdvancedDeckScreen extends StatelessWidget {
  const AdvancedDeckScreen({required this.cards, super.key});

  final List<CardEntry> cards;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Exam vocabulary')),
    body: SafeArea(
      top: false,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        itemCount: cards.length,
        separatorBuilder: (context, index) => const Divider(height: 1),
        itemBuilder: (context, index) => StudyWordTile(card: cards[index]),
      ),
    ),
  );
}

class LearnedWordsScreen extends StatelessWidget {
  const LearnedWordsScreen({required this.words, super.key});

  final Future<LearnedWords> words;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Learned words')),
    body: SafeArea(
      top: false,
      child: FutureBuilder<LearnedWords>(
        future: words,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const StudyPage(
              children: [
                Text('Could not load learned words. Go back and try again.'),
              ],
            );
          }
          final result = snapshot.data;
          if (result == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final style = Theme.of(context).textTheme.titleMedium;
          return StudyPage(
            children: [
              Text(
                'Learned in review (${result.learned.length})',
                style: style,
              ),
              if (result.learned.isEmpty)
                const Text(
                  'Finish the spaced reviews for a word to see it here.',
                ),
              for (final card in result.learned) StudyWordTile(card: card),
              const SizedBox(height: 24),
              Text('Already knew (${result.alreadyKnew.length})', style: style),
              for (final card in result.alreadyKnew) StudyWordTile(card: card),
            ],
          );
        },
      ),
    ),
  );
}
