import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/general_search_flow.dart';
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

  testWidgets('full-corpus search paginates and highlights the query', (
    WidgetTester tester,
  ) async {
    await pumpAsync(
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
    );

    expect(find.text('Buka Ayat →'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Hal Next'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('2190 hasil'), findsOneWidget);
    expect(find.textContaining('Hal 1 / 365'), findsOneWidget);

    await tester.tap(find.text('Hal Next'));
    await settleAsync(tester);
    expect(find.textContaining('Hal 2 / 365'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byType(TextField),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(find.byType(TextField), 'Pengasih');
    await tester.pump(const Duration(milliseconds: 300));
    await settleAsync(tester);
    await tester.scrollUntilVisible(
      find.text('Hal Next'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('65 hasil'), findsOneWidget);
    expect(find.textContaining('Hal 1 / 11'), findsOneWidget);
    expect(_hasBoldSpan(tester, 'Pengasih'), isTrue);
  });

  testWidgets('empty and unknown queries keep pagination honest', (
    WidgetTester tester,
  ) async {
    await pumpAsync(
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
    );

    await tester.enterText(find.byType(TextField), 'kata-yang-tidak-ada');
    await tester.pump(const Duration(milliseconds: 300));
    await settleAsync(tester);
    expect(find.textContaining('tidak ditemukan'), findsOneWidget);
    expect(find.textContaining('Hal 1 / 1 · 0 hasil'), findsOneWidget);
    expect(find.text('Buka Ayat →'), findsNothing);

    await tester.enterText(find.byType(TextField), '   ');
    await tester.pump(const Duration(milliseconds: 300));
    await settleAsync(tester);
    expect(find.textContaining('Ketik kata kunci'), findsOneWidget);
    expect(find.textContaining('Hal 1 / 1 · 0 hasil'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Allah');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(TextField), 'Pengasih');
    await tester.pump(const Duration(milliseconds: 300));
    await settleAsync(tester);
    await tester.scrollUntilVisible(
      find.text('Hal Next'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('65 hasil'), findsOneWidget);
  });

  testWidgets('full-corpus result opens and becomes a murojaah deck', (
    WidgetTester tester,
  ) async {
    final repo = StudyRepositoryImpl(db);
    await pumpAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: GeneralSearchFlow(
            db: db,
            settings: const SettingsModel(),
            repository: repo,
            corpus: corpus,
            onBack: () {},
            onDeckCreated: () {},
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'Pengasih');
    await tester.pump(const Duration(milliseconds: 300));
    await settleAsync(tester);

    await tester.tap(find.text('Buka Ayat →').first);
    await tester.pumpAndSettle();
    expect(find.text('Juz 1 • Al-Fatihah : 1'), findsWidgets);
    expect(find.text('Jadikan Bahan Latihan Quran'), findsOneWidget);

    await tester.tap(find.text('Jadikan Bahan Latihan Quran'));
    await settleAsync(tester);

    final List<StudyDeckEntry> decks = await realAsync(tester, repo.getDecks);
    expect(decks, hasLength(1));
    expect(decks.single.verseId, '1:1');
    expect(find.textContaining('ditambahkan ke Deck Quran'), findsOneWidget);
  });
}

bool _hasBoldSpan(WidgetTester tester, String text) {
  bool inspect(InlineSpan span) {
    if (span is! TextSpan) {
      return false;
    }
    if (span.text == text && span.style?.fontWeight == FontWeight.w800) {
      return true;
    }
    return (span.children ?? const <InlineSpan>[]).any(inspect);
  }

  for (final RichText rich in tester.widgetList<RichText>(
    find.byType(RichText),
  )) {
    if (inspect(rich.text)) {
      return true;
    }
  }
  return false;
}
