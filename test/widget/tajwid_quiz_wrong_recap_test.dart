import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/tajwid_catalog.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/domain/usecases/tajwid_quiz_builder.dart';
import 'package:q_flow/presentation/pages/study/tajwid_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late QuranCorpusRepository corpus;
  late StudyRepositoryImpl repository;

  setUp(() async {
    db = await openTestDatabase();
    corpus = QuranCorpusRepository(db: db);
    await corpus.initialize();
    repository = StudyRepositoryImpl(db);
  });

  tearDown(() async {
    await db.close();
  });

  Finder quizOptions() => find.byWidgetPredicate(
    (Widget widget) =>
        widget is OutlinedButton &&
        widget.key is ValueKey<String> &&
        (widget.key! as ValueKey<String>).value.startsWith(
          'tajwid-quiz-option-',
        ),
  );

  Future<void> next(WidgetTester tester) async {
    final Finder button = find.byKey(
      const ValueKey<String>('tajwid-quiz-next'),
    );
    await tester.scrollUntilVisible(
      button,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(button);
    await settleAsync(tester, dwell: const Duration(milliseconds: 120));
  }

  testWidgets('summary recaps wrong answers and retries only those questions', (
    WidgetTester tester,
  ) async {
    final List<TajwidQuizQuestion> expected = TajwidQuizBuilder.build(
      items: TajwidCatalog.items,
      availableVerseIds: TajwidCatalog.items
          .map((TajwidItem item) => item.verseId)
          .toSet(),
    );
    final TajwidQuizQuestion first = expected[0];
    final TajwidQuizQuestion second = expected[1];
    final String firstWrong = first.options.firstWhere(
      (String law) => law != first.law,
    );
    final String secondWrong = second.options.firstWhere(
      (String law) => law != second.law,
    );
    final QuranVerse firstVerse = (await tester.runAsync<QuranVerse?>(
      () => corpus.verseById(first.verseId),
    ))!;
    final QuranVerse secondVerse = (await tester.runAsync<QuranVerse?>(
      () => corpus.verseById(second.verseId),
    ))!;

    await pumpAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: TajwidStudyFlow(
            db: db,
            settings: const SettingsModel(),
            corpus: corpus,
            repository: repository,
            onBack: () {},
            onProgressChanged: () {},
          ),
        ),
      ),
      dwell: const Duration(milliseconds: 1800),
    );

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey<String>('tajwid-quiz-start')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey<String>('tajwid-quiz-start')));
    await tester.pumpAndSettle();

    for (int i = 0; i < expected.length; i++) {
      final TajwidQuizQuestion question = expected[i];
      final String choice = i == 0
          ? firstWrong
          : i == 1
          ? secondWrong
          : question.law;
      final Finder option = find.byKey(
        ValueKey<String>('tajwid-quiz-option-$choice'),
      );
      await tester.ensureVisible(option);
      await tester.tap(option);
      await settleAsync(tester, dwell: const Duration(milliseconds: 400));
      expect(quizOptions(), findsNWidgets(4));
      await next(tester);
    }

    expect(find.text('6 dari 8 benar · 2 perlu diulang.'), findsOneWidget);
    expect(find.text('75%'), findsOneWidget);
    expect(find.text('6 / 8 benar'), findsOneWidget);
    expect(find.text('2 soal salah'), findsOneWidget);
    expect(
      tester
          .widget<Text>(
            find.byKey(const ValueKey<String>('tajwid-quiz-wrong-summary')),
          )
          .data,
      '2',
    );
    final Finder wrongTitle = find.byKey(
      const ValueKey<String>('tajwid-quiz-wrong-title'),
    );
    await tester.scrollUntilVisible(
      wrongTitle,
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Soal yang perlu diulang (2)'), findsOneWidget);
    expect(find.text('Soal 1 · ${firstVerse.reference}'), findsOneWidget);
    expect(
      find.text('Target: ${first.law} · Jawabanmu: $firstWrong'),
      findsOneWidget,
    );
    expect(
      find.text('Cara baca: ${first.readingTip}'),
      first.readingTip == second.readingTip ? findsNWidgets(2) : findsOneWidget,
    );
    expect(find.text('Soal 2 · ${secondVerse.reference}'), findsOneWidget);
    expect(
      find.text('Target: ${second.law} · Jawabanmu: $secondWrong'),
      findsOneWidget,
    );

    final Finder retry = find.byKey(
      const ValueKey<String>('tajwid-quiz-retry-wrong'),
    );
    await tester.scrollUntilVisible(
      retry,
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Ulangi 2 soal salah'), findsOneWidget);
    await tester.tap(retry);
    await tester.pumpAndSettle();

    expect(find.textContaining('Soal 1 / 2'), findsOneWidget);
    expect(find.text(firstVerse.reference), findsOneWidget);
    expect(quizOptions(), findsNWidgets(4));

    for (final TajwidQuizQuestion question in <TajwidQuizQuestion>[
      first,
      second,
    ]) {
      final Finder option = find.byKey(
        ValueKey<String>('tajwid-quiz-option-${question.law}'),
      );
      await tester.ensureVisible(option);
      await tester.tap(option);
      await settleAsync(tester, dwell: const Duration(milliseconds: 400));
      await next(tester);
    }

    expect(find.text('2 dari 2 benar · 0 perlu diulang.'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
    expect(find.text('2 / 2 benar'), findsOneWidget);
    expect(find.text('0 soal salah'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('tajwid-quiz-retry-wrong')),
      findsNothing,
    );

    final List<Map<String, Object?>> rows = await realAsync(
      tester,
      () => db.query(
        'study_sessions',
        where: 'kind = ?',
        whereArgs: <Object?>['tajwid'],
      ),
    );
    expect(rows, hasLength(10));
    expect(
      rows.every((Map<String, Object?> row) => row['kind'] == 'tajwid'),
      isTrue,
    );
  });

  testWidgets('summary shows accuracy and wrong count for a perfect quiz', (
    WidgetTester tester,
  ) async {
    final List<TajwidQuizQuestion> expected = TajwidQuizBuilder.build(
      items: TajwidCatalog.items,
      availableVerseIds: TajwidCatalog.items
          .map((TajwidItem item) => item.verseId)
          .toSet(),
    );

    await pumpAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: TajwidStudyFlow(
            db: db,
            settings: const SettingsModel(),
            corpus: corpus,
            repository: repository,
            onBack: () {},
            onProgressChanged: () {},
          ),
        ),
      ),
      dwell: const Duration(milliseconds: 1800),
    );

    final Finder start = find.byKey(
      const ValueKey<String>('tajwid-quiz-start'),
    );
    await tester.scrollUntilVisible(
      start,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(start);
    await tester.pumpAndSettle();

    for (final TajwidQuizQuestion question in expected) {
      final Finder option = find.byKey(
        ValueKey<String>('tajwid-quiz-option-${question.law}'),
      );
      await tester.ensureVisible(option);
      await tester.tap(option);
      await settleAsync(tester, dwell: const Duration(milliseconds: 400));
      await next(tester);
    }

    expect(find.text('8 dari 8 benar · 0 perlu diulang.'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('tajwid-quiz-summary-metrics')),
      findsOneWidget,
    );
    expect(find.text('100%'), findsOneWidget);
    expect(find.text('8 / 8 benar'), findsOneWidget);
    expect(find.text('0 soal salah'), findsOneWidget);
    expect(
      tester
          .widget<Text>(
            find.byKey(const ValueKey<String>('tajwid-quiz-wrong-summary')),
          )
          .data,
      '0',
    );
    expect(
      find.byKey(const ValueKey<String>('tajwid-quiz-retry-wrong')),
      findsNothing,
    );
  });
}
