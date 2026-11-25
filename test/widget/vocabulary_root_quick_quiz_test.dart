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

  VocabularyItem target() => QFlowCorpus.vocabulary.firstWhere(
    (VocabularyItem item) => item.id == 'vocab-3',
  );

  Future<void> openRootQuick(WidgetTester tester) async {
    final Finder rootAction = find.byKey(
      ValueKey<String>('vocab-root-search-${target().id}'),
    );
    await tester.scrollUntilVisible(
      rootAction,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(rootAction);
    await tester.pumpAndSettle();
    await tester.tap(rootAction);
    await tester.pumpAndSettle();
    // Filter akar memendekkan daftar; kembali ke atas agar kartu aksi dibangun.
    await tester.drag(find.byType(ListView), const Offset(0, 2000));
    await tester.pumpAndSettle();

    final Finder quick = find.byKey(
      const ValueKey<String>('vocab-root-quick-start'),
    );
    await tester.scrollUntilVisible(
      quick,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(quick);
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Kuis cepat rumpun akar ${VocabularyItem.normalizeRoot(target().root)}',
      ),
      findsOneWidget,
    );
    await tester.tap(quick);
    await tester.pumpAndSettle();
  }

  String firstPrompt(WidgetTester tester) {
    return tester
        .widget<Text>(find.byKey(const ValueKey<String>('quiz-prompt')))
        .data!;
  }

  testWidgets('root family action starts a deterministic capped quiz', (
    WidgetTester tester,
  ) async {
    final String root = VocabularyItem.normalizeRoot(target().root);
    final int familySize = QFlowCorpus.vocabulary
        .where(
          (VocabularyItem item) =>
              item.hasRoot && VocabularyItem.normalizeRoot(item.root) == root,
        )
        .length;
    final int expectedTotal = familySize < 8 ? familySize : 8;
    await pumpFlow(tester);
    await openRootQuick(tester);

    expect(find.textContaining('Soal 1 / $expectedTotal'), findsOneWidget);
    final String prompt = firstPrompt(tester);
    final VocabularyItem questionTarget = QFlowCorpus.vocabulary.firstWhere(
      (VocabularyItem item) => item.arabic == prompt,
    );
    expect(VocabularyItem.normalizeRoot(questionTarget.root), root);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await pumpFlow(tester);
    await openRootQuick(tester);
    expect(firstPrompt(tester), prompt);
  });
}
