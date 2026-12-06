import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:svenska_dagligen/alphabet_screen.dart';

void main() {
  testWidgets(
    'a correct letter match persists and updates the progress count',
    (tester) async {
      final recorded = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AlphabetScreen(
              knownLetters: const {'Б'},
              wordsUnlocked: false,
              recordLetter: (letter) async => recorded.add(letter),
              onReady: () {},
            ),
          ),
        ),
      );

      expect(find.text('1 of 33 letters matched'), findsOneWidget);
      await tester.tap(find.text('Familiar shapes and sounds'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Try a match'));
      await tester.pumpAndSettle();

      final correct = find.byKey(const ValueKey('match-А'));
      final wrong = find.byWidgetPredicate(
        (widget) =>
            widget is OutlinedButton && widget.key != const ValueKey('match-А'),
      );
      await tester.tap(wrong.first);
      await tester.pumpAndSettle();
      expect(find.text('Next letter'), findsNothing);
      expect(recorded, isEmpty);

      await tester.tap(correct);
      await tester.pumpAndSettle();
      expect(find.text('Next letter'), findsOneWidget);
      expect(recorded, ['А']);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('2 of 33 letters matched'), findsOneWidget);
    },
  );

  testWidgets('word practice can be opened from the locked alphabet screen', (
    tester,
  ) async {
    var opened = false;

    Widget screen({required bool wordsUnlocked}) => MaterialApp(
      home: Scaffold(
        body: AlphabetScreen(
          knownLetters: const {},
          wordsUnlocked: wordsUnlocked,
          recordLetter: (_) async {},
          onReady: () => opened = true,
        ),
      ),
    );

    final ready = find.text('I’m ready for words');
    await tester.pumpWidget(screen(wordsUnlocked: false));
    await tester.ensureVisible(ready);
    await tester.tap(ready);
    expect(opened, isTrue);

    await tester.pumpWidget(screen(wordsUnlocked: true));
    expect(ready, findsNothing);
  });
}
