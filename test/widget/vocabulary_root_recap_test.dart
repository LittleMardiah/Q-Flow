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

  VocabularyItem currentTarget(WidgetTester tester) {
    final Text prompt = tester.widget<Text>(
      find.byKey(const ValueKey<String>('quiz-prompt')),
    );
    return QFlowCorpus.vocabulary.firstWhere(
      (VocabularyItem item) => item.arabic == prompt.data,
    );
  }

  Finder firstOption() {
    return find
        .byWidgetPredicate(
          (Widget widget) =>
              widget is OutlinedButton &&
              widget.key is ValueKey<String> &&
              (widget.key! as ValueKey<String>).value.startsWith(
                'quiz-option-',
              ),
        )
        .first;
  }

  testWidgets('results show correct/total per normalized root family', (
    WidgetTester tester,
  ) async {
    await pumpFlow(tester);
    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-start')),
    );

    final Map<String, int> correctByRoot = <String, int>{};
    final Map<String, int> totalByRoot = <String, int>{};
    for (int i = 1; i <= 8; i++) {
      final VocabularyItem item = currentTarget(tester);
      if (item.hasRoot) {
        final String root = VocabularyItem.normalizeRoot(item.root);
        totalByRoot.update(root, (int value) => value + 1, ifAbsent: () => 1);
      }
      await revealAndTap(tester, firstOption());
      final bool correct = find.textContaining('Benar —').evaluate().isNotEmpty;
      if (correct && item.hasRoot) {
        final String root = VocabularyItem.normalizeRoot(item.root);
        correctByRoot.update(root, (int value) => value + 1, ifAbsent: () => 1);
      }
      await revealAndTap(
        tester,
        find.byKey(const ValueKey<String>('quiz-next')),
      );
    }

    expect(find.text('Hasil latihan'), findsOneWidget);
    final Finder recap = find.byKey(
      const ValueKey<String>('vocab-root-recap-card'),
    );
    await tester.scrollUntilVisible(
      recap,
      260,
      scrollable: find.byType(Scrollable).first,
    );
    expect(recap, findsOneWidget);
    expect(find.text('Rekap per akar kata'), findsOneWidget);
    for (final MapEntry<String, int> entry in totalByRoot.entries) {
      final int correct = correctByRoot[entry.key] ?? 0;
      expect(
        find.byKey(ValueKey<String>('vocab-root-recap-${entry.key}')),
        findsOneWidget,
        reason: 'akar ${entry.key} harus tampil pada rekap',
      );
      expect(
        find.text('${entry.key} · $correct/${entry.value} benar'),
        findsOneWidget,
        reason: 'rekap ${entry.key} harus memakai benar/total sesi nyata',
      );
    }
  });
}
