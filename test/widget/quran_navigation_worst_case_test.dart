import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_audio_service.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/quran_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_test_utils.dart';

class _CountingAudio extends QariAudioService {
  int stops = 0;

  @override
  Future<void> stop() async {
    stops++;
    await super.stop();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late QuranCorpusRepository corpus;
  late QuranMemorizationStore store;
  late _CountingAudio audio;

  setUp(() async {
    db = await openTestDatabase();
    corpus = QuranCorpusRepository(db: db);
    await corpus.initialize();
    await StudyRepositoryImpl(db).ensureSchema();
    store = QuranMemorizationStore(db);
    audio = _CountingAudio();
  });

  tearDown(() async {
    audio.dispose();
    await db.close();
  });

  void useTallSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  Future<void> pumpQuran(
    WidgetTester tester, {
    StudyRepositoryImpl? repository,
  }) async {
    await pumpAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: QuranStudyFlow(
            db: db,
            settings: const SettingsModel(),
            repository: repository ?? StudyRepositoryImpl(db),
            corpus: corpus,
            audioService: audio,
            studyDecks: const <StudyDeckEntry>[],
            onBack: () {},
            onProgressChanged: () {},
          ),
        ),
      ),
      dwell: const Duration(milliseconds: 1400),
    );
  }

  Future<void> revealAndTap(WidgetTester tester, Finder target) async {
    if (target.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        target,
        280,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(target);
    await settleAsync(tester);
    await tester.tap(target);
    await settleAsync(tester);
  }

  Future<void> startSession(WidgetTester tester) async {
    await revealAndTap(tester, find.text('Mulai Sesi Hafalan'));
    await settleAsync(tester, dwell: const Duration(milliseconds: 1200));
  }

  testWidgets('single-verse session scores once and hides boundary jumps', (
    WidgetTester tester,
  ) async {
    useTallSurface(tester);
    await tester.runAsync(() async {
      await store.setStatus('2:255', QuranMemoryStatus.memorized);
    });
    final StudyRepositoryImpl repository = StudyRepositoryImpl(db);
    await tester.runAsync(repository.ensureSchema);
    await pumpQuran(tester, repository: repository);

    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quran-start-global-memorized')),
    );
    expect(find.text('Ayat 1 / 1'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('quran-session-start')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('quran-jump-next-memorized')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('quran-jump-first-note')),
      findsNothing,
    );

    final Finder strongScore = find.text('Sangat Ingat');
    await tester.ensureVisible(strongScore);
    await tester.pump();
    final int stopsBefore = audio.stops;
    // Dua ketukan sebelum frame berikutnya tidak boleh menilai ayat dua kali.
    await tester.tap(strongScore);
    await tester.tap(strongScore);
    await settleAsync(tester, dwell: const Duration(milliseconds: 1200));

    expect(find.text('Sesi selesai'), findsOneWidget);
    expect(find.textContaining('1 ayat dievaluasi'), findsOneWidget);
    expect(audio.stops, greaterThan(stopsBefore));

    final List<Map<String, Object?>> rows =
        await tester.runAsync(
          () => db.query(
            'study_sessions',
            where: 'kind = ?',
            whereArgs: <Object?>['quran'],
          ),
        ) ??
        <Map<String, Object?>>[];
    expect(rows, hasLength(1));
    expect(rows.single['content_key'], '2:255');
  });

  testWidgets('recall-mode change clears Arabic and translation peeks', (
    WidgetTester tester,
  ) async {
    useTallSurface(tester);
    await pumpQuran(tester);
    await startSession(tester);
    expect(find.text('Ayat 1 / 7'), findsOneWidget);

    await revealAndTap(tester, find.text('Mode Hafalan: OFF'));
    await revealAndTap(tester, find.textContaining('Ayat disembunyikan'));
    expect(
      find.textContaining('Ayat disembunyikan · ketuk untuk mengintip'),
      findsNothing,
    );

    // Intipan Arab tidak boleh terbawa ke mode latihan baru.
    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quran-recall-toggle')),
    );
    expect(
      find.textContaining('Ayat disembunyikan · ketuk untuk mengintip'),
      findsOneWidget,
      reason: 'mode baru harus kembali tersembunyi',
    );

    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quran-translation-toggle')),
    );
    await revealAndTap(tester, find.text('Intip terjemahan'));
    expect(find.text('Sembunyikan terjemahan'), findsOneWidget);
    final Finder translation = find.byKey(
      const ValueKey<String>('quran-translation-1:1'),
    );
    expect(translation, findsOneWidget);

    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quran-recall-toggle')),
    );
    expect(
      find.text('Intip terjemahan'),
      findsOneWidget,
      reason: 'intipan terjemahan harus ditutup saat mode berganti',
    );
    expect(translation, findsNothing);
  });

  testWidgets('note jumps discard drafts and stop at the end of the list', (
    WidgetTester tester,
  ) async {
    useTallSurface(tester);
    await tester.runAsync(() async {
      await store.setNote('1:2', 'catatan dua');
      await store.setNote('1:4', 'catatan empat');
    });
    await pumpQuran(tester);
    await startSession(tester);

    final Finder nextNote = find.byKey(
      const ValueKey<String>('quran-jump-next-note'),
    );
    final int stopsBefore = audio.stops;
    await revealAndTap(tester, nextNote);
    expect(find.text('Ayat 2 / 7'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey<String>('quran-note-field-1:2')),
          )
          .controller
          ?.text,
      'catatan dua',
    );

    await tester.enterText(
      find.byKey(const ValueKey<String>('quran-note-field-1:2')),
      'draf belum disimpan',
    );
    await tester.pump();

    await revealAndTap(tester, nextNote);
    expect(find.text('Ayat 4 / 7'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey<String>('quran-note-field-1:4')),
          )
          .controller
          ?.text,
      'catatan empat',
      reason: 'draf ayat lama tidak boleh bocor ke ayat berikutnya',
    );
    expect(nextNote, findsNothing, reason: 'tidak ada catatan setelah 1:4');
    expect(audio.stops, greaterThan(stopsBefore));

    // Kembali ke catatan pertama yang sudah dilewati memuat catatan tersimpan,
    // bukan draf yang belum disimpan.
    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quran-jump-first-note')),
    );
    expect(find.text('Ayat 2 / 7'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey<String>('quran-note-field-1:2')),
          )
          .controller
          ?.text,
      'catatan dua',
    );
    final Map<String, String> notes =
        await tester.runAsync(() => store.notesFor(<String>['1:2', '1:4'])) ??
        <String, String>{};
    expect(notes, <String, String>{
      '1:2': 'catatan dua',
      '1:4': 'catatan empat',
    });
    final List<Map<String, Object?>> rows =
        await tester.runAsync(
          () => db.query(
            'study_sessions',
            where: 'kind = ?',
            whereArgs: <Object?>['quran'],
          ),
        ) ??
        <Map<String, Object?>>[];
    expect(rows, isEmpty, reason: 'lompatan tidak boleh menilai ayat');
  });
}
