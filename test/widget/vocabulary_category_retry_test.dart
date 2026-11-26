import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/vocabulary_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';

void main() {
  Future<void> pumpFlow(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: VocabularyStudyFlow(
            settings: const SettingsModel(),
            repository: null,
            onBack: () {},
            onProgressChanged: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> revealAndTap(WidgetTester tester, Finder target) async {
    if (target.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        target,
        260,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> startQuiz(WidgetTester tester) async {
    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-direction-meaning')),
    );
    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-start')),
    );
  }

  VocabularyItem currentTarget(WidgetTester tester) {
    final Text prompt = tester.widget<Text>(
      find.byKey(const ValueKey<String>('quiz-prompt')),
    );
    return QFlowCorpus.vocabulary.firstWhere(
      (VocabularyItem item) => item.word == prompt.data,
    );
  }

  testWidgets('each category recap row starts a focused deterministic retry', (
    WidgetTester tester,
  ) async {
    await pumpFlow(tester);
    await startQuiz(tester);

    final List<String> categories = <String>[];
    for (int i = 1; i <= 8; i++) {
      final VocabularyItem item = currentTarget(tester);
      if (!categories.contains(item.category)) {
        categories.add(item.category);
      }
      await revealAndTap(
        tester,
        find.byKey(ValueKey<String>('quiz-option-${item.id}')),
      );
      await revealAndTap(
        tester,
        find.byKey(const ValueKey<String>('quiz-next')),
      );
    }

    final String category = categories.first;
    final Finder retry = find.byKey(
      ValueKey<String>('vocab-category-retry-$category'),
    );
    await tester.scrollUntilVisible(
      retry,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(retry, findsOneWidget);
    expect(
      find.descendant(
        of: retry,
        matching: find.text('Ulangi kategori $category'),
      ),
      findsOneWidget,
    );

    await revealAndTap(tester, retry);

    final int categorySize = QFlowCorpus.vocabulary
        .where((VocabularyItem item) => item.category == category)
        .length;
    final int expectedTotal = categorySize > 8 ? 8 : categorySize;
    final Text progress = tester.widget<Text>(find.textContaining('Soal 1 / '));
    expect(progress.data, contains('Soal 1 / $expectedTotal'));
    expect(currentTarget(tester).category, category);
  });
}
