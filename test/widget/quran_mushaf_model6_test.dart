import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/quran_mushaf_page.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_test_utils.dart';

/// Widget test Model 6 — halaman `Baca Quran`.
///
/// Mengunci dua tata letak (Lembaran & Fokus Ayat), tombol Zen, rule spotlight,
/// toggle Tajwid/Terjemah, rail ayat, dan penyimpanan posisi terakhir dibaca.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late QuranCorpusRepository corpus;

  setUp(() async {
    db = await openTestDatabase();
    // Seeding 114 surah dijalankan sekali di sini (real event loop), bukan di
    // dalam pump widget.
    corpus = QuranCorpusRepository(db: db);
    await corpus.initialize();
  });

  tearDown(() async {
    await db.close();
  });

  /// Render tanpa `pumpAndSettle`: indikator memuat berputar terus selama
  /// korpus di-seed, sehingga `pumpAndSettle` tidak akan pernah selesai.
  Future<void> pumpMushaf(
    WidgetTester tester, {
    SettingsModel settings = const SettingsModel(),
    QuranMushafMode mode = QuranMushafMode.flow,
    int surah = 1,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: QFlowTheme.light,
        home: QuranMushafPage(
          db: db,
          settings: settings,
          corpus: corpus,
          initialMode: mode,
          initialSurah: surah,
        ),
      ),
    );
    await tester.pump();
    // Seeding korpus penuh (114 surah) membutuhkan event loop nyata.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 400)),
    );
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 350)),
    );
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  testWidgets('mode Lembaran menampilkan ayat, segel nomor, dan rail', (
    WidgetTester tester,
  ) async {
    await pumpMushaf(tester);

    expect(find.byKey(const ValueKey<String>('mushaf-flow')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('mushaf-seal-1')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('mushaf-rail-7')), findsOneWidget);
    // Segel Arab memakai bentuk ﴿١﴾.
    expect(find.textContaining('﴿'), findsWidgets);
  });

  testWidgets('mode Fokus Ayat menampilkan navigasi Sebelumnya/Berikutnya', (
    WidgetTester tester,
  ) async {
    await pumpMushaf(tester, mode: QuranMushafMode.focus);

    expect(find.byKey(const ValueKey<String>('mushaf-focus')), findsOneWidget);
    expect(find.text('‹ Sebelumnya'), findsOneWidget);
    expect(find.text('Berikutnya ›'), findsOneWidget);
    // Ayat pertama surah: tombol sebelumnya nonaktif.
    final OutlinedButton prev = tester.widget<OutlinedButton>(
      find.byKey(const ValueKey<String>('mushaf-focus-prev')),
    );
    expect(prev.onPressed, isNull);

    await tester.tap(find.byKey(const ValueKey<String>('mushaf-focus-next')));
    await settle(tester);
    expect(find.text('1 : 1'), findsNothing);
    expect(find.byKey(const ValueKey<String>('mushaf-focus')), findsOneWidget);
  });

  testWidgets('toggle Terjemah menampilkan terjemahan ayat', (
    WidgetTester tester,
  ) async {
    // Awal mengikuti Setelan: terjemahan dimatikan.
    await pumpMushaf(
      tester,
      settings: const SettingsModel(showTranslation: false),
    );
    expect(find.textContaining('Dengan nama Allah'), findsNothing);

    await tester.tap(
      find.byKey(const ValueKey<String>('mushaf-translation-toggle')),
    );
    await settle(tester);

    expect(find.textContaining('Dengan nama Allah'), findsWidgets);
  });

  testWidgets('tombol Zen menyembunyikan header dan menampilkan keluar Zen', (
    WidgetTester tester,
  ) async {
    await pumpMushaf(tester);
    expect(find.byKey(const ValueKey<String>('mushaf-kicker')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('mushaf-zen-toggle')));
    await settle(tester);

    expect(find.byKey(const ValueKey<String>('mushaf-kicker')), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('mushaf-zen-exit')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey<String>('mushaf-zen-exit')));
    await settle(tester);
    expect(find.byKey(const ValueKey<String>('mushaf-kicker')), findsOneWidget);
  });

  testWidgets('toggle Tajwid (X/10) mencerminkan sakelar hukum di Setelan', (
    WidgetTester tester,
  ) async {
    await pumpMushaf(tester);
    expect(find.text('● Tajwid (10/10)'), findsOneWidget);

    final SettingsModel twoOff = const SettingsModel().copyWith(
      tajwidLawToggles: <String, bool>{
        ...const SettingsModel().tajwidLawToggles,
        'ikhfa': false,
        'qalqalah': false,
      },
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await pumpMushaf(tester, settings: twoOff);
    expect(find.text('● Tajwid (8/10)'), findsOneWidget);
  });

  testWidgets('hukum yang dimatikan tidak tampil di strip legenda', (
    WidgetTester tester,
  ) async {
    final SettingsModel settings = const SettingsModel().copyWith(
      tajwidLawToggles: <String, bool>{
        ...const SettingsModel().tajwidLawToggles,
        'ikhfa': false,
      },
    );
    await pumpMushaf(tester, settings: settings);

    expect(
      find.byKey(const ValueKey<String>('mushaf-law-qalqalah')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('mushaf-law-ikhfa')),
      findsNothing,
    );
  });

  testWidgets('rule spotlight dapat dipilih dan dinormalkan ulang', (
    WidgetTester tester,
  ) async {
    await pumpMushaf(tester);

    final Finder law = find.byKey(
      const ValueKey<String>('mushaf-law-qalqalah'),
    );
    expect(law, findsOneWidget);

    await tester.tap(law);
    await settle(tester);
    // Masih tampil (pill aktif), view tidak rusak.
    expect(law, findsOneWidget);

    await tester.tap(law);
    await settle(tester);
    expect(law, findsOneWidget);
  });

  testWidgets('mode Lembaran & Fokus dapat ditukar lewat segmented switch', (
    WidgetTester tester,
  ) async {
    await pumpMushaf(tester);

    await tester.tap(find.byKey(const ValueKey<String>('mushaf-mode-focus')));
    await settle(tester);
    expect(find.byKey(const ValueKey<String>('mushaf-focus')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('mushaf-mode-flow')));
    await settle(tester);
    expect(find.byKey(const ValueKey<String>('mushaf-flow')), findsOneWidget);
  });

  testWidgets('posisi terakhir dibaca tersimpan di quran_last_positions', (
    WidgetTester tester,
  ) async {
    await pumpMushaf(tester);

    await tester.tap(find.byKey(const ValueKey<String>('mushaf-rail-3')));
    await settle(tester);

    // I/O sqflite wajib lewat runAsync; zona fake-async tidak menyelesaikannya.
    final QuranLastPosition? saved = await tester.runAsync<QuranLastPosition?>(
      () => QuranMemorizationStore(db).lastPosition(),
    );
    expect(saved, isNotNull);
    expect(saved!.verseId, '1:3');
  });

  testWidgets('surah di luar daftar tetap merender tanpa exception', (
    WidgetTester tester,
  ) async {
    await pumpMushaf(tester, surah: 112);
    expect(tester.takeException(), isNull);
  });
}
