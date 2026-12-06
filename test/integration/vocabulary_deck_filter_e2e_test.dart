import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: filter kategori + akar memakai deck nyata, tidak mengubah kartu
/// murojaah lemah, dan kuis dari hasil filter hanya memakai target kategori itu.
void main() {
  Future<void> wait(WidgetTester tester, int milliseconds) async {
    await tester.runAsync(
      () => Future<void>.delayed(Duration(milliseconds: milliseconds)),
    );
    await tester.pump();
  }

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    final DateTime deadline = DateTime.now().add(const Duration(seconds: 25));
    while (finder.evaluate().isEmpty && DateTime.now().isBefore(deadline)) {
      await wait(tester, 200);
    }
    expect(finder, findsWidgets);
  }

  Future<void> revealAndTap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await tester.pump();
  }

  testWidgets(
    'category and root filters stay safe around quiz and weak words',
    (WidgetTester tester) async {
      final Database db = await openTestDbAsync(tester);
      final StudyRepositoryImpl repository = StudyRepositoryImpl(db);
      final VocabularyItem weak = QFlowCorpus.vocabulary.first;
      await realAsync(
        tester,
        () => repository.recordSession(
          kind: 'vocabulary',
          contentKey: weak.id,
          title: weak.word,
          score: 1,
        ),
      );

      await pumpRealAsync(
        tester,
        MaterialApp(
          theme: QFlowTheme.light,
          home: Scaffold(body: StudyScreen(db: db)),
        ),
        dwell: const Duration(milliseconds: 900),
      );
      await waitFor(tester, find.text('Vocabulary'));
      await tester.tap(find.text('Vocabulary'));
      await waitFor(tester, find.text('Kosakata Bahasa Arab'));
      await wait(tester, 500);
      final Finder weakCard = find.byKey(
        const ValueKey<String>('weak-words-card'),
      );
      await tester.scrollUntilVisible(
        weakCard,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await wait(tester, 200);
      expect(weakCard, findsOneWidget);

      final Finder category = find.byKey(
        const ValueKey<String>('vocab-category-Ibadah'),
      );
      await tester.scrollUntilVisible(
        category,
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(category);
      await revealAndTap(tester, category);
      await wait(tester, 250);

      expect(find.text('22 kata cocok'), findsOneWidget);
      await tester.scrollUntilVisible(
        weakCard,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(weakCard, findsOneWidget);

      await revealAndTap(
        tester,
        find.byKey(const ValueKey<String>('quiz-start')),
      );
      await waitFor(tester, find.byKey(const ValueKey<String>('quiz-prompt')));
      // Dua pasangan korpus berbagi teks Arab yang sama; baca item aktif dari
      // opsi yang ditandai benar agar id tidak tertukar dengan duplikat.
      final Finder correctOption = find.byWidgetPredicate(
        (Widget widget) =>
            widget.runtimeType.toString() == '_QuizOptionButton' &&
            (widget as dynamic).isTarget == true,
      );
      expect(correctOption, findsWidgets);
      final VocabularyItem target =
          (tester.widget(correctOption.first) as dynamic).item
              as VocabularyItem;
      expect(target.category, 'Ibadah');

      await revealAndTap(tester, find.byTooltip('Kembali'));
      await waitFor(tester, find.text('Kosakata Bahasa Arab'));
      await tester.drag(find.byType(ListView), const Offset(0, 1600));
      await wait(tester, 250);
      expect(find.text('22 kata cocok'), findsOneWidget);

      await revealAndTap(
        tester,
        find.byKey(const ValueKey<String>('vocab-filter-reset')),
      );
      await wait(tester, 200);
      expect(find.text('200 kata cocok'), findsOneWidget);

      final Finder searchField = find.byKey(
        const ValueKey<String>('vocab-search-field'),
      );
      await tester.scrollUntilVisible(
        searchField,
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(searchField, 'كتب');
      await wait(tester, 200);
      expect(find.text('8 kata cocok'), findsOneWidget);
      expect(find.text('Menulis'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await realAsync(tester, db.close);
    },
  );
}
