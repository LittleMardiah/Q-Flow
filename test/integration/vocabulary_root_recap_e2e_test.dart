import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: hasil kuis Vocabulary nyata menampilkan rekap benar/total per akar.
void main() {
  Future<void> wait(WidgetTester tester, int milliseconds) async {
    await tester.runAsync(
      () => Future<void>.delayed(Duration(milliseconds: milliseconds)),
    );
    await tester.pump();
  }

  Future<void> revealAndTap(WidgetTester tester, Finder target) async {
    if (target.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        target,
        240,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await tester.pump();
  }

  VocabularyItem promptItem(WidgetTester tester) {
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

  testWidgets('quiz result shows per-root recap from the real session', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(body: StudyScreen(db: db)),
      ),
      dwell: const Duration(milliseconds: 900),
    );
    await wait(tester, 500);
    await tester.tap(find.text('Vocabulary'));
    await wait(tester, 500);

    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-start')),
    );
    await wait(tester, 300);

    final Map<String, int> correctByRoot = <String, int>{};
    final Map<String, int> totalByRoot = <String, int>{};
    for (int i = 1; i <= 8; i++) {
      final VocabularyItem item = promptItem(tester);
      final String? root = item.hasRoot
          ? VocabularyItem.normalizeRoot(item.root)
          : null;
      if (root != null) {
        totalByRoot.update(root, (int value) => value + 1, ifAbsent: () => 1);
      }
      await revealAndTap(tester, firstOption());
      final bool correct = find.textContaining('Benar —').evaluate().isNotEmpty;
      if (correct && root != null) {
        correctByRoot.update(root, (int value) => value + 1, ifAbsent: () => 1);
      }
      await wait(tester, 450);
      await revealAndTap(
        tester,
        find.byKey(const ValueKey<String>('quiz-next')),
      );
      await wait(tester, 300);
    }

    final Finder recap = find.byKey(
      const ValueKey<String>('vocab-root-recap-card'),
    );
    await tester.scrollUntilVisible(
      recap,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(recap, findsOneWidget);
    expect(find.text('Rekap per akar kata'), findsOneWidget);
    for (final MapEntry<String, int> entry in totalByRoot.entries) {
      final int correct = correctByRoot[entry.key] ?? 0;
      expect(
        find.byKey(ValueKey<String>('vocab-root-recap-${entry.key}')),
        findsOneWidget,
        reason: 'akar ${entry.key} harus tampil pada rekap E2E',
      );
      expect(
        find.text('${entry.key} · $correct/${entry.value} benar'),
        findsOneWidget,
        reason: 'rekap ${entry.key} harus memakai benar/total sesi nyata',
      );
    }

    await realAsync(tester, db.close);
  });
}
