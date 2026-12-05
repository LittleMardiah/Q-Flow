import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/backup_repository_impl.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/presentation/pages/settings_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/main_scaffold.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../widget/db_test_utils.dart';

/// E2E lintas modul: setelah restore valid, tab yang sudah hidup (Home, Study,
/// Stats) serta layar Review yang dibuka belakangan harus membaca data hasil
/// pemulihan, bukan cache lama.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> wait(WidgetTester tester, int milliseconds) async {
    await tester.runAsync(
      () => Future<void>.delayed(Duration(milliseconds: milliseconds)),
    );
    await tester.pump();
  }

  Future<void> waitFor(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final DateTime deadline = DateTime.now().add(timeout);
    while (finder.evaluate().isEmpty && DateTime.now().isBefore(deadline)) {
      await wait(tester, 150);
    }
    expect(finder, findsWidgets);
  }

  /// Model 6: kapsul bawah 5 tab; Stats & Settings dibuka dari header.
  Finder bottomTab(String label) {
    if (label == 'Stats') {
      return find.byKey(const ValueKey<String>('main-stats-shortcut'));
    }
    if (label == 'Settings') {
      return find.byKey(const ValueKey<String>('main-settings-shortcut'));
    }
    final String mapped = label == 'Study' ? 'Latihan' : label;
    return find.descendant(
      of: find.byKey(const ValueKey<String>('main-nav-capsule')),
      matching: find.text(mapped),
    );
  }

  testWidgets('restore refresh keeps Home, Study, Stats, and Review in sync', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final Database db = await openTestDbAsync(tester);
    addTearDown(db.close);
    final StudyRepositoryImpl sessions = StudyRepositoryImpl(db);
    final QuranMemorizationStore memory = QuranMemorizationStore(db);
    final BackupRepositoryImpl backup = BackupRepositoryImpl(db);
    await realAsync(tester, sessions.ensureSchema);
    await realAsync(tester, () => QuranCorpusRepository(db: db).initialize());

    // Backup A: satu deck + satu sesi + catatan.
    await realAsync(tester, () async {
      await insertDeck(db, id: 'deck-a', name: 'Deck A', totalCards: 1);
      await insertCard(
        db,
        id: 'card-a',
        deckId: 'deck-a',
        frontText: 'الفجر',
        backText: 'fajar',
        isNew: true,
        nextReviewUnix: DateTime.now().millisecondsSinceEpoch ~/ 1000 - 600,
      );
      await sessions.recordSession(
        kind: 'quran',
        contentKey: '1:1',
        title: 'A · Al-Fatihah : 1',
        score: 3,
      );
      await memory.setNote('1:1', 'catatan A');
    });
    final String backupA = await realAsync(tester, backup.exportBackupJson);

    // Backup B: deck, dua sesi (satu lemah), catatan berbeda.
    await realAsync(tester, () async {
      for (final String table in <String>[
        'study_sessions',
        'study_decks',
        'quran_memorization',
        'quran_verse_notes',
        'quran_focus_verses',
        'cards',
        'decks',
      ]) {
        await db.delete(table);
      }
      await insertDeck(db, id: 'deck-b', name: 'Deck B', totalCards: 1);
      await insertCard(
        db,
        id: 'card-b',
        deckId: 'deck-b',
        frontText: 'الشفع',
        backText: 'yang genap',
        isNew: true,
        nextReviewUnix: DateTime.now().millisecondsSinceEpoch ~/ 1000 - 600,
      );
      await sessions.recordSession(
        kind: 'quran',
        contentKey: '2:1',
        title: 'B · Al-Fatihah : 2',
        score: 1,
      );
      await sessions.recordSession(
        kind: 'vocabulary',
        contentKey: 'vocab-b',
        title: 'B · Belajar',
        score: 3,
      );
      await memory.setNote('2:1', 'catatan B');
    });
    final String backupB = await realAsync(tester, backup.exportBackupJson);

    // Kondisi aktif = backup A.
    await realAsync(tester, () => backup.restoreFromJson(backupA));

    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: MainScaffold(db: db),
      ),
      dwell: const Duration(milliseconds: 1400),
    );
    await waitFor(tester, find.text('Deck A'));
    expect(find.text('1 hari aktif · 1 sesi'), findsOneWidget);

    // Restore B terjadi di luar layar (seperti BackupRestoreScreen); callback
    // onDataRestored milik Settings adalah jalur yang dipakai MainScaffold.
    await realAsync(tester, () => backup.restoreFromJson(backupB));
    final SettingsScreen settings = tester.widget<SettingsScreen>(
      find.byType(SettingsScreen, skipOffstage: false),
    );
    settings.onDataRestored!();
    await wait(tester, 1200);

    // Home: data B menggantikan A tanpa layar kosong/spinner permanen.
    await waitFor(tester, find.text('Deck B'));
    expect(find.text('Deck A'), findsNothing);
    expect(find.text('1 hari aktif · 2 sesi'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Study: hub memuat ulang sesi lemah dari backup B.
    await tester.tap(bottomTab('Study'));
    await wait(tester, 1200);
    await waitFor(tester, find.text('1 hari aktif · 2 sesi'));
    expect(find.textContaining('B ·'), findsWidgets);
    expect(find.textContaining('A ·'), findsNothing);

    // Stats: tab Study membaca total sesi hasil restore.
    await tester.tap(bottomTab('Stats'));
    await wait(tester, 1200);
    await tester.tap(
      find.descendant(of: find.byType(TabBar), matching: find.text('Belajar')),
    );
    await wait(tester, 1200);
    await waitFor(tester, find.textContaining('2 sesi'));
    expect(find.textContaining('1 hari aktif'), findsWidgets);
    expect(tester.takeException(), isNull);

    // Review: dibuka dari Home setelah restore, membaca kartu B (bukan A).
    await tester.tap(bottomTab('Home'));
    await wait(tester, 1000);
    await tester.pumpAndSettle();
    await waitFor(tester, find.text('Deck B'));
    await tester.tap(find.text('Deck B'));
    await tester.pump();
    await wait(tester, 1200);
    await waitFor(tester, find.text('الشفع'));
    expect(find.text('الفجر'), findsNothing);
    expect(find.textContaining('fajar'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
