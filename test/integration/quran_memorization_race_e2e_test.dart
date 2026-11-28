import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/quran_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../widget/db_test_utils.dart';

/// E2E: simpan catatan/fokus/status beruntun sambil berpindah ayat tidak
/// menghasilkan baris duplikat; ringkasan dan sesi tetap konsisten.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('rapid memory writes stay consistent across verse changes', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final QuranCorpusRepository corpus = QuranCorpusRepository(db: db);
    await realAsync(tester, corpus.initialize);
    final QuranMemorizationStore store = QuranMemorizationStore(db);
    final StudyRepositoryImpl repo = StudyRepositoryImpl(db);
    await realAsync(tester, repo.ensureSchema);

    Future<void> wait(int milliseconds) async {
      await tester.runAsync(
        () => Future<void>.delayed(Duration(milliseconds: milliseconds)),
      );
      await tester.pump();
    }

    Future<void> waitFor(Finder finder) async {
      final DateTime deadline = DateTime.now().add(const Duration(seconds: 20));
      while (finder.evaluate().isEmpty && DateTime.now().isBefore(deadline)) {
        await wait(200);
      }
      expect(finder, findsWidgets);
    }

    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: QuranStudyFlow(
            db: db,
            settings: const SettingsModel(),
            repository: repo,
            corpus: corpus,
            studyDecks: const <StudyDeckEntry>[],
            onBack: () {},
            onProgressChanged: () {},
          ),
        ),
      ),
      dwell: const Duration(milliseconds: 1200),
    );
    await waitFor(find.text('Mulai Sesi Hafalan'));

    final Finder start = find.text('Mulai Sesi Hafalan');
    await tester.scrollUntilVisible(
      start,
      260,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(start);
    await wait(150);
    await tester.tap(start);
    await waitFor(find.text('Ayat 1 / 7'));

    // Ayat 1: catatan ganda + fokus, lalu nilai Sangat Ingat.
    final Finder note1 = find.byKey(
      const ValueKey<String>('quran-note-field-1:1'),
    );
    await tester.ensureVisible(note1);
    await tester.enterText(note1, 'catatan ayat satu');
    await tester.pump();
    final Finder save1 = find.byKey(
      const ValueKey<String>('quran-note-save-1:1'),
    );
    await tester.ensureVisible(save1);
    await tester.tap(save1);
    await tester.tap(save1);
    await wait(400);

    final Finder focus1 = find.byKey(
      const ValueKey<String>('quran-focus-toggle-1:1'),
    );
    await tester.scrollUntilVisible(
      focus1,
      -220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(focus1);
    await wait(100);
    await tester.tap(focus1);
    await wait(350);

    final Finder strong = find.text('Sangat Ingat');
    // Tunggu snackbar hilang agar tidak menutupi tombol evaluasi.
    await tester.pump(const Duration(seconds: 5));
    await tester.scrollUntilVisible(
      strong,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(strong);
    await wait(100);
    await tester.tap(strong);
    await waitFor(find.byKey(const ValueKey<String>('quran-note-field-1:2')));

    // Ayat 2: fokus + catatan.
    final Finder focus2 = find.byKey(
      const ValueKey<String>('quran-focus-toggle-1:2'),
    );
    await tester.scrollUntilVisible(
      focus2,
      -220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(focus2);
    await wait(100);
    await tester.tap(focus2);
    await wait(350);
    final Finder note2 = find.byKey(
      const ValueKey<String>('quran-note-field-1:2'),
    );
    await tester.ensureVisible(note2);
    await tester.enterText(note2, 'catatan ayat dua');
    await tester.pump();
    final Finder save2 = find.byKey(
      const ValueKey<String>('quran-note-save-1:2'),
    );
    await tester.ensureVisible(save2);
    await tester.tap(save2);
    await wait(400);

    // Hapus catatan ayat kedua tepat setelah penyimpanan.
    await tester.enterText(note2, '   ');
    await tester.pump();
    final Finder delete2 = find.byKey(
      const ValueKey<String>('quran-note-delete-1:2'),
    );
    await tester.ensureVisible(delete2);
    await tester.tap(delete2);
    await wait(400);

    expect(
      await realAsync(tester, () => store.notesFor(<String>['1:1', '1:2'])),
      <String, String>{'1:1': 'catatan ayat satu'},
    );
    expect(
      await realAsync(tester, () => db.query('quran_verse_notes')),
      hasLength(1),
    );
    expect(
      await realAsync(tester, () => store.statusesFor(<String>['1:1'])),
      <String, Object>{'1:1': QuranMemoryStatus.memorized},
    );
    expect(
      await realAsync(
        tester,
        () => store.focusVerseIds(<String>['1:1', '1:2']),
      ),
      <String>{'1:1', '1:2'},
    );
    expect(
      await realAsync(tester, () => db.query('quran_focus_verses')),
      hasLength(2),
    );

    final QuranMemorySummary summary = await realAsync(tester, store.summary);
    expect(summary.memorized, 1);
    expect(summary.notes, 1);
    expect(summary.focused, 2);

    final List<Map<String, Object?>> rows = await realAsync(
      tester,
      () => db.query(
        'study_sessions',
        where: 'kind = ?',
        whereArgs: <Object?>['quran'],
      ),
    );
    expect(rows, hasLength(1));
    expect(rows.single['content_key'], '1:1');

    await realAsync(tester, db.close);
  });
}
