import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/quran_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late QuranCorpusRepository corpus;
  late QuranMemorizationStore store;

  setUp(() async {
    db = await openTestDatabase();
    corpus = QuranCorpusRepository(db: db);
    await corpus.initialize();
    store = QuranMemorizationStore(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> pumpQuran(WidgetTester tester) async {
    await pumpAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: QuranStudyFlow(
            db: db,
            settings: const SettingsModel(),
            repository: null,
            corpus: corpus,
            studyDecks: const <StudyDeckEntry>[],
            onBack: () {},
            onProgressChanged: () {},
          ),
        ),
      ),
      dwell: const Duration(milliseconds: 1200),
    );
  }

  Future<void> startSession(WidgetTester tester) async {
    final Finder start = find.text('Mulai Sesi Hafalan');
    if (start.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        start,
        280,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(start);
    await settleAsync(tester);
    await tester.tap(start);
    await settleAsync(tester, dwell: const Duration(milliseconds: 1200));
  }

  testWidgets('memorize mode hides the ayah and reveals on tap', (
    WidgetTester tester,
  ) async {
    await pumpQuran(tester);
    await startSession(tester);

    expect(find.text('Al-Fatihah : 1'), findsOneWidget);
    expect(find.text('Mode Hafalan: OFF'), findsOneWidget);

    await tester.tap(find.text('Mode Hafalan: OFF'));
    await settleAsync(tester);
    expect(find.text('Mode Hafalan: ON'), findsOneWidget);
    expect(
      find.textContaining('Ayat disembunyikan · ketuk untuk mengintip'),
      findsOneWidget,
    );

    await tester.tap(find.textContaining('Ayat disembunyikan'));
    await settleAsync(tester);
    expect(
      find.textContaining('Ayat disembunyikan · ketuk untuk mengintip'),
      findsNothing,
    );
  });

  testWidgets('scoring saves status and review-only filter replays it', (
    WidgetTester tester,
  ) async {
    final List<QuranVerse> verses = (await tester.runAsync(
      () =>
          corpus.versesFor(juz: 1, surah: 'Al-Fatihah', fromAyah: 2, toAyah: 2),
    ))!;
    expect(verses, hasLength(1));
    final String verseId = verses.first.id;
    await tester.runAsync(
      () => store.setStatus(verseId, QuranMemoryStatus.needsReview),
    );

    await pumpQuran(tester);
    expect(
      find.textContaining('1 ayat pada surah ini bertanda perlu diulang'),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('quran-start-memorized')),
      findsNothing,
      reason: 'aksi terhafal hanya tampil saat jumlahnya lebih dari nol',
    );

    await tester.ensureVisible(find.text('Hanya ayat perlu diulang'));
    await settleAsync(tester);
    await tester.tap(find.text('Hanya ayat perlu diulang'));
    await settleAsync(tester);
    expect(find.text('Hanya ayat perlu diulang'), findsOneWidget);

    await startSession(tester);
    expect(find.text('Al-Fatihah : 2'), findsOneWidget);
    expect(find.text('Ayat 1 / 1'), findsOneWidget);
    expect(find.text('Status: Perlu diulang'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await settleAsync(tester);
    await tester.tap(find.text('Sangat Ingat'));
    await settleAsync(tester);

    expect(find.text('Sesi selesai'), findsOneWidget);
    expect(
      find.textContaining('Tersimpan di perangkat: 1 bertanda hafal'),
      findsOneWidget,
    );
    final Map<String, QuranMemoryStatus>? saved = await tester.runAsync(
      () => store.statusesFor(<String>[verseId]),
    );
    expect(saved, <String, Object>{verseId: QuranMemoryStatus.memorized});
  });

  testWidgets('overview shows progress and continues the last verse', (
    WidgetTester tester,
  ) async {
    final List<QuranVerse> verses = (await tester.runAsync(
      () =>
          corpus.versesFor(juz: 1, surah: 'Al-Fatihah', fromAyah: 1, toAyah: 1),
    ))!;
    final String verseId = verses.first.id;
    await tester.runAsync(() async {
      await store.setStatus(verseId, QuranMemoryStatus.memorized);
      await store.setNote(verseId, 'ingat mad pada akhir ayat');
    });

    await pumpQuran(tester);
    expect(
      find.byKey(const ValueKey<String>('quran-memory-overview')),
      findsOneWidget,
    );
    expect(find.text('1 hafal · 0 perlu diulang · 1 catatan.'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('quran-start-global-focus')),
      findsNothing,
    );
    expect(find.textContaining('Terakhir: Al-Fatihah : 1'), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('quran-continue')),
    );
    await settleAsync(tester);
    await tester.tap(find.byKey(const ValueKey<String>('quran-continue')));
    await settleAsync(tester);

    expect(find.text('Ayat 1 / 1'), findsOneWidget);
    final TextField field = tester.widget<TextField>(
      find.byKey(ValueKey<String>('quran-note-field-$verseId')),
    );
    expect(field.controller!.text, 'ingat mad pada akhir ayat');
  });

  testWidgets('a short per-verse note can be saved locally', (
    WidgetTester tester,
  ) async {
    final List<QuranVerse> verses = (await tester.runAsync(
      () =>
          corpus.versesFor(juz: 1, surah: 'Al-Fatihah', fromAyah: 1, toAyah: 1),
    ))!;
    final String verseId = verses.first.id;

    await pumpQuran(tester);
    await startSession(tester);

    final Finder field = find.byKey(
      ValueKey<String>('quran-note-field-$verseId'),
    );
    await tester.ensureVisible(field);
    await settleAsync(tester);
    await tester.enterText(field, 'perlu latihan mad');

    final Finder save = find.byKey(
      ValueKey<String>('quran-note-save-$verseId'),
    );
    await tester.ensureVisible(save);
    await settleAsync(tester);
    await tester.tap(save);
    await settleAsync(tester);

    expect(find.text('Tersimpan'), findsOneWidget);
    final Map<String, String>? notes = await tester.runAsync(
      () => store.notesFor(<String>[verseId]),
    );
    expect(notes, <String, String>{verseId: 'perlu latihan mad'});
  });

  testWidgets('focus marker filters a quick session and toggles locally', (
    WidgetTester tester,
  ) async {
    final List<QuranVerse> verses = (await tester.runAsync(
      () =>
          corpus.versesFor(juz: 1, surah: 'Al-Fatihah', fromAyah: 1, toAyah: 2),
    ))!;
    expect(verses, hasLength(2));
    final String focusedId = verses[1].id;
    await tester.runAsync(() => store.setFocused(focusedId, true));

    await pumpQuran(tester);
    expect(
      find.textContaining('1 ayat pada surah ini ditandai penting'),
      findsOneWidget,
    );
    expect(
      find.text('0 hafal · 0 perlu diulang · 0 catatan · 1 ayat penting.'),
      findsOneWidget,
    );
    final Finder quick = find.byKey(
      const ValueKey<String>('quran-start-focus'),
    );
    expect(quick, findsOneWidget);
    await tester.ensureVisible(quick);
    await settleAsync(tester);
    await tester.tap(quick);
    await settleAsync(tester, dwell: const Duration(milliseconds: 1200));

    expect(find.text('Al-Fatihah : 2'), findsOneWidget);
    expect(find.text('Al-Fatihah : 1'), findsNothing);
    expect(find.text('Ayat 1 / 1'), findsOneWidget);

    final Finder toggle = find.byKey(
      ValueKey<String>('quran-focus-toggle-$focusedId'),
    );
    expect(toggle, findsOneWidget);
    await tester.tap(toggle);
    await settleAsync(tester);
    expect(find.text('Penanda ayat penting dihapus.'), findsOneWidget);
    expect(
      await tester.runAsync(() => store.focusVerseIds(<String>[focusedId])),
      isEmpty,
    );

    await tester.tap(toggle);
    await settleAsync(tester);
    expect(
      await tester.runAsync(() => store.focusVerseIds(<String>[focusedId])),
      <String>{focusedId},
    );
  });

  testWidgets(
    'memorized quick action replays ascending verses and resets state',
    (WidgetTester tester) async {
      await tester.runAsync(() async {
        await store.setStatus('1:1', QuranMemoryStatus.needsReview);
        await store.setStatus('1:3', QuranMemoryStatus.memorized);
        await store.setStatus('1:2', QuranMemoryStatus.memorized);
      });

      await pumpQuran(tester);
      final Finder quick = find.byKey(
        const ValueKey<String>('quran-start-memorized'),
      );
      expect(quick, findsOneWidget);
      expect(
        find.descendant(
          of: quick,
          matching: find.text('Murojaah 2 ayat terhafal'),
        ),
        findsOneWidget,
      );
      await tester.ensureVisible(quick);
      await settleAsync(tester);
      await tester.tap(quick);
      await settleAsync(tester, dwell: const Duration(milliseconds: 1200));

      expect(find.text('Ayat 1 / 2'), findsOneWidget);
      expect(find.text('Al-Fatihah : 2'), findsOneWidget);
      expect(find.text('Al-Fatihah : 1'), findsNothing);
      expect(find.text('Al-Fatihah : 3'), findsNothing);

      await tester.scrollUntilVisible(
        find.text('Sangat Ingat'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await settleAsync(tester);
      await tester.tap(find.text('Sangat Ingat'));
      await settleAsync(tester);
      expect(find.text('Al-Fatihah : 3'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey<String>('quran-session-position')),
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      await settleAsync(tester);
      expect(find.text('Ayat 2 / 2'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Sangat Ingat'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await settleAsync(tester);
      await tester.tap(find.text('Sangat Ingat'));
      await settleAsync(tester);
      expect(find.text('Sesi selesai'), findsOneWidget);

      await tester.ensureVisible(find.text('Kembali ke Setup'));
      await settleAsync(tester);
      await tester.tap(find.text('Kembali ke Setup'));
      await settleAsync(tester);
      await tester.ensureVisible(quick);
      await settleAsync(tester);
      await tester.tap(quick);
      await settleAsync(tester, dwell: const Duration(milliseconds: 1200));

      expect(find.text('Ayat 1 / 2'), findsOneWidget);
      expect(find.text('Al-Fatihah : 2'), findsOneWidget);
      expect(find.text('Sesi selesai'), findsNothing);
      expect(find.textContaining('0 ayat dievaluasi'), findsNothing);
    },
  );

  testWidgets('session can jump to the next priority verse', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() async {
      await store.setStatus('1:1', QuranMemoryStatus.needsReview);
      await store.setStatus('1:2', QuranMemoryStatus.needsReview);
      await store.setFocused('1:2', true);
    });

    await pumpQuran(tester);
    final Finder globalReview = find.byKey(
      const ValueKey<String>('quran-start-global-review'),
    );
    await tester.ensureVisible(globalReview);
    await settleAsync(tester);
    await tester.tap(globalReview);
    await settleAsync(tester, dwell: const Duration(milliseconds: 1200));

    expect(find.text('Ayat 1 / 2'), findsOneWidget);
    expect(find.text('Al-Fatihah : 1'), findsOneWidget);
    final Finder jump = find.byKey(
      const ValueKey<String>('quran-jump-priority'),
    );
    expect(jump, findsOneWidget);
    expect(
      find.byTooltip('Lompat ke ayat 2: Perlu diulang + fokus'),
      findsOneWidget,
    );
    await tester.tap(jump);
    await settleAsync(tester);

    expect(find.text('Ayat 2 / 2'), findsOneWidget);
    expect(find.text('Al-Fatihah : 2'), findsOneWidget);
    expect(find.text('Status: Perlu diulang'), findsOneWidget);
  });

  testWidgets(
    'global focus count is visible and focus jump skips review-only',
    (WidgetTester tester) async {
      await tester.runAsync(() async {
        await store.setStatus('1:2', QuranMemoryStatus.needsReview);
        await store.setFocused('1:3', true);
      });

      await pumpQuran(tester);
      final Finder focusCount = find.byKey(
        const ValueKey<String>('quran-global-focus-count'),
      );
      expect(focusCount, findsOneWidget);
      expect(
        find.descendant(of: focusCount, matching: find.text('1 ayat penting')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('quran-start-global-focus')),
        findsOneWidget,
      );

      await startSession(tester);
      expect(find.text('Ayat 1 / 7'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('quran-jump-priority')),
        findsOneWidget,
      );
      final Finder focusJump = find.byKey(
        const ValueKey<String>('quran-jump-next-focus'),
      );
      expect(focusJump, findsOneWidget);
      expect(find.byTooltip('Lompat ke ayat 3: ayat fokus'), findsOneWidget);

      await tester.tap(focusJump);
      await settleAsync(tester);
      expect(find.text('Ayat 3 / 7'), findsOneWidget);
      expect(find.text('Al-Fatihah : 3'), findsOneWidget);
    },
  );

  testWidgets('review-only jump skips a nearer focus and resets peek state', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() async {
      await store.setFocused('1:2', true);
      await store.setStatus('1:3', QuranMemoryStatus.needsReview);
    });

    await pumpQuran(tester);
    await startSession(tester);
    expect(find.text('Ayat 1 / 7'), findsOneWidget);

    final Finder focusJump = find.byKey(
      const ValueKey<String>('quran-jump-next-focus'),
    );
    final Finder reviewJump = find.byKey(
      const ValueKey<String>('quran-jump-next-review'),
    );
    expect(
      focusJump,
      findsNothing,
      reason: 'fokus terdekat sudah ditangani lompat prioritas',
    );
    expect(reviewJump, findsOneWidget);
    expect(find.byTooltip('Lompat ke ayat 3: perlu diulang'), findsOneWidget);

    await tester.tap(find.text('Mode Hafalan: OFF'));
    await settleAsync(tester);
    await tester.tap(find.textContaining('Ayat disembunyikan'));
    await settleAsync(tester);

    await tester.tap(reviewJump);
    await settleAsync(tester);
    expect(find.text('Ayat 3 / 7'), findsOneWidget);
    expect(find.text('Al-Fatihah : 3'), findsOneWidget);
    expect(
      find.textContaining('Ayat disembunyikan · ketuk untuk mengintip'),
      findsOneWidget,
    );
  });

  testWidgets('session progress and start action reset verse peek state', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() async {
      await store.setStatus('1:1', QuranMemoryStatus.needsReview);
      await store.setStatus('1:2', QuranMemoryStatus.needsReview);
    });

    await pumpQuran(tester);
    final Finder globalReview = find.byKey(
      const ValueKey<String>('quran-start-global-review'),
    );
    await tester.ensureVisible(globalReview);
    await settleAsync(tester);
    await tester.tap(globalReview);
    await settleAsync(tester, dwell: const Duration(milliseconds: 1200));

    expect(find.text('Ayat 1 / 2'), findsOneWidget);
    final Finder progress = find.byKey(
      const ValueKey<String>('quran-session-progress'),
    );
    expect(
      tester.widget<LinearProgressIndicator>(progress).value,
      closeTo(0.5, 0.001),
    );
    expect(
      find.byKey(const ValueKey<String>('quran-session-start')),
      findsNothing,
    );

    await tester.tap(find.byKey(const ValueKey<String>('quran-jump-priority')));
    await settleAsync(tester);
    expect(find.text('Ayat 2 / 2'), findsOneWidget);
    expect(
      tester.widget<LinearProgressIndicator>(progress).value,
      closeTo(1, 0.001),
    );

    // Siapkan state intipan pada ayat 2; aksi kembali harus membersihkannya.
    await tester.tap(find.text('Mode Hafalan: OFF'));
    await settleAsync(tester);
    await tester.tap(find.textContaining('Ayat disembunyikan'));
    await settleAsync(tester);
    expect(
      find.textContaining('Ayat disembunyikan · ketuk untuk mengintip'),
      findsNothing,
    );

    await tester.tap(
      find.byKey(const ValueKey<String>('quran-translation-toggle')),
    );
    await settleAsync(tester);
    await tester.tap(find.text('Intip terjemahan'));
    await settleAsync(tester);
    expect(find.text('Sembunyikan terjemahan'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('quran-recall-toggle')));
    await settleAsync(tester);
    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('quran-recall-reveal-reset')),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('quran-recall-reveal-reset')),
    );
    await settleAsync(tester);
    expect(find.text('Sembunyikan lagi'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, 1000));
    await settleAsync(tester);
    final Finder start = find.byKey(
      const ValueKey<String>('quran-session-start'),
    );
    expect(start, findsOneWidget);
    await tester.ensureVisible(start);
    await tester.tap(start);
    await settleAsync(tester);

    expect(find.text('Ayat 1 / 2'), findsOneWidget);
    expect(
      tester.widget<LinearProgressIndicator>(progress).value,
      closeTo(0.5, 0.001),
    );
    expect(start, findsNothing);
    expect(
      find.textContaining('Ayat disembunyikan · ketuk untuk mengintip'),
      findsOneWidget,
    );
    expect(find.text('Intip terjemahan'), findsOneWidget);
    expect(find.text('Sembunyikan lagi'), findsNothing);
  });

  testWidgets('global focus review crosses surahs in canonical order', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() async {
      await store.setFocused('2:255', true);
      await store.setFocused('1:1', true);
    });

    await pumpQuran(tester);
    final Finder globalFocus = find.byKey(
      const ValueKey<String>('quran-start-global-focus'),
    );
    expect(globalFocus, findsOneWidget);
    expect(find.text('Murojaah 2 ayat penting lintas surah'), findsOneWidget);
    await tester.ensureVisible(globalFocus);
    await settleAsync(tester);
    await tester.tap(globalFocus);
    await settleAsync(tester, dwell: const Duration(milliseconds: 1200));

    expect(find.text('Ayat 1 / 2'), findsOneWidget);
    expect(find.text('Al-Fatihah : 1'), findsOneWidget);
  });

  testWidgets('global focus review reports missing corpus ids safely', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() => store.setFocused('99:99', true));

    await pumpQuran(tester);
    final Finder globalFocus = find.byKey(
      const ValueKey<String>('quran-start-global-focus'),
    );
    expect(globalFocus, findsOneWidget);
    await tester.ensureVisible(globalFocus);
    await settleAsync(tester);
    await tester.tap(globalFocus);
    await settleAsync(tester);

    expect(
      find.text('Ayat penting tidak ditemukan di korpus.'),
      findsOneWidget,
    );
    expect(find.text('Mulai Sesi Hafalan'), findsOneWidget);
  });

  testWidgets('translation can be hidden in setup and revealed per verse', (
    WidgetTester tester,
  ) async {
    await pumpQuran(tester);
    final Finder setupToggle = find.byKey(
      const ValueKey<String>('quran-translation-setup'),
    );
    await tester.ensureVisible(setupToggle);
    await settleAsync(tester);
    await tester.tap(setupToggle);
    await settleAsync(tester);

    await startSession(tester);
    const String translation =
        'Dengan nama Allah Yang Maha Pengasih, Maha Penyayang';
    expect(find.text('Terjemahan: OFF'), findsOneWidget);
    expect(find.text(translation), findsNothing);
    final Finder peek = find.text('Intip terjemahan');
    expect(peek, findsOneWidget);
    await tester.ensureVisible(peek);
    await settleAsync(tester);
    await tester.tap(peek);
    await settleAsync(tester);
    expect(find.text(translation), findsOneWidget);
    final Finder hide = find.text('Sembunyikan terjemahan');
    expect(hide, findsOneWidget);
    await tester.ensureVisible(hide);
    await settleAsync(tester);
    await tester.tap(hide);
    await settleAsync(tester);
    expect(find.text(translation), findsNothing);

    final Finder sessionToggle = find.byKey(
      const ValueKey<String>('quran-translation-toggle'),
    );
    await tester.scrollUntilVisible(
      sessionToggle,
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(sessionToggle);
    await settleAsync(tester);
    expect(find.text('Terjemahan: ON'), findsOneWidget);
    expect(find.text(translation), findsOneWidget);
  });

  testWidgets('completion can replay only the verses needing review', (
    WidgetTester tester,
  ) async {
    final List<QuranVerse> verses = (await tester.runAsync(
      () =>
          corpus.versesFor(juz: 1, surah: 'Al-Fatihah', fromAyah: 2, toAyah: 2),
    ))!;
    await tester.runAsync(
      () => store.setStatus(verses.first.id, QuranMemoryStatus.needsReview),
    );

    await pumpQuran(tester);
    await tester.ensureVisible(find.text('Hanya ayat perlu diulang'));
    await settleAsync(tester);
    await tester.tap(find.text('Hanya ayat perlu diulang'));
    await settleAsync(tester);
    await startSession(tester);

    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await settleAsync(tester);
    await tester.tap(find.text('Masih Tidak Ingat'));
    await settleAsync(tester);
    expect(find.text('Sesi selesai'), findsOneWidget);

    final Finder repeat = find.byKey(
      const ValueKey<String>('quran-repeat-review'),
    );
    await tester.ensureVisible(repeat);
    await settleAsync(tester);
    await tester.tap(repeat);
    await settleAsync(tester);

    expect(find.text('Ayat 1 / 1'), findsOneWidget);
    expect(find.text('Al-Fatihah : 2'), findsOneWidget);
    expect(find.text('Status: Perlu diulang'), findsOneWidget);
  });
}
