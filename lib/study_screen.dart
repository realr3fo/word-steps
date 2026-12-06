import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'deck.dart';
import 'study_store.dart';

class StudyPage extends StatelessWidget {
  const StudyPage({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
  );
}

class TodayScreen extends StatelessWidget {
  const TodayScreen({
    required this.day,
    required this.busy,
    required this.onStart,
    required this.onHistory,
    required this.onReview,
    required this.onBlitz,
    required this.onLearned,
    required this.level,
    required this.onBrowse,
    this.language = StudyLanguage.swedish,
    this.onAlphabet,
    super.key,
  });

  final StudyDay day;
  final bool busy;
  final VoidCallback onStart;
  final VoidCallback onHistory;
  final VoidCallback onReview;
  final VoidCallback onBlitz;
  final VoidCallback onLearned;
  final StudyLevel level;
  final VoidCallback onBrowse;
  final StudyLanguage language;
  final VoidCallback? onAlphabet;

  @override
  Widget build(BuildContext context) {
    final date = DateTime.parse(day.date);
    final formattedDate = MaterialLocalizations.of(
      context,
    ).formatFullDate(date);
    final wordCount = '${day.count} new ${day.count == 1 ? 'word' : 'words'}';
    final isSwedish = language == StudyLanguage.swedish;
    final advancedSwedish = isSwedish && level == StudyLevel.advanced;
    return StudyPage(
      children: [
        Text(
          'Today',
          style: Theme.of(context).textTheme.displaySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '$formattedDate · ${isSwedish ? level.label : language.label}',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const SizedBox(height: 26),
        _StudyPanel(
          children: [
            Icon(
              day.complete
                  ? Icons.check_circle_outline
                  : Icons.auto_stories_outlined,
              size: 32,
              color: Theme.of(context).colorScheme.primary,
              semanticLabel: null,
            ),
            const SizedBox(height: 20),
            Text(
              day.count == 0
                  ? 'You’ve seen every word'
                  : day.complete
                  ? 'You’re done for today'
                  : wordCount,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              day.count == 0
                  ? 'You’ve finished the starter deck.'
                  : day.complete
                  ? 'You finished all ${day.count} ${day.count == 1 ? 'word' : 'words'} in today’s session.'
                  : advancedSwedish
                  ? 'Practise formal Swedish for reading and writing.'
                  : 'Practise ${language.label} words for everyday situations.',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            if (day.count > 0) ...[
              const SizedBox(height: 22),
              _Progress(day: day),
            ],
          ],
        ),
        if (!day.complete) ...[
          const SizedBox(height: 22),
          FilledButton(
            onPressed: busy ? null : onStart,
            child: Text(day.started ? 'Continue studying' : 'Start studying'),
          ),
        ],
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: [
            TextButton.icon(
              onPressed: busy ? null : onBlitz,
              icon: const Icon(Icons.bolt_outlined),
              label: const Text('Blitz mode'),
            ),
            TextButton.icon(
              onPressed: busy ? null : onReview,
              icon: const Icon(Icons.refresh),
              label: const Text('Review words'),
            ),
            TextButton.icon(
              onPressed: busy ? null : onHistory,
              icon: const Icon(Icons.history),
              label: const Text('Lesson history'),
            ),
            TextButton.icon(
              onPressed: busy ? null : onLearned,
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Learned words'),
            ),
            if (onAlphabet != null)
              TextButton.icon(
                onPressed: busy ? null : onAlphabet,
                icon: const Icon(Icons.abc),
                label: const Text('Alphabet practice'),
              ),
          ],
        ),
        if (advancedSwedish)
          TextButton(
            onPressed: busy ? null : onBrowse,
            child: const Text('Browse exam vocabulary'),
          ),
      ],
    );
  }
}

class LessonHistoryScreen extends StatelessWidget {
  const LessonHistoryScreen({
    required this.today,
    required this.lessons,
    super.key,
  });

  final DateTime today;
  final Future<Map<String, List<CardEntry>>> lessons;

