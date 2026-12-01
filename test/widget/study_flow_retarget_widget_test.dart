import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/tajwid_catalog.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/tajwid_study_flow.dart';
import 'package:q_flow/presentation/pages/study/vocabulary_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_test_utils.dart';

/// Audit Putaran 67: flow yang sudah terbuka menerima target baru tanpa
/// membuang state tree. Test ini memastikan `didUpdateWidget` benar-benar
/// menerapkan target terbaru, termasuk menutup kuis Tajwid yang sedang berjalan
/// agar ayat tujuan tidak tertutup layar kuis lama.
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

  Future<void> settle(
    WidgetTester tester, {
    Duration dwell = const Duration(milliseconds: 600),
  }) async {
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(dwell));
    await tester.pump();
  }

  testWidgets('a running Tajwid quiz is closed by a new deep-link target', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    expect(
      TajwidCatalog.items.any((TajwidItem item) => item.verseId == '2:3'),
      isTrue,
    );

    final ValueNotifier<String?> target = ValueNotifier<String?>('1:1');
    addTearDown(target.dispose);

    await pumpAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: ValueListenableBuilder<String?>(
            valueListenable: target,
            builder: (BuildContext context, String? verseId, Widget? child) {
              return TajwidStudyFlow(
                db: db,
                settings: const SettingsModel(),
                corpus: corpus,
                initialVerseId: verseId,
                onBack: () {},
              );
            },
          ),
        ),
      ),
      dwell: const Duration(milliseconds: 1600),
    );

    expect(find.text('Al-Fatihah : 1'), findsWidgets);

    final Finder startQuiz = find.byKey(
      const ValueKey<String>('tajwid-quiz-start'),
    );
    await tester.scrollUntilVisible(
      startQuiz,
      320,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(startQuiz);
    await tester.tap(startQuiz);
    await settle(tester, dwell: const Duration(milliseconds: 900));
    expect(find.textContaining('Soal 1 /'), findsWidgets);

    target.value = '2:3';
    await settle(tester, dwell: const Duration(milliseconds: 1200));

    expect(find.textContaining('Soal 1 /'), findsNothing);
    expect(find.text('Al-Baqarah : 3'), findsWidgets);
    expect(
      find.byKey(const ValueKey<String>('tajwid-quiz-start')),
      findsOneWidget,
      reason: 'deck harus kembali tampil setelah kuis ditutup',
    );
  });

  testWidgets('a deck query is replaced when the flow is retargeted', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final ValueNotifier<String> query = ValueNotifier<String>('Belajar');
    addTearDown(query.dispose);

    await pumpAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: ValueListenableBuilder<String>(
            valueListenable: query,
            builder: (BuildContext context, String value, Widget? child) {
              return VocabularyStudyFlow(
                settings: const SettingsModel(),
                repository: StudyRepositoryImpl(db),
                initialQuery: value,
                onBack: () {},
                onProgressChanged: () {},
              );
            },
          ),
        ),
      ),
      dwell: const Duration(milliseconds: 900),
    );

    final Finder field = find.byKey(
      const ValueKey<String>('vocab-search-field'),
    );
    expect(tester.widget<TextField>(field).controller?.text, 'Belajar');

    query.value = 'Pena';
    await settle(tester);

    expect(tester.widget<TextField>(field).controller?.text, 'Pena');
    expect(find.text('Pena'), findsWidgets);
  });
}
