import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../widget/db_test_utils.dart';

/// E2E audit Putaran 67: flow Study yang sudah terbuka harus mengikuti
/// permintaan deep-link terbaru.
///
/// Skenario nyata: pengguna sedang di Deck Quran/Vocabulary/Tajwid, berpindah
/// ke tab Home, lalu menekan “Lanjutkan” pada sesi lain. StudyScreen diganti
/// target tanpa membuang flow, sehingga tanpa `didUpdateWidget` ayat/kata/law
/// lama tetap tampil. Test ini mengunci perilaku bahwa target terbaru menang
/// dan tidak ada state lama yang tertinggal.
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
    Duration dwell = const Duration(milliseconds: 700),
  }) async {
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(dwell));
    await tester.pump();
  }

  testWidgets('re-opening the Quran flow jumps to the newest verse', (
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

    request.value = const StudyRouteRequest.quran(verseId: '1:1');
    await waitFor(tester, find.text('Ayat 1 / 1'));
    expect(find.text('Al-Fatihah : 1'), findsWidgets);

    request.value = const StudyRouteRequest.quran(verseId: '1:2');
    await waitFor(
      tester,
      find.text('Al-Fatihah : 2'),
      timeout: const Duration(seconds: 10),
    );
    await settle(tester);

    expect(find.text('Al-Fatihah : 2'), findsWidgets);
    expect(
      find.text('Al-Fatihah : 1'),
      findsNothing,
      reason: 'target ayat lama tidak boleh tetap tampil setelah retarget',
    );
  });

  testWidgets('re-opening the Vocabulary flow applies the newest query', (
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

    request.value = const StudyRouteRequest.vocabulary('Belajar');
    await waitFor(
      tester,
      find.byKey(const ValueKey<String>('vocab-search-field')),
    );
    await settle(tester);
    final Finder field = find.byKey(
      const ValueKey<String>('vocab-search-field'),
    );
    expect(tester.widget<TextField>(field).controller?.text, 'Belajar');

    request.value = const StudyRouteRequest.vocabulary('Pena');
    await settle(tester, dwell: const Duration(milliseconds: 900));
    expect(tester.widget<TextField>(field).controller?.text, 'Pena');
    expect(find.text('Pena'), findsWidgets);
  });

  testWidgets('re-opening the Tajwid flow shows the newest annotated verse', (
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

    request.value = const StudyRouteRequest.tajwid(verseId: '1:1');
    await waitFor(
      tester,
      find.byKey(const ValueKey<String>('tajwid-active-reference')),
    );
    await settle(tester, dwell: const Duration(milliseconds: 1200));
    expect(find.text('Al-Fatihah : 1'), findsWidgets);

    request.value = const StudyRouteRequest.tajwid(verseId: '2:3');
    await settle(tester, dwell: const Duration(milliseconds: 1200));
    expect(find.text('Al-Baqarah : 3'), findsWidgets);
    expect(
      find.text('Al-Fatihah : 1'),
      findsNothing,
      reason: 'ayat Tajwid lama tidak boleh tertinggal setelah retarget',
    );
  });
}
