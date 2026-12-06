import 'package:flutter/material.dart';

import 'deck.dart';
import 'study_screen.dart';

class BlitzScreen extends StatefulWidget {
  const BlitzScreen({required this.cards, super.key});

  final List<CardEntry> cards;

  @override
  State<BlitzScreen> createState() => _BlitzScreenState();
}

class _BlitzScreenState extends State<BlitzScreen> {
  int _index = 0;
  bool _flipped = false;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Blitz mode')),
    body: SafeArea(
      top: false,
      child: widget.cards.isEmpty
          ? const StudyPage(
              children: [Text('No cards available at this level.')],
            )
          : _buildCard(context),
    ),
  );

  Widget _buildCard(BuildContext context) {
    final card = widget.cards[_index];
    final lastCard = _index == widget.cards.length - 1;
    return StudyPage(
      children: [
        Text(
          'Word ${_index + 1} of ${widget.cards.length}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 16),
        WordPanel(
          key: ValueKey(card.id),
          card: card,
          flipped: _flipped,
          onFlip: () => setState(() => _flipped = !_flipped),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: () => setState(() {
            _index = lastCard ? 0 : _index + 1;
            _flipped = false;
          }),
          child: Text(lastCard ? 'Start another pass' : 'Next card'),
        ),
      ],
    );
  }
}
