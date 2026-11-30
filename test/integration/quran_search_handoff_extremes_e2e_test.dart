import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/general_search_flow.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../widget/db_test_utils.dart';

/// E2E integritas navigasi/handoff dan pencarian ayat ekstrem.
///
/// Mencakup:
/// - ketukan beruntun pada kartu Study tidak boleh dibalap refresh deck lama,
/// - permintaan deep-link Quran yang tertunda tidak menimpa handoff Tajwid,
/// - pencarian rujukan `1:1` / `114:6` (termasuk spasi) konsisten di korpus
///   penuh, kueri harakat, kueri tanpa hasil, dan spasi berlebih,
/// - handoff hasil pencarian ke Deck Tajwid membawa id ayat yang benar,
/// - tombol Qari pada kondisi 0 aset audio tetap non-blocking.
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

  void useTallSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(1400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  Future<void> waitFor(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final DateTime deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      await tester.pump();
      if (finder.evaluate().isNotEmpty) {
        return;
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();
    }
    throw TestFailure('Timed out waiting for $finder');
  }

  Future<void> settle(
    WidgetTester tester, {
    Duration dwell = const Duration(milliseconds: 900),
  }) async {
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(dwell));
    await tester.pump();
  }

  testWidgets('rapid Study card taps keep only the newest destination', (
    WidgetTester tester,
  ) async {
    useTallSurface(tester);
    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: StudyScreen(db: db, corpus: corpus),
        ),
      ),
      dwell: const Duration(milliseconds: 1200),
    );
    await waitFor(tester, find.text('Deck Quran'));

    // Deck Quran menunggu refresh deck (I/O) sebelum menulis `_flow`. Ketukan
    // kedua pada Vocabulary datang lebih dulu dan harus menang.
    await tester.tap(find.text('Deck Quran'));
    await tester.pump();
    await tester.tap(find.text('Vocabulary'));
    await tester.pump();
    await settle(tester, dwell: const Duration(milliseconds: 1500));

    expect(
      find.byKey(const ValueKey<String>('vocabulary-flow')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('quran-flow')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pending Quran deep-link cannot override a Tajwid handoff', (
    WidgetTester tester,
  ) async {
    useTallSurface(tester);
    final ValueNotifier<StudyRouteRequest?> request =
        ValueNotifier<StudyRouteRequest?>(null);
    addTearDown(request.dispose);

    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: StudyScreen(db: db, corpus: corpus, flowRequest: request),
        ),
      ),
      dwell: const Duration(milliseconds: 1200),
    );
    await waitFor(tester, find.text('Deck Quran'));

    request.value = const StudyRouteRequest.quran(verseId: '114:6');
    await tester.pump();
    // Handoff Tajwid terjadi saat deep-link Quran masih menunggu refresh deck.
    request.value = const StudyRouteRequest.tajwid(verseId: '1:1');
    await tester.pump();
    await settle(tester, dwell: const Duration(milliseconds: 1600));

    expect(find.byKey(const ValueKey<String>('tajwid-flow')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('quran-flow')), findsNothing);
    expect(tester.takeException(), isNull);

    // Deep-link batas akhir korpus tetap membuka satu ayat yang benar.
    request.value = const StudyRouteRequest.quran(verseId: '114:6');
    await waitFor(tester, find.text('Ayat 1 / 1'));
    expect(find.byKey(const ValueKey<String>('quran-flow')), findsOneWidget);
    expect(find.textContaining('An-Nas'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('extreme reference and harakat queries stay honest', (
    WidgetTester tester,
  ) async {
    useTallSurface(tester);
    final QuranVerse anNas6 = (await realAsync(
      tester,
      () => corpus.verseById('114:6'),
    ))!;
    final String harakatSlice = anNas6.arabic.substring(0, 12);

    final List<String> openedTajwid = <String>[];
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
            onOpenTajwidVerse: openedTajwid.add,
          ),
        ),
      ),
      dwell: const Duration(milliseconds: 900),
    );

    // Rujukan surah:ayat harus membuka ayat yang sama, bukan hanya cocok teks.
    await tester.enterText(find.byType(TextField), '1:1');
    await tester.pump(const Duration(milliseconds: 300));
    await settle(tester);
    expect(find.textContaining('1 hasil'), findsOneWidget);
    expect(find.textContaining('Al-Fatihah : 1'), findsWidgets);

    // Spasi berlebih di sekitar titik dua tetap dikenali pada batas 114:6.
    await tester.enterText(find.byType(TextField), '  114  :  6  ');
    await tester.pump(const Duration(milliseconds: 300));
    await settle(tester);
    expect(find.textContaining('1 hasil'), findsOneWidget);
    expect(find.textContaining('An-Nas : 6'), findsWidgets);

    // Teks Arab berharakat penuh dari ayat nyata harus ditemukan apa adanya.
    await tester.enterText(find.byType(TextField), harakatSlice);
    await tester.pump(const Duration(milliseconds: 300));
    await settle(tester);
    expect(find.textContaining('tidak ditemukan'), findsNothing);
    expect(find.text('Buka Ayat →'), findsWidgets);

    // Ayat di luar batas surah tidak boleh "menemukan" apa pun.
    await tester.enterText(find.byType(TextField), '114:7');
    await tester.pump(const Duration(milliseconds: 300));
    await settle(tester);
    expect(find.textContaining('tidak ditemukan'), findsOneWidget);
    expect(find.textContaining('Hal 1 / 1 · 0 hasil'), findsOneWidget);
    expect(find.text('Buka Ayat →'), findsNothing);

    // Hanya spasi: tetap panduan, bukan hasil palsu atau error.
    await tester.enterText(find.byType(TextField), '     ');
    await tester.pump(const Duration(milliseconds: 300));
    await settle(tester);
    expect(find.textContaining('Ketik kata kunci'), findsOneWidget);
    expect(find.textContaining('Hal 1 / 1 · 0 hasil'), findsOneWidget);

    // Kueri biasa dengan spasi tepi memakai hasil yang sama seperti tanpa spasi.
    await tester.enterText(find.byType(TextField), '  Pengasih  ');
    await tester.pump(const Duration(milliseconds: 300));
    await settle(tester);
    expect(find.textContaining('65 hasil'), findsOneWidget);

    // Hasil An-Nas : 6 dapat di-handoff ke Deck Tajwid dengan id yang tepat.
    await tester.enterText(find.byType(TextField), '114:6');
    await tester.pump(const Duration(milliseconds: 300));
    await settle(tester);
    await tester.tap(find.text('Buka Ayat →').first);
    await tester.pumpAndSettle();
    final Finder tajwidLink = find.text('Latih Tajwid Ayat Ini');
    await tester.ensureVisible(tajwidLink);
    await tester.tap(tajwidLink);
    await tester.pumpAndSettle();
    expect(openedTajwid, <String>['114:6']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Qari audio with zero licensed assets stays non-blocking', (
    WidgetTester tester,
  ) async {
    useTallSurface(tester);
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
      dwell: const Duration(milliseconds: 900),
    );

    await tester.enterText(find.byType(TextField), '114:6');
    await tester.pump(const Duration(milliseconds: 300));
    await settle(tester);
    await tester.tap(find.text('Buka Ayat →').first);
    await tester.pumpAndSettle();

    final Finder audioButton = find.text('Dengar Qari');
    await tester.ensureVisible(audioButton);
    await tester.tap(audioButton);
    await settle(tester, dwell: const Duration(milliseconds: 1200));

    // Tidak ada aset berlisensi dan path penyimpanan tidak tersedia di host:
    // tombol harus memberi status yang bisa dicoba ulang, bukan loading abadi.
    expect(find.text('Memuat…'), findsNothing);
    expect(find.text('Dengar Qari'), findsNothing);
    expect(
      find.text('Coba Lagi').evaluate().isNotEmpty ||
          find.text('Audio Belum Ada').evaluate().isNotEmpty,
      isTrue,
      reason: 'gagal/absen audio harus terlihat sebagai status yang jelas',
    );
    expect(tester.takeException(), isNull);
  });
}
