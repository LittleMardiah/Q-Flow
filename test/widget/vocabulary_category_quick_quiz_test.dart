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

  Future<void> openQuickQuiz(WidgetTester tester) async {
    final Finder category = find.byKey(
      const ValueKey<String>('vocab-category-Ibadah'),
    );
    await tester.ensureVisible(category);
    await tester.tap(category);
    await tester.pumpAndSettle();

    final Finder action = find.byKey(
      const ValueKey<String>('vocab-category-quick-start'),
    );
    await tester.scrollUntilVisible(
      action,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(action);
    await tester.pumpAndSettle();
    expect(find.text('Kuis cepat kategori Ibadah'), findsOneWidget);
    final int count = QFlowCorpus.vocabulary
        .where((VocabularyItem item) => item.category == 'Ibadah')
        .length;
    expect(find.textContaining('$count kata kategori ini'), findsOneWidget);
    await tester.tap(action);
    await tester.pumpAndSettle();
  }

  String firstPrompt(WidgetTester tester) {
    return tester
        .widget<Text>(find.byKey(const ValueKey<String>('quiz-prompt')))
        .data!;
  }

  testWidgets('active category starts a capped deterministic quiz', (
    WidgetTester tester,
  ) async {
    await pumpFlow(tester);
    expect(
      find.byKey(const ValueKey<String>('vocab-category-quick')),
      findsNothing,
      reason: 'aksi kategori hanya tampil saat satu kategori dipilih',
    );
    await openQuickQuiz(tester);

    expect(find.textContaining('Soal 1 / 8'), findsOneWidget);
    final String prompt = firstPrompt(tester);
    final VocabularyItem target = QFlowCorpus.vocabulary.firstWhere(
      (VocabularyItem item) => item.arabic == prompt,
    );
    expect(target.category, 'Ibadah');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await pumpFlow(tester);
    await openQuickQuiz(tester);
    expect(firstPrompt(tester), prompt);
    expect(find.textContaining('Soal 1 / 8'), findsOneWidget);
  });
}
