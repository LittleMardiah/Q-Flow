import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/tajwid_catalog.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/tajwid_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/quran_study_widgets.dart';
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

  testWidgets('full-corpus Tajwid supports Jalur A/B and hides colors', (
    WidgetTester tester,
  ) async {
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

    expect(find.textContaining('Al-Fatihah : 1'), findsWidgets);
    expect(find.text('Pilih Ayat'), findsOneWidget);

    await tester.ensureVisible(find.text('Jalur B · Hukum'));
    await tester.tap(find.text('Jalur B · Hukum'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih Hukum Tajwid'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Pilih Ayat Terkait'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Pilih Ayat Terkait'), findsOneWidget);
    expect(find.text('Mad Thabi’i'), findsWidgets);

    await tester.ensureVisible(find.byType(DropdownButton<String>).last);
    await tester.tap(find.byType(DropdownButton<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mad Lazim').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('Al-Fatihah : 7'), findsWidgets);
    expect(find.textContaining('Al-Fatihah : 1'), findsNothing);

    final String summary = TajwidCatalog.summaryFor('Mad Lazim')!;
    await tester.scrollUntilVisible(
      find.text(summary),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text(summary), findsOneWidget);

    final String tip = TajwidCatalog.readingTipFor('Mad Lazim')!;
    await tester.scrollUntilVisible(
      find.text('Cara baca: $tip'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Cara baca: $tip'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Mode Tes Tajwid'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(_arabicSpanCount(tester), greaterThan(1));

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(find.text('MODE TES'), findsOneWidget);
    expect(find.textContaining('Warna dan penjelasan hukum'), findsOneWidget);
    expect(find.text(summary), findsNothing);
    expect(find.textContaining('Cara baca:'), findsNothing);
    expect(_arabicSpanCount(tester), 1);
  });

  testWidgets('law filter narrows scope with safe count and reset', (
    WidgetTester tester,
  ) async {
    final List<QuranVerse> surahVerses = (await tester.runAsync(
      () => corpus.versesFor(juz: 1, surah: 'Al-Baqarah'),
    ))!;
    final Set<String> annotatedIds = TajwidCatalog.items
        .map((TajwidItem item) => item.verseId)
        .toSet();
    final List<QuranVerse> annotatedVerses = surahVerses
        .where((QuranVerse verse) => annotatedIds.contains(verse.id))
        .toList();
    int countFor(String law) => annotatedVerses
        .where(
          (QuranVerse verse) =>
              TajwidCatalog.lawsForVerse(verse.id).contains(law),
        )
        .length;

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

    final int ikhfaCount = countFor('Ikhfa');
    final QuranVerse firstIkhfa = annotatedVerses.firstWhere(
      (QuranVerse verse) =>
          TajwidCatalog.lawsForVerse(verse.id).contains('Ikhfa'),
    );
    expect(find.text('$ikhfaCount ayat cocok · Ikhfa'), findsOneWidget);
    expect(find.text('${firstIkhfa.reference} · Ikhfa'), findsOneWidget);

    await tester.ensureVisible(filter);
    await tester.tap(filter);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ghunnah').last);
    await tester.pumpAndSettle();

    final int ghunnahCount = countFor('Ghunnah');
    final QuranVerse firstGhunnah = annotatedVerses.firstWhere(
      (QuranVerse verse) =>
          TajwidCatalog.lawsForVerse(verse.id).contains('Ghunnah'),
    );
    expect(find.text('$ghunnahCount ayat cocok · Ghunnah'), findsOneWidget);
    expect(find.textContaining('${firstGhunnah.reference} ·'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey<String>('tajwid-law-filter-clear')),
    );
    await tester.pumpAndSettle();
    expect(find.text('${annotatedVerses.length} ayat cocok'), findsOneWidget);
    expect(find.textContaining('Al-Baqarah : 1 ·'), findsOneWidget);
  });

  testWidgets('Jalur B finds verses through secondary laws', (
    WidgetTester tester,
  ) async {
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

    await tester.tap(find.byType(DropdownButton<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Al-Baqarah').last);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Jalur B · Hukum'));
    await tester.tap(find.text('Jalur B · Hukum'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(DropdownButton<String>).last);
    await tester.tap(find.byType(DropdownButton<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ghunnah').last);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Nun atau mim bertasydid dibaca berdengung'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Al-Baqarah : 3'), findsWidgets);
    expect(find.textContaining('Al-Baqarah : 4'), findsNothing);
    expect(find.text('Ghunnah'), findsWidgets);
    expect(
      find.text('Nun atau mim bertasydid dibaca berdengung'),
      findsOneWidget,
    );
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
