import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/backup_repository_impl.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/presentation/pages/home_screen.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/main_scaffold.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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
    if (finder.evaluate().isEmpty) {
      // Model 6: riwayat Home berada di bawah hero, metrik, dan navigasi.
      await revealOnHome(tester, finder);
    }
    expect(finder, findsWidgets);
  }

  testWidgets('restore closes an open Study flow and reloads hub data', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    addTearDown(db.close);
    final QuranCorpusRepository corpus = QuranCorpusRepository(db: db);
    await realAsync(tester, corpus.initialize);
    final StudyRepositoryImpl repo = StudyRepositoryImpl(db);
    await realAsync(tester, repo.ensureSchema);
    await realAsync(
      tester,
      () => repo.recordSession(
        kind: 'quran',
        contentKey: '1:1',
        title: 'Sesi Lama',
        score: 3,
      ),
    );

    final String backup = await realAsync(
      tester,
      () => BackupRepositoryImpl(db).exportBackupJson(),
    );
    final Map<String, dynamic> payload =
        jsonDecode(backup) as Map<String, dynamic>;
    final Map<String, dynamic> data = payload['data'] as Map<String, dynamic>;
    final List<dynamic> sessions = List<dynamic>.from(
      data['study_sessions'] as List<dynamic>,
    );
    final Map<String, dynamic> first = Map<String, dynamic>.from(
      sessions.first as Map<String, dynamic>,
    );
    first['title'] = 'Sesi Setelah Restore';
    sessions[0] = first;
    data['study_sessions'] = sessions;
    final String changed = jsonEncode(payload);

    final ValueNotifier<int> restore = ValueNotifier<int>(0);
    addTearDown(restore.dispose);
    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: StudyScreen(db: db, corpus: corpus, restoreListenable: restore),
        ),
      ),
      dwell: const Duration(milliseconds: 1200),
    );
    await waitFor(tester, find.text('Deck Quran'));
    await tester.tap(find.text('Deck Quran'));
    await waitFor(tester, find.text('Setup & Sesi Hafalan'));

    await realAsync(
      tester,
      () => BackupRepositoryImpl(db).restoreFromJson(changed),
    );
    restore.value++;
    await waitFor(tester, find.text('Mau latihan apa sekarang?'));
    expect(find.text('Setup & Sesi Hafalan'), findsNothing);
    await waitFor(tester, find.textContaining('Sesi Setelah Restore'));
  });

  testWidgets('long Tajwid history title is labeled correctly and clipped', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    addTearDown(db.close);
    final StudyRepositoryImpl repo = StudyRepositoryImpl(db);
    await realAsync(tester, repo.ensureSchema);
    final String longTitle =
        'Al-Fatihah : 1 · Ghunnah — ${'panjang ' * 60}akhir';
    await realAsync(
      tester,
      () => repo.recordSession(
        kind: 'tajwid',
        contentKey: 'tajwid:1:1',
        title: longTitle,
        score: 1,
      ),
    );

    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: HomeScreen(db: db),
      ),
      dwell: const Duration(milliseconds: 900),
    );
    await waitFor(tester, find.text(longTitle));
    // Model 6 menambah baris navigasi yang juga menyebut "Tajwid", jadi
    // asersi dipersempit ke baris riwayat tanpa mengurangi cakupannya.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('home-recent-tajwid:1:1')),
        matching: find.textContaining('Tajwid'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    final Finder open = find.byKey(const ValueKey<String>('home-history-open'));
    await tester.scrollUntilVisible(open, 220);
    await tester.tap(open);
    await wait(tester, 500);
    await waitFor(tester, find.text('Riwayat Belajar'));
    expect(find.textContaining('Tajwid'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Tajwid history item resumes the Tajwid flow, not Quran', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    addTearDown(db.close);
    await realAsync(tester, () => QuranCorpusRepository(db: db).initialize());
    final StudyRepositoryImpl repo = StudyRepositoryImpl(db);
    await realAsync(tester, repo.ensureSchema);
    await realAsync(
      tester,
      () => repo.recordSession(
        kind: 'tajwid',
        contentKey: 'tajwid:1:1',
        title: 'Ghunnah · Al-Fatihah : 1',
        score: 1,
      ),
    );

    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: MainScaffold(db: db),
      ),
      dwell: const Duration(milliseconds: 1200),
    );
    final Finder recent = find.byKey(
      const ValueKey<String>('home-recent-tajwid:1:1'),
    );
    await tester.scrollUntilVisible(recent, 220);
    await tester.ensureVisible(recent);
    await tester.pump();
    await tester.tap(find.text('Ghunnah · Al-Fatihah : 1'));
    await waitFor(tester, find.text('Pilih Juz'));
    expect(find.text('Setup & Sesi Hafalan'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