  @override
  Widget build(BuildContext context) {
    final todayKey = localDayKey(today);
    final yesterdayKey = localDayKey(
      DateTime(today.year, today.month, today.day - 1),
    );
    final localizations = MaterialLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Lesson history')),
      body: SafeArea(
        top: false,
        child: FutureBuilder(
          future: lessons,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const StudyPage(
                children: [
                  Text('Could not load lesson history. Go back and try again.'),
                ],
              );
            }
            final history = snapshot.data;
            if (history == null) {
              return const Center(child: CircularProgressIndicator());
            }
            if (history.isEmpty) {
              return const StudyPage(
                children: [Text('Words you see in a lesson will appear here.')],
              );
            }
            return StudyPage(
              children: [
                for (final MapEntry(key: date, value: cards) in history.entries)
                  ExpansionTile(
                    key: PageStorageKey(date),
                    title: Text(
                      date == todayKey
                          ? 'Today'
                          : date == yesterdayKey
                          ? 'Yesterday'
                          : localizations.formatFullDate(DateTime.parse(date)),
                    ),
                    subtitle: Text(
                      '${cards.length} ${cards.length == 1 ? 'word' : 'words'}',
                    ),
                    children: [
                      for (final card in cards) StudyWordTile(card: card),
                    ],
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class StudyWordTile extends StatelessWidget {
  const StudyWordTile({required this.card, super.key});

  final CardEntry card;

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(card.wordWithArticle),
    subtitle: Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(card.gloss),
          const SizedBox(height: 4),
          Text(card.example),
          if (card.note case final note?) ...[
            const SizedBox(height: 4),
            Text(note),
          ],
        ],
      ),
    ),
  );
}

class FlashcardScreen extends StatelessWidget {
  const FlashcardScreen({
    required this.day,
    required this.card,
    required this.flipped,
    required this.busy,
    required this.onFlip,
    required this.onAnswer,
    super.key,
  });

  final StudyDay day;
  final CardEntry card;
  final bool flipped;
  final bool busy;
  final VoidCallback onFlip;
  final ValueChanged<AnswerOutcome> onAnswer;

  @override
  Widget build(BuildContext context) {
    final typography = Theme.of(context).textTheme;
    return StudyPage(
      children: [
        Text(
          'Word ${day.answered + 1} of ${day.count}',
          style: typography.titleMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 12),
        _Progress(day: day, highlightCurrent: true),
        const SizedBox(height: 24),
        WordPanel(
          key: ValueKey(card.id),
          card: card,
          flipped: flipped,
          onFlip: busy ? null : onFlip,
        ),
        const SizedBox(height: 20),
        if (flipped) ...[
          FilledButton(
            onPressed: busy
                ? null
                : () => onAnswer(AnswerOutcome.stillLearning),
            child: const Text('Still learning'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: busy ? null : () => onAnswer(AnswerOutcome.alreadyKnew),
            child: const Text('Already knew it'),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: busy ? null : () => onAnswer(AnswerOutcome.skip),
            child: const Text('Skip'),
          ),
        ],
      ],
    );
  }
}

class WordPanel extends StatelessWidget {
  const WordPanel({
    required this.card,
    required this.flipped,
    required this.onFlip,
    super.key,
  });

  final CardEntry card;
  final bool flipped;
  final VoidCallback? onFlip;

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 320);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: const ValueKey('flippable-word-card'),
        borderRadius: BorderRadius.circular(26),
        onTap: onFlip,
        child: AnimatedSize(
          duration: duration,
          curve: Curves.easeInOut,
          alignment: Alignment.topCenter,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: flipped ? math.pi : 0.0),
            duration: duration,
            curve: Curves.easeInOutCubic,
            builder: (context, angle, child) {
              final back = angle >= math.pi / 2;
              return Transform(
                alignment: Alignment.center,
                transformHitTests: false,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0015)
                  ..rotateY(back ? angle - math.pi : angle),
                child: _face(context, back),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _face(BuildContext context, bool back) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final typography = theme.textTheme;
    return Container(
      alignment: back ? Alignment.centerLeft : Alignment.center,
      constraints: const BoxConstraints(minHeight: 264),
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        color: colors.surfaceContainerHigh,
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: back
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        children: [
          Text(
            card.language.label,
            style: typography.labelLarge?.copyWith(color: colors.primary),
          ),
          const SizedBox(height: 8),
          Text(
            back ? card.wordWithArticle : card.word,
            style: typography.displaySmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
            textAlign: back ? TextAlign.start : TextAlign.center,
          ),
          if (back) ...[
            const SizedBox(height: 10),
            Divider(color: colors.outlineVariant),
            const SizedBox(height: 8),
            Text(
              'English',
              style: typography.labelLarge?.copyWith(color: colors.primary),
            ),
            const SizedBox(height: 3),
            Text(card.gloss, style: typography.titleLarge),
            const SizedBox(height: 12),
            Text(
              card.example,
              style: typography.bodyLarge?.copyWith(height: 1.4),
            ),
            if (card.note case final note?) ...[
              const SizedBox(height: 8),
              Text(note, style: typography.bodyMedium),
            ],
          ],
          const SizedBox(height: 18),
          Text(
            back
                ? 'Tap to see the ${card.language.label} side'
                : 'Tap to reveal',
            style: typography.labelMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _StudyPanel extends StatelessWidget {
  const _StudyPanel({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      borderRadius: BorderRadius.circular(26),
    ),
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    ),
  );
}

class _Progress extends StatelessWidget {
  const _Progress({required this.day, this.highlightCurrent = false});

  final StudyDay day;
  final bool highlightCurrent;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${day.answered} of ${day.count} completed',
    child: Row(
      children: [
        for (var index = 0; index < day.count; index++)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: index + 1 == day.count ? 0 : 6),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: index < day.answered
                      ? Theme.of(context).colorScheme.primary
                      : index == day.answered && highlightCurrent
                      ? Theme.of(context).colorScheme.tertiary
                      : Theme.of(context).colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const SizedBox(height: 5),
              ),
            ),
          ),
      ],
    ),
  );
}
