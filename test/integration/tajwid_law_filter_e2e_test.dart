import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/tajwid_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: filter 12 hukum mempersempit Deck Tajwid, menampilkan jumlah yang
/// cocok, dan dapat dihapus untuk kembali ke seluruh cakupan surah.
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

  testWidgets('Tajwid deck filters verses by a specific law', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final QuranCorpusRepository corpus = QuranCorpusRepository(db: db);
    await realAsync(tester, corpus.initialize);

    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: TajwidStudyFlow(
            db: db,
            settings: const SettingsModel(),
            corpus: corpus,
            onBack: () {},
          ),
        ),
      ),
      dwell: const Duration(milliseconds: 1800),
    );
    await waitFor(tester, find.text('Pilih Ayat'));

    await tester.tap(find.byType(DropdownButton<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Al-Baqarah').last);
    await tester.pumpAndSettle();

    final Finder filter = find.byKey(
      const ValueKey<String>('tajwid-law-filter'),
    );
    expect(filter, findsOneWidget);
    await tester.ensureVisible(filter);
    await tester.tap(filter);
    await tester.pumpAndSettle();
    expect(find.text('Ikhfa'), findsWidgets);
    await tester.tap(find.text('Ikhfa').last);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('tajwid-law-filter-count')),
      findsOneWidget,
    );
    expect(find.textContaining('ayat cocok · Ikhfa'), findsOneWidget);
    expect(find.textContaining('Al-Baqarah : 3'), findsWidgets);

    await tester.tap(
      find.byKey(const ValueKey<String>('tajwid-law-filter-clear')),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('ayat cocok · '), findsNothing);
    expect(find.textContaining('Al-Baqarah : 1'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await realAsync(tester, db.close);
  });
}
