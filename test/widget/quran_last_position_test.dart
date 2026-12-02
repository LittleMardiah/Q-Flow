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

  group('QuranMemorizationStore.lastPosition', () {
    test('saves, replaces, and trims the last active verse', () async {
      expect(await store.lastPosition(), isNull);

      await store.saveLastPosition('1:3', label: '  Deck Uji  ');
      QuranLastPosition? saved = await store.lastPosition();
      expect(saved, isNotNull);
      expect(saved!.verseId, '1:3');
      expect(saved.label, 'Deck Uji');

      await store.saveLastPosition('2:255');
      saved = await store.lastPosition();
      expect(saved!.verseId, '2:255');
      expect(saved.label, isEmpty);
    });

    test('ignores empty ids and isolates scopes', () async {
      await store.saveLastPosition('   ');
      expect(await store.lastPosition(), isNull);

      await store.saveLastPosition('1:1', label: 'Quran', scope: 'quran');
      await store.saveLastPosition('1:2', label: 'Tajwid', scope: 'tajwid');

      expect((await store.lastPosition())!.verseId, '1:1');
      expect((await store.lastPosition(scope: 'tajwid'))!.verseId, '1:2');
      expect(await store.lastPosition(scope: 'unknown'), isNull);
    });

    test('caps very long deck labels without rejecting the position', () async {
      await store.saveLastPosition(
        '1:7',
        label: 'x' * (QuranMemorizationStore.maxPositionLabelLength + 50),
      );
      final QuranLastPosition? saved = await store.lastPosition();
      expect(saved!.verseId, '1:7');
      expect(saved.label.length, QuranMemorizationStore.maxPositionLabelLength);
    });
  });

  testWidgets('unscored last-read verse is visible and can be resumed', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() => store.saveLastPosition('1:5'));

    await pumpQuran(tester);

    final Finder chip = find.byKey(const ValueKey<String>('quran-last-active'));
    expect(chip, findsOneWidget);
    expect(
      find.textContaining('Terakhir dibaca: Al-Fatihah : 5'),
      findsOneWidget,
    );

    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('quran-continue')),
    );
    await settleAsync(tester);
    await tester.tap(find.byKey(const ValueKey<String>('quran-continue')));
    await settleAsync(tester);

    expect(find.text('Ayat 1 / 1'), findsOneWidget);
    expect(find.text('Al-Fatihah : 5'), findsWidgets);
    final QuranLastPosition? saved = await tester.runAsync<QuranLastPosition?>(
      () => store.lastPosition(),
    );
    expect(saved!.verseId, '1:5');
  });

  testWidgets('last active verse wins over an older scored mark', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() async {
      await store.setStatus('1:1', QuranMemoryStatus.needsReview);
      await store.saveLastPosition('1:3');
    });

    await pumpQuran(tester);

    expect(
      find.byKey(const ValueKey<String>('quran-latest-mark')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('quran-last-active')),
      findsOneWidget,
    );

    final Finder resume = find.byKey(const ValueKey<String>('quran-continue'));
    await tester.ensureVisible(resume);
    await settleAsync(tester);
    await tester.tap(resume);
    await settleAsync(tester);

    expect(find.text('Al-Fatihah : 3'), findsWidgets);
    expect(find.text('Al-Fatihah : 1'), findsNothing);
  });

  testWidgets('last-read chip and resume survive 320 px at 200% text', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await realAsync(tester, () => store.saveLastPosition('2:255'));

    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        builder: (BuildContext context, Widget? child) {
          return MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2.0)),
            child: child!,
          );
        },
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

    expect(
      find.byKey(const ValueKey<String>('quran-last-active')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    final Finder resume = find.byKey(const ValueKey<String>('quran-continue'));
    await tester.ensureVisible(resume);
    await settleAsync(tester);
    expect(tester.takeException(), isNull);
    await tester.tap(resume);
    await settleAsync(tester);

    expect(find.text('Ayat 1 / 1'), findsOneWidget);
    expect(find.text('Al-Baqarah : 255'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
