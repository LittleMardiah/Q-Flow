import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/tajwid_catalog.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/tajwid_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/quran_study_widgets.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: ayat yang baru masuk batch audit manual benar-benar dimuat dari korpus
/// penuh dan dirender dengan potongan warna Tajwid, bukan teks bersih.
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

  testWidgets('audited verse opens from full corpus with colored segments', (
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
            initialVerseId: '92:6',
            onBack: () {},
          ),
        ),
      ),
      dwell: const Duration(milliseconds: 1800),
    );
    await waitFor(tester, find.text('Pilih Juz'));
    await tester.scrollUntilVisible(
      find.textContaining('Al-Layl : 6'),
      220,
      scrollable: find.byType(Scrollable).first,
    );

    expect(TajwidCatalog.lawsForVerse('92:6'), <String>['Mad Thabi’i']);
    final Finder law = find.text('Mad Thabi’i');
    await tester.scrollUntilVisible(
      law,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(law, findsWidgets);
    expect(_arabicSpanCount(tester), greaterThan(1));

    await realAsync(tester, db.close);
  });
}

int _arabicSpanCount(WidgetTester tester) {
  final Finder richFinder = find.descendant(
    of: find.byType(QuranArabicText),
    matching: find.byType(RichText),
  );
  final RichText rich = tester.widget<RichText>(richFinder.first);
  return _leafSpans(rich.text);
}

int _leafSpans(InlineSpan span) {
  if (span is! TextSpan) {
    return 1;
  }
  final List<InlineSpan>? children = span.children;
  if (children == null) {
    return (span.text ?? '').isEmpty ? 0 : 1;
  }
  return children.fold<int>(0, (int total, InlineSpan child) {
    return total + _leafSpans(child);
  });
}
