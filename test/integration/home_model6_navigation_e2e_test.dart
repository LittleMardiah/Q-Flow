import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/home_screen.dart';
import 'package:q_flow/presentation/pages/quran_mushaf_page.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E Model 6 — Home bespoke editorial: hero `Terakhir Dibaca`, strip tiga
/// metrik, tiga baris navigasi, dan tombol `Lanjutkan Baca Mushaf` yang benar
/// benar membuka halaman `Baca Quran`.
///
/// Seeding korpus dijalankan di `setUp` (zona async nyata); di dalam
/// `testWidgets` future I/O tidak akan pernah selesai.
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

  Future<void> pumpHome(
    WidgetTester tester, {
    int tajwidLawCount = 10,
    bool withMushaf = false,
  }) async {
    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: HomeScreen(
            db: db,
            tajwidLawCount: tajwidLawCount,
            onOpenMushaf: withMushaf
                ? () {
                    Navigator.of(tester.element(find.byType(HomeScreen))).push(
                      MaterialPageRoute<void>(
                        builder: (_) => QuranMushafPage(
                          db: db,
                          settings: const SettingsModel(),
                          corpus: corpus,
                        ),
                      ),
                    );
                  }
                : null,
          ),
        ),
      ),
      dwell: const Duration(milliseconds: 900),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 700)),
    );
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  testWidgets('hero, strip metrik, dan tiga baris navigasi tampil', (
    WidgetTester tester,
  ) async {
    await pumpHome(tester);

    expect(
      find.byKey(const ValueKey<String>('home-model6-hero')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('home-last-read-badge')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('home-lanjutkan-mushaf')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('home-metric-memorized')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('home-metric-fsrs')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('home-metric-tajwid')),
      findsOneWidget,
    );
    expect(find.text('10/10'), findsWidgets);

    expect(
      find.byKey(const ValueKey<String>('home-nav-quran')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('home-nav-study')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('home-nav-vocab')),
      findsOneWidget,
    );
    expect(find.text('Baca Quran Full Surah'), findsOneWidget);
    expect(find.text('Latihan Hafalan & Mode Tes Tajwid'), findsOneWidget);
    expect(find.text('Kosakata & Konteks Ayat'), findsOneWidget);
  });

  testWidgets('tombol Lanjutkan Baca Mushaf membuka halaman Baca Quran', (
    WidgetTester tester,
  ) async {
    await pumpHome(tester, withMushaf: true);

    await tester.tap(
      find.byKey(const ValueKey<String>('home-lanjutkan-mushaf')),
    );
    // Jangan pumpAndSettle: halaman mushaf menampilkan indikator memuat
    // berputar selama korpus dibaca, sehingga pumpAndSettle tidak selesai.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 900)),
    );
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }

    expect(find.byType(QuranMushafPage), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('mushaf-kicker')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('mushaf-flow')), findsOneWidget);
  });

  testWidgets('metrik Hukum Tajwid mengikuti sakelar di Setelan', (
    WidgetTester tester,
  ) async {
    await pumpHome(tester, tajwidLawCount: 7);

    expect(find.text('7/10'), findsWidgets);
  });
}
