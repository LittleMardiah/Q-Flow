import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/general_search_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('full-corpus results render one bounded page of six cards', (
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
          body: GeneralSearchFlow(
            db: db,
            settings: const SettingsModel(),
            repository: null,
            corpus: corpus,
            onBack: () {},
            onDeckCreated: () {},
          ),
        ),
      ),
      dwell: const Duration(milliseconds: 1200),
    );
    final DateTime deadline = DateTime.now().add(const Duration(seconds: 10));
    while (find.text('Buka Ayat →').evaluate().isEmpty &&
        DateTime.now().isBefore(deadline)) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)),
      );
      await tester.pump();
    }

    final int builtCards = find.text('Buka Ayat →').evaluate().length;
    expect(builtCards, greaterThan(0));
    expect(builtCards, lessThanOrEqualTo(6));
    await tester.scrollUntilVisible(
      find.textContaining('Hal 1 /'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Hal 1 /'), findsOneWidget);
    expect(find.textContaining('hasil'), findsWidgets);

    await realAsync(tester, db.close);
  });
}
