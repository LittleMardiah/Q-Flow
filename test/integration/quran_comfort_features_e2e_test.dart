import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/quran_study_widgets.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../widget/db_test_utils.dart';

/// E2E kenyamanan waktu singkat:
///   - posisi ayat terakhir tetap tersimpan saat keluar-masuk Study;
///   - ketukan huruf bertajwid menampilkan penjelasan, tetapi Mode Tes tidak
///     membocorkan hukum/warna/ringkasan;
///   - kosakata menampilkan contoh ayat nyata dari korpus.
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

  testWidgets('last read verse survives leaving and reopening Study', (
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

    request.value = const StudyRouteRequest.quran(verseId: '1:5');
    await waitFor(tester, find.text('Ayat 1 / 1'));
    await settle(tester);
    expect(find.text('Al-Fatihah : 5'), findsWidgets);

    QuranLastPosition? saved = await realAsync(
      tester,
      () => QuranMemorizationStore(db).lastPosition(),
    );
    expect(saved?.verseId, '1:5');

    await tester.tap(find.byTooltip('Kembali'));
    await settle(tester);
    await waitFor(tester, find.text('Deck Quran'));

    request.value = const StudyRouteRequest.quran();
    await waitFor(
      tester,
      find.byKey(const ValueKey<String>('quran-last-active')),
    );
    await settle(tester);
    expect(
      find.textContaining('Terakhir dibaca: Al-Fatihah : 5'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey<String>('quran-continue')));
    await settle(tester);
    expect(find.text('Al-Fatihah : 5'), findsWidgets);

    saved = await realAsync(
      tester,
      () => QuranMemorizationStore(db).lastPosition(),
    );
    expect(saved?.verseId, '1:5');
  });

  testWidgets('Tajwid quick detail works but Mode Tes never leaks a law', (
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

    request.value = const StudyRouteRequest.tajwid(verseId: '2:1');
    await waitFor(
      tester,
      find.byKey(const ValueKey<String>('tajwid-active-reference')),
    );
    await settle(tester, dwell: const Duration(milliseconds: 1200));

    final TapGestureRecognizer? recognizer = _firstTajwidRecognizer(tester);
    expect(recognizer, isNotNull);
    recognizer!.onTap!();
    await tester.pump();
    expect(
      find.byKey(const ValueKey<String>('tajwid-quick-detail')),
      findsOneWidget,
    );
    expect(find.textContaining('Mad Thabi’i (oranye/emas)'), findsOneWidget);

    // Bersihkan SnackBar sebelum mengaktifkan Mode Tes.
    ScaffoldMessenger.of(tester.element(find.byType(StudyScreen)))
        .hideCurrentSnackBar();
    await tester.pumpAndSettle();

    final Finder testSwitch = find.text('Mode Tes Tajwid');
    await tester.ensureVisible(testSwitch);
    await settle(tester);
    await tester.tap(testSwitch);
    await settle(tester);
    expect(find.text('MODE TES'), findsOneWidget);

    expect(
      _firstTajwidRecognizer(tester),
      isNull,
      reason: 'Mode Tes tidak boleh memasang recognizer penjelasan',
    );
    await tester.tap(find.byType(QuranArabicText));
    await tester.pump();
    expect(find.textContaining('Tajwid Kilat'), findsNothing);
    expect(find.textContaining('Mad Thabi’i ('), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('tajwid-quick-detail')),
      findsNothing,
    );
  });

  testWidgets('Vocabulary detail renders the linked Quran verse from the DB', (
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

    request.value = const StudyRouteRequest.vocabulary('Membaca');
    await waitFor(
      tester,
      find.byKey(const ValueKey<String>('vocab-search-field')),
    );
    await settle(tester, dwell: const Duration(milliseconds: 1200));

    await tester.tap(find.text('Membaca').last);
    await settle(tester);
    expect(
      find.byKey(const ValueKey<String>('vocab-quran-context-vocab-2')),
      findsOneWidget,
    );
    expect(
      find.textContaining("Dalam Al-Qur'an · Al-'Alaq : 1"),
      findsOneWidget,
    );
    expect(
      find.textContaining('Bacalah dengan (menyebut) nama Tuhanmu'),
      findsOneWidget,
    );
  });
}

/// Mencari recognizer tajwid pertama pada teks ayat yang sedang tampil.
TapGestureRecognizer? _firstTajwidRecognizer(WidgetTester tester) {
  final Finder richFinder = find
      .descendant(
        of: find.byType(QuranArabicText),
        matching: find.byType(RichText),
      )
      .first;
  final RichText rich = tester.widget<RichText>(richFinder);
  TapGestureRecognizer? found;
  void walk(InlineSpan span) {
    if (found != null) {
      return;
    }
    if (span is TextSpan) {
      if (span.recognizer is TapGestureRecognizer) {
        found = span.recognizer! as TapGestureRecognizer;
        return;
      }
      for (final InlineSpan child in span.children ?? const <InlineSpan>[]) {
        walk(child);
      }
    }
  }

  walk(rich.text);
  return found;
}
