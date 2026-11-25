import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/vocabulary_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';

void main() {
  Future<void> revealAndTap(WidgetTester tester, Finder target) async {
    if (target.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        target,
        260,
        scrollable: find.byType(Scrollable).last,
      );
    }
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  List<StudyWeakItem> weakItems(int count) {
    return QFlowCorpus.vocabulary
        .take(count)
        .map(
          (VocabularyItem item) => StudyWeakItem(
            contentKey: item.id,
            kind: 'vocabulary',
            title: item.word,
            lastReviewedAt: DateTime(2026, 11, 25),
          ),
        )
        .toList(growable: false);
  }

  Future<void> pumpFlow(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: VocabularyStudyFlow(
            settings: const SettingsModel(),
            repository: null,
            weakItems: weakItems(10),
            onBack: () {},
            onProgressChanged: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  String promptText(WidgetTester tester) {
    return tester
        .widget<Text>(find.byKey(const ValueKey<String>('quiz-prompt')))
        .data!;
  }

  testWidgets('weak-word action starts a capped deterministic quiz', (
    WidgetTester tester,
  ) async {
    await pumpFlow(tester);

    final Finder action = find.byKey(const ValueKey<String>('quiz-start-weak'));
    await tester.scrollUntilVisible(
      action,
      260,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Latih 8 kata lemah'), findsOneWidget);
    await revealAndTap(tester, action);
    expect(find.textContaining('Soal 1 / 8'), findsOneWidget);
    final String firstPrompt = promptText(tester);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await pumpFlow(tester);
    await tester.scrollUntilVisible(
      action,
      260,
      scrollable: find.byType(Scrollable).last,
    );
    await revealAndTap(tester, action);
    expect(find.textContaining('Soal 1 / 8'), findsOneWidget);
    expect(promptText(tester), firstPrompt);
  });
}
