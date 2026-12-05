import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/backup_repository_impl.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/presentation/pages/home_screen.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/main_scaffold.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../widget/db_test_utils.dart';

/// E2E: navigasi tab/rute cepat, data kosong, dan siklus backup/restore pada
/// batas ekstrem harus berakhir pada tampilan yang konsisten dan deterministik.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> wait(WidgetTester tester, int milliseconds) async {
    await tester.runAsync(
      () => Future<void>.delayed(Duration(milliseconds: milliseconds)),
    );
    await tester.pump();
  }

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    final DateTime deadline = DateTime.now().add(const Duration(seconds: 15));
    while (DateTime.now().isBefore(deadline)) {
      await wait(tester, 120);
      if (finder.evaluate().isNotEmpty) {
        return;
      }
    }
    throw TestFailure('Timed out waiting for $finder');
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

  void useTallSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  testWidgets(
    'rapid tab storm keeps one destination and consistent summaries',
    (WidgetTester tester) async {
      useTallSurface(tester);
      final Database db = await openTestDbAsync(tester);
      addTearDown(db.close);
      await realAsync(tester, () async {
        final StudyRepositoryImpl repo = StudyRepositoryImpl(db);
        await repo.ensureSchema();
        await insertDeck(db, id: 'deck-storm', name: 'Deck Badai');
        await repo.recordSession(
          kind: 'quran',
          contentKey: '1:1',
          title: 'Al-Fatihah : 1',
          score: 3,
        );
      });

      await pumpRealAsync(
        tester,
        MaterialApp(
          theme: QFlowTheme.light,
          home: MainScaffold(db: db),
        ),
        dwell: const Duration(milliseconds: 1000),
      );
      await waitFor(tester, find.text('Deck Badai'));

      // Tiga putaran perpindahan tab tanpa menunggu animasi/IO selesai.
      for (int i = 0; i < 3; i++) {
        for (final String label in <String>['Stats', 'Study', 'Settings']) {
          await tester.tap(bottomTab(label));
          await tester.pump(const Duration(milliseconds: 40));
        }
        await tester.tap(bottomTab('Home'));
        await tester.pump(const Duration(milliseconds: 40));
      }
      await wait(tester, 1400);
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Home'), findsWidgets);
      expect(find.text('Deck Badai'), findsOneWidget);
      expect(find.text('1 hari aktif · 1 sesi'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Ringkasan Study tetap sama setelah badai navigasi.
      await tester.tap(bottomTab('Study'));
      await wait(tester, 1200);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('1 hari aktif · 1 sesi'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'empty database shows guidance on Home and Study without errors',
    (WidgetTester tester) async {
      useTallSurface(tester);
      final Database db = await openTestDbAsync(tester);
      addTearDown(db.close);

      await pumpRealAsync(
        tester,
        MaterialApp(
          theme: QFlowTheme.light,
          home: MainScaffold(db: db),
        ),
        dwell: const Duration(milliseconds: 1000),
      );

      expect(find.text('DEK (0)'), findsOneWidget);
      expect(
        find.text('Belum ada dek. Ketuk "Buat Dek Baru" untuk memulai.'),
        findsOneWidget,
      );
      expect(find.byType(CircularProgressIndicator), findsNothing);

      await tester.tap(bottomTab('Study'));
      await tester.pump();
      await waitFor(tester, find.text('Mulai satu ayat hari ini.'));
      expect(find.text('Mulai satu ayat hari ini.'), findsOneWidget);
      expect(find.text('0 hari aktif · 0 sesi'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('study-error')), findsNothing);

      await tester.tap(bottomTab('Stats'));
      await tester.pump();
      await waitFor(tester, find.text('Statistik'));
      expect(find.text('Statistik'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('empty and extreme data survive a backup round trip in order', (
    WidgetTester tester,
  ) async {
    useTallSurface(tester);
    final Database db = await openTestDbAsync(tester);
    addTearDown(db.close);
    final BackupRepositoryImpl backup = BackupRepositoryImpl(db);
    final StudyRepositoryImpl repo = StudyRepositoryImpl(db);
    await realAsync(tester, repo.ensureSchema);

    // Backup database kosong harus sah dan restore tidak menambah apa pun.
    final String emptyJson = await realAsync(
      tester,
      () => backup.exportBackupJson(),
    );
    final BackupRestoreResult emptyResult = await realAsync(
      tester,
      () => backup.restoreFromJson(emptyJson),
    );
    expect(emptyResult.decks, 0);
    expect(emptyResult.cards, 0);
    expect(emptyResult.studySessions, 0);
    expect(await realAsync(tester, repo.getDecks), isEmpty);

    // Deck pada detik yang sama + judul sesi ekstrem.
    final String extremeTitle = '${'لَآ إِلَٰهَ ' * 60}akhir';
    await realAsync(tester, () async {
      for (final String id in <String>['deck-a', 'deck-b']) {
        await db.insert('study_decks', <String, Object?>{
          'id': id,
          'user_id': 'default-user',
          'name': 'Murojaah $id',
          'verse_id': id == 'deck-a' ? '1:1' : '1:2',
          'created_at': '2026-11-29T00:00:00.000',
          'created_at_unix': 1790000000,
        });
      }
      await repo.recordSession(
        kind: 'quran',
        contentKey: '2:255',
        title: extremeTitle,
        score: 3,
        surah: 'Al-Baqarah',
        ayah: 255,
      );
    });

    final List<String> beforeRestore = (await realAsync(
      tester,
      repo.getDecks,
    )).map((StudyDeckEntry deck) => deck.id).toList();
    expect(beforeRestore, <String>['deck-b', 'deck-a']);

    final String json = await realAsync(
      tester,
      () => backup.exportBackupJson(),
    );
    final BackupRestoreResult result = await realAsync(
      tester,
      () => backup.restoreFromJson(json),
    );
    expect(result.decks, 0);
    expect(result.studyDecks, 2);
    expect(result.studySessions, 1);

    // Urutan deck dan sesi tetap sama setelah siklus restore.
    final List<String> afterRestore = (await realAsync(
      tester,
      repo.getDecks,
    )).map((StudyDeckEntry deck) => deck.id).toList();
    expect(afterRestore, beforeRestore);
    final List<StudySessionEntry> sessions = await realAsync(
      tester,
      () => repo.getSessionHistory(),
    );
    expect(sessions.single.title, extremeTitle);

    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: HomeScreen(db: db),
      ),
      dwell: const Duration(milliseconds: 900),
    );
    expect(find.text('DEK (0)'), findsOneWidget);
    expect(find.text('2 deck murojaah dari pencarian'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('home-recent-2:255')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(body: StudyScreen(db: db)),
      ),
      dwell: const Duration(milliseconds: 900),
    );
    expect(find.text('1 hari aktif · 1 sesi'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('study-hub')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
