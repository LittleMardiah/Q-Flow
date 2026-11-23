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
            repository: StudyRepositoryImpl(db),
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

  Future<void> chooseMode(WidgetTester tester, String mode) async {
    final Finder chip = find.byKey(ValueKey<String>('quran-recall-mode-$mode'));
    await tester.ensureVisible(chip);
    await settleAsync(tester);
    await tester.tap(chip);
    await settleAsync(tester);
  }

  Future<void> startSession(WidgetTester tester) async {
    final Finder start = find.text('Mulai Sesi Hafalan');
    await tester.ensureVisible(start);
    await settleAsync(tester);
    await tester.tap(start);
    await settleAsync(tester, dwell: const Duration(milliseconds: 1000));
  }

  testWidgets('continuation practice peeks and resets without leaking text', (
    WidgetTester tester,
  ) async {
    await pumpQuran(tester);
    await chooseMode(tester, 'continuation');
    await startSession(tester);

    final Finder continuation = find.byKey(
      const ValueKey<String>('quran-recall-continuation'),
    );
    expect(continuation, findsOneWidget);
    expect(find.textContaining('ketuk untuk intip'), findsOneWidget);

    await tester.ensureVisible(continuation);
    await tester.tap(continuation);
    await settleAsync(tester);

    expect(continuation, findsNothing);
    expect(
      find.byKey(const ValueKey<String>('quran-text-1:1')),
      findsOneWidget,
    );

    // Kontrol berada di bagian atas ListView dan dapat sudah tidak dibangun
    // setelah panel ayat di-scroll ke viewport.
    await tester.drag(find.byType(ListView), const Offset(0, 600));
    await settleAsync(tester);
    final Finder reset = find.byKey(
      const ValueKey<String>('quran-recall-reveal-reset'),
    );
    expect(reset, findsOneWidget);
    await tester.ensureVisible(reset);
    await settleAsync(tester);
    await tester.tap(reset);
    await settleAsync(tester);

    expect(continuation, findsOneWidget);
    expect(find.byKey(const ValueKey<String>('quran-text-1:1')), findsNothing);
  });

  testWidgets('partial recall resets on the next verse and saves evaluation', (
    WidgetTester tester,
  ) async {
    await pumpQuran(tester);
    await chooseMode(tester, 'partial');
    await startSession(tester);

    final Finder firstHidden = find.byKey(
      const ValueKey<String>('quran-recall-word-1'),
    );
    expect(firstHidden, findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('quran-recall-word-3')),
      findsOneWidget,
    );

    await tester.ensureVisible(firstHidden);
    await settleAsync(tester);
    await tester.tap(firstHidden);
    await settleAsync(tester);
    expect(firstHidden, findsNothing);

    final Finder strongScore = find.text('Sangat Ingat');
    await tester.scrollUntilVisible(
      strongScore,
      260,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(strongScore);
    await settleAsync(tester, dwell: const Duration(milliseconds: 900));

    // Kembali ke atas: ayat berikutnya harus mulai dengan kata tersembunyi
    // baru, bukan mewarisi intipan ayat sebelumnya.
    await tester.drag(find.byType(ListView), const Offset(0, 700));
    await settleAsync(tester);
    expect(find.text('Al-Fatihah : 2'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('quran-recall-word-1')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('quran-text-1:2')), findsNothing);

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
    expect(rows.single['content_key'], '1:1');
    expect(rows.single['score'], 3);

    final Map<String, QuranMemoryStatus> marks =
        await tester.runAsync(() => store.statusesFor(<String>['1:1'])) ??
        <String, QuranMemoryStatus>{};
    expect(marks['1:1'], QuranMemoryStatus.memorized);
  });
}
