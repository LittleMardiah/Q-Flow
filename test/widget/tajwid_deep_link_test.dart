import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/tajwid_catalog.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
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

  Future<void> pumpTajwid(
    WidgetTester tester, {
    String? law,
    String? verseId,
  }) async {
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
            initialLaw: law,
            initialVerseId: verseId,
          ),
        ),
      ),
      dwell: const Duration(milliseconds: 800),
    );
  }

  testWidgets('initialLaw selects an actual verse carrying the law', (
    WidgetTester tester,
  ) async {
    expect(TajwidCatalog.lawsForVerse('88:22'), <String>['Ikhfa Syafawi']);
    await pumpTajwid(tester, law: 'Ikhfa Syafawi');

    expect(find.text('DECK TAJWID'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Ikhfa Syafawi'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Ikhfa Syafawi'), findsWidgets);
    await tester.scrollUntilVisible(
      find.textContaining('Al-Ghashiyah : 22'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Al-Ghashiyah : 22'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Mim sukun bertemu ba, dibaca samar berdengung'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.text('Mim sukun bertemu ba, dibaca samar berdengung'),
      findsOneWidget,
    );
  });

  testWidgets('initialVerseId opens Jalur A on the requested ayah', (
    WidgetTester tester,
  ) async {
    await pumpTajwid(tester, verseId: '1:7');

    expect(find.textContaining('Al-Fatihah : 7'), findsWidgets);
    expect(find.text('Jalur A · Ayat'), findsOneWidget);
    expect(find.text('MODE TES'), findsNothing);
  });

  testWidgets('example links switch verses and hide in test mode', (
    WidgetTester tester,
  ) async {
    final String current = TajwidCatalog.exampleVerseFor('Ghunnah')!;
    final List<String> examples = TajwidCatalog.examplesFor('Ghunnah');
    final String target = examples.firstWhere((String id) => id != current);
    final QuranVerse? targetVerse = await tester.runAsync<QuranVerse?>(
      () => corpus.verseById(target),
    );
    expect(targetVerse, isNotNull);

    Future<void> dragUntilFound(Finder finder) async {
      for (int attempt = 0; attempt < 8; attempt++) {
        if (finder.evaluate().isNotEmpty) {
          return;
        }
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
        await tester.pumpAndSettle();
      }
    }

    await pumpTajwid(tester, law: 'Ghunnah');
    await dragUntilFound(find.text('Contoh lain · Ghunnah'));
    expect(find.text('Contoh lain · Ghunnah'), findsOneWidget);

    final Finder link = find.byKey(ValueKey<String>('tajwid-example-$target'));
    expect(link, findsOneWidget);
    await tester.ensureVisible(link);
    await tester.pumpAndSettle();
    await tester.tap(link);
    await tester.pumpAndSettle();

    expect(
      find.textContaining(targetVerse!.reference),
      findsWidgets,
      reason: 'chip contoh harus membuka ayat $target',
    );

    await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Mode Tes Tajwid'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('MODE TES'), findsOneWidget);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -1600));
    await tester.pumpAndSettle();
    expect(find.textContaining('Contoh lain'), findsNothing);
  });
}
