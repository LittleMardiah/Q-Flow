import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/tajwid_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late QuranCorpusRepository corpus;

  setUp(() async {
    db = await openTestDatabase();
    corpus = QuranCorpusRepository(db: db);
    await corpus.initialize();
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets(
    'active verse lists all detected laws and hides them in test mode',
    (WidgetTester tester) async {
      await pumpAsync(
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

      final Finder title = find.byKey(
        const ValueKey<String>('tajwid-law-counts-title'),
      );
      final Finder counts = find.byKey(
        const ValueKey<String>('tajwid-law-counts'),
      );
      await tester.scrollUntilVisible(
        title,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      expect(title, findsOneWidget);
      expect(counts, findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('tajwid-law-count-Mad Thabi’i')),
        findsOneWidget,
      );
      expect(find.text('Mad Thabi’i · 2 segmen'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey<String>('tajwid-law-filter')),
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byType(DropdownButton<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Al-Baqarah').last);
      await tester.pumpAndSettle();

      final Finder filter = find.byKey(
        const ValueKey<String>('tajwid-law-filter'),
      );
      await tester.ensureVisible(filter);
      await tester.tap(filter);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ikhfa').last);
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        title,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Ikhfa · 1 segmen'), findsOneWidget);
      expect(find.text('Ghunnah · 1 segmen'), findsOneWidget);
      expect(find.text('Qalqalah · 1 segmen'), findsOneWidget);
      expect(find.textContaining('ayat cocok · Ikhfa'), findsOneWidget);

      final Finder testSwitch = find.byType(Switch);
      await tester.scrollUntilVisible(
        testSwitch,
        -220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(testSwitch);
      await tester.pumpAndSettle();
      expect(find.text('MODE TES'), findsOneWidget);
      expect(title, findsNothing);
      expect(counts, findsNothing);
    },
  );
}
