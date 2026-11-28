import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/quran_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late QuranCorpusRepository corpus;
  late StudyRepositoryImpl repository;
  late QuranMemorizationStore store;

  Future<void> prepare(WidgetTester tester) async {
    db = await openTestDbAsync(tester);
    corpus = QuranCorpusRepository(db: db);
    await realAsync(tester, corpus.initialize);
    repository = StudyRepositoryImpl(db);
    await realAsync(tester, repository.ensureSchema);
    store = QuranMemorizationStore(db);
    addTearDown(db.close);
    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: QuranStudyFlow(
            db: db,
            settings: const SettingsModel(),
            repository: repository,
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

  Future<void> wait(WidgetTester tester, int milliseconds) async {
    await tester.runAsync(
      () => Future<void>.delayed(Duration(milliseconds: milliseconds)),
    );
    await tester.pump();
  }

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    final DateTime deadline = DateTime.now().add(const Duration(seconds: 20));
    while (finder.evaluate().isEmpty && DateTime.now().isBefore(deadline)) {
      await wait(tester, 200);
    }
    expect(finder, findsWidgets);
  }

  Future<void> startSession(WidgetTester tester) async {
    final Finder start = find.text('Mulai Sesi Hafalan');
    if (start.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        start,
        260,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(start);
    await wait(tester, 200);
    await tester.tap(start);
    await waitFor(tester, find.text('Ayat 1 / 7'));
  }

  testWidgets('double-tap save writes one note and empty save deletes it', (
    WidgetTester tester,
  ) async {
    await prepare(tester);
    await startSession(tester);

    final Finder field = find.byKey(
      const ValueKey<String>('quran-note-field-1:1'),
    );
    await tester.ensureVisible(field);
    await tester.enterText(field, '  catatan cepat  ');
    await tester.pump();

    final Finder save = find.byKey(
      const ValueKey<String>('quran-note-save-1:1'),
    );
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.tap(save);
    await wait(tester, 500);

    expect(
      tester.widget<TextField>(field).controller?.text,
      '  catatan cepat  ',
    );
    expect(
      await realAsync(tester, () => store.notesFor(<String>['1:1'])),
      <String, String>{'1:1': 'catatan cepat'},
    );
    expect(
      await realAsync(tester, () => db.query('quran_verse_notes')),
      hasLength(1),
    );
    expect((await realAsync(tester, store.summary)).notes, 1);

    await tester.enterText(field, '   ');
    await tester.pump();
    final Finder delete = find.byKey(
      const ValueKey<String>('quran-note-delete-1:1'),
    );
    await tester.ensureVisible(delete);
    await tester.tap(delete);
    await wait(tester, 500);

    expect(
      await realAsync(tester, () => store.notesFor(<String>['1:1'])),
      isEmpty,
    );
    expect(
      await realAsync(tester, () => db.query('quran_verse_notes')),
      isEmpty,
    );
    expect((await realAsync(tester, store.summary)).notes, 0);
    expect(tester.widget<TextField>(field).controller?.text, isEmpty);
  });

  testWidgets('save note while focus changes keeps both writes consistent', (
    WidgetTester tester,
  ) async {
    await prepare(tester);
    await startSession(tester);

    final Finder field = find.byKey(
      const ValueKey<String>('quran-note-field-1:1'),
    );
    await tester.ensureVisible(field);
    await tester.enterText(field, 'draf ayat satu');
    await tester.pump();

    final Finder save = find.byKey(
      const ValueKey<String>('quran-note-save-1:1'),
    );
    final Finder focus = find.byKey(
      const ValueKey<String>('quran-focus-toggle-1:1'),
    );
    await tester.ensureVisible(save);
    // Simpan catatan lalu langsung ubah fokus sebelum simpan selesai.
    await tester.tap(save);
    await tester.pump();
    await tester.scrollUntilVisible(
      focus,
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(focus);
    await tester.pump();
    await tester.tap(focus);
    await wait(tester, 500);

    expect(
      await realAsync(tester, () => store.notesFor(<String>['1:1'])),
      <String, String>{'1:1': 'draf ayat satu'},
    );
    expect(
      await realAsync(tester, () => store.focusVerseIds(<String>['1:1'])),
      <String>{'1:1'},
    );

    expect(
      await realAsync(tester, () => store.notesFor(<String>['1:1'])),
      <String, String>{'1:1': 'draf ayat satu'},
    );
    expect((await realAsync(tester, store.summary)).notes, 1);
    expect((await realAsync(tester, store.summary)).focused, 1);
    expect(
      await realAsync(tester, () => db.query('quran_verse_notes')),
      hasLength(1),
      reason: 'tidak boleh ada baris catatan duplikat atau yatim',
    );
  });
}
