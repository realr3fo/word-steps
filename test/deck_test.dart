import 'package:flutter_test/flutter_test.dart';
import 'package:svenska_dagligen/deck.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'preserves existing IDs and exposes two distinct study levels',
    () async {
      final deck = await loadDeck();
      final beginners = deck.where((card) => card.level == StudyLevel.beginner);
      final advanced = deck.where((card) => card.level == StudyLevel.advanced);
      expect(beginners, hasLength(170));
      expect(advanced.length, inInclusiveRange(45, 50));
      expect(advanced.every((card) => card.availableForStudy), isTrue);
      expect(deck.map((card) => card.id).toSet(), hasLength(deck.length));
      expect(
        deck.map((card) => card.word.trim().toLowerCase()).toSet(),
        hasLength(deck.length),
      );
      String id(int n) => 'sv-${n.toString().padLeft(3, '0')}';
      expect(deck.take(70).map((card) => card.id), [
        for (var n = 36; n <= 70; n++) id(n),
        for (var n = 1; n <= 35; n++) id(n),
      ]);
      expect(
        deck.where((card) => !card.availableForStudy).map((card) => card.id),
        [for (var n = 1; n <= 35; n++) id(n)],
      );
      final dailyCards = beginners.where((card) => card.availableForStudy);
      expect(dailyCards, hasLength(135));
      expect(dailyCards.take(5).map((card) => card.word), [
        'hitta',
        'vänta',
        'biljett',
        'nyckel',
        'sen',
      ]);
      for (final card in dailyCards) {
        expect(
          card.example.trim().split(RegExp(r'\s+')).length,
          lessThanOrEqualTo(8),
        );
      }
      for (final card in deck) {
        expect(card.id, matches(RegExp(r'^sv-[0-9]{3}$')));
        expect(card.word.trim(), isNotEmpty);
        expect(card.gloss.trim(), isNotEmpty);
        expect(card.example.trim(), matches(RegExp(r'^\S.+[.!?]$')));
        expect(
          card.example
              .split(RegExp(r'[.!?]'))
              .where((s) => s.trim().isNotEmpty),
          hasLength(1),
        );
        if (card.partOfSpeech == 'noun') {
          expect(card.article, anyOf('en', 'ett'));
          expect(card.wordWithArticle, startsWith('${card.article} '));
        } else {
          expect(card.article, isNull);
        }
      }
    },
  );
}
