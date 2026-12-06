import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/usecases/vocabulary_deck_filter.dart';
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
      final DateTime scrollableDeadline = DateTime.now().add(
        const Duration(seconds: 15),
      );
      while (find.byType(Scrollable).evaluate().isEmpty &&
          DateTime.now().isBefore(scrollableDeadline)) {
        await wait(tester, 100);
      }
      expect(find.byType(Scrollable), findsWidgets);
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
    // Dua pasangan korpus berbagi teks Arab yang sama; baca item aktif dari
    // opsi yang ditandai benar agar id tidak tertukar dengan duplikat.
    final Finder correct = find.byWidgetPredicate(
      (Widget widget) =>
          widget.runtimeType.toString() == '_QuizOptionButton' &&
          (widget as dynamic).isTarget == true,
    );
    expect(correct, findsWidgets);
    return (tester.widget(correct.first) as dynamic).item as VocabularyItem;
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

  Finder wrongOption() {
    return find.byWidgetPredicate((Widget widget) {
      if (widget.runtimeType.toString() != '_QuizOptionButton') {
        return false;
      }
      return (widget as dynamic).isTarget == false;
    }).first;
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

  testWidgets('root quick retry starts from the real session recap', (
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
      find.byKey(const ValueKey<String>('quiz-mode-root')),
    );
    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-start')),
    );
    await wait(tester, 300);

    final List<String> rootOrder = <String>[];
    final Map<String, int> totalByRoot = <String, int>{};
    for (int i = 1; i <= 8; i++) {
      await revealAndTap(tester, wrongOption());
      final String feedback = tester
          .widget<Text>(find.textContaining('Belum tepat — akar: '))
          .data!;
      const String prefix = 'Belum tepat — akar: ';
      final String root = VocabularyItem.normalizeRoot(
        feedback.substring(prefix.length),
      );
      if (!rootOrder.contains(root)) {
        rootOrder.add(root);
      }
      totalByRoot.update(root, (int value) => value + 1, ifAbsent: () => 1);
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
    for (final String root in rootOrder) {
      final Finder answers = find.byKey(
        ValueKey<String>('vocab-root-recap-answers-$root'),
      );
      expect(answers, findsOneWidget);
      expect(
        tester.widget<Text>(answers).data,
        '0 benar · ${totalByRoot[root]} salah',
      );
    }

    final String targetRoot = rootOrder.first;
    final Finder retry = find.byKey(
      ValueKey<String>('vocab-root-retry-$targetRoot'),
    );
    await tester.scrollUntilVisible(
      retry,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await revealAndTap(tester, retry);
    await wait(tester, 300);

    final Text progress = tester.widget<Text>(find.textContaining('Soal 1 / '));
    expect(progress.data, contains('Soal 1 / '));
    await revealAndTap(tester, wrongOption());
    final String feedback = tester
        .widget<Text>(find.textContaining('Belum tepat — akar: '))
        .data!;
    const String prefix = 'Belum tepat — akar: ';
    expect(
      VocabularyItem.normalizeRoot(feedback.substring(prefix.length)),
      targetRoot,
      reason: 'aksi ulang cepat harus fokus pada akar baris tersebut',
    );
    await wait(tester, 450);
    final List<Map<String, Object?>> rows = await realAsync(
      tester,
      () => db.query(
        'study_sessions',
        where: 'kind = ?',
        whereArgs: <Object?>['vocabulary'],
      ),
    );
    expect(rows, hasLength(9));
    expect(
      rows.every((Map<String, Object?> row) => row['kind'] == 'vocabulary'),
      isTrue,
    );

    await realAsync(tester, db.close);
  });

  testWidgets('root recap opens the exact-family deck from the real session', (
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
      find.byKey(const ValueKey<String>('quiz-mode-root')),
    );
    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-start')),
    );
    await wait(tester, 300);

    final List<String> rootOrder = <String>[];
    for (int i = 1; i <= 8; i++) {
      await revealAndTap(tester, wrongOption());
      final String feedback = tester
          .widget<Text>(find.textContaining('Belum tepat — akar: '))
          .data!;
      const String prefix = 'Belum tepat — akar: ';
      final String root = VocabularyItem.normalizeRoot(
        feedback.substring(prefix.length),
      );
      if (!rootOrder.contains(root)) {
        rootOrder.add(root);
      }
      await wait(tester, 450);
      await revealAndTap(
        tester,
        find.byKey(const ValueKey<String>('quiz-next')),
      );
      await wait(tester, 300);
    }

    expect(find.text('Hasil latihan'), findsOneWidget);
    final String targetRoot = rootOrder.first;
    final int familyCount = VocabularyDeckFilter.forRoot(targetRoot)
        .apply(QFlowCorpus.vocabulary)
        .length;
    final Finder viewDeck = find.byKey(
      ValueKey<String>('vocab-root-view-deck-$targetRoot'),
    );
    await tester.scrollUntilVisible(
      viewDeck,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(viewDeck, findsOneWidget);
    await revealAndTap(tester, viewDeck);
    await wait(tester, 500);

    expect(find.text('Hasil latihan'), findsNothing);
    expect(find.text('KOSAKATA QURAN'), findsOneWidget);
    expect(find.text('$familyCount kata cocok'), findsOneWidget);
    final TextField search = tester.widget<TextField>(
      find.byKey(const ValueKey<String>('vocab-search-field')),
    );
    expect(search.controller?.text, targetRoot);
    expect(
      find.text('$familyCount kata seakar akar $targetRoot.'),
      findsOneWidget,
    );

    await realAsync(tester, db.close);
  });
}
