import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/usecases/vocabulary_deck_filter.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: aksi “Cari kata seakar” dari kartu Vocabulary menerapkan filter akar
/// eksak, melepas kategori aktif, dan menampilkan jumlah kata yang cocok.
void main() {
  Future<void> wait(WidgetTester tester, int milliseconds) async {
    await tester.runAsync(
      () => Future<void>.delayed(Duration(milliseconds: milliseconds)),
    );
    await tester.pump();
  }

  testWidgets('root family action applies an exact root filter from Study', (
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

    final VocabularyItem target = QFlowCorpus.vocabulary.firstWhere(
      (VocabularyItem item) => item.id == 'vocab-3',
    );
    final int count = VocabularyDeckFilter.forRoot(target.root)
        .apply(QFlowCorpus.vocabulary)
        .length;
    expect(count, 4);

    final Finder category = find.byKey(
      const ValueKey<String>('vocab-category-Kegiatan'),
    );
    await tester.ensureVisible(category);
    await tester.tap(category);
    await wait(tester, 300);

    final Finder rootAction = find.byKey(
      ValueKey<String>('vocab-root-search-${target.id}'),
    );
    await tester.scrollUntilVisible(
      rootAction,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(rootAction);
    await tester.pumpAndSettle();
    await tester.tap(rootAction);
    await wait(tester, 300);

    expect(
      find.text('$count kata seakar akar ${target.root}.'),
      findsOneWidget,
    );

    final Finder searchField = find.byKey(
      const ValueKey<String>('vocab-search-field'),
    );
    await tester.scrollUntilVisible(
      searchField,
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    final TextField field = tester.widget<TextField>(searchField);
    expect(field.controller!.text, target.root);
    expect(find.text('$count kata cocok'), findsOneWidget);
    expect(
      tester
          .widget<ChoiceChip>(
            find.byKey(const ValueKey<String>('vocab-category-Semua')),
          )
          .selected,
      isTrue,
    );

    await realAsync(tester, db.close);
  });
}
