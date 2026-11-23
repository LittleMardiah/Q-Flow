import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/tajwid_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/quran_study_widgets.dart';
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

  testWidgets('quiz hides colors until answered and persists Tajwid progress', (
    WidgetTester tester,
  ) async {
    int progressUpdates = 0;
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
            onProgressChanged: () => progressUpdates++,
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

    expect(find.textContaining('Soal 1 / 8'), findsOneWidget);
    expect(quizOptions(), findsNWidgets(4));
    final Set<String> optionKeys = tester
        .widgetList<OutlinedButton>(quizOptions())
        .map((OutlinedButton button) => (button.key! as ValueKey<String>).value)
        .toSet();
    expect(optionKeys, hasLength(4));
    expect(
      tester.widget<QuranArabicText>(find.byType(QuranArabicText)).showTajwid,
      isFalse,
    );
    expect(
      find.byKey(const ValueKey<String>('tajwid-quiz-feedback')),
      findsNothing,
    );

    await tester.ensureVisible(quizOptions().first);
    await tester.tap(quizOptions().first);
    await settleAsync(tester, dwell: const Duration(milliseconds: 450));

    expect(
      tester.widget<QuranArabicText>(find.byType(QuranArabicText)).showTajwid,
      isTrue,
    );
    expect(
      find.byKey(const ValueKey<String>('tajwid-quiz-feedback')),
      findsOneWidget,
    );
    expect(find.textContaining('Cara baca:'), findsOneWidget);
    expect(progressUpdates, 1);

    final List<Map<String, Object?>> rows = await realAsync(
      tester,
      () => db.query(
        'study_sessions',
        where: 'kind = ?',
        whereArgs: <Object?>['tajwid'],
      ),
    );
    expect(rows, hasLength(1));
    expect(rows.single['kind'], 'tajwid');
    expect(rows.single['content_key'], startsWith('tajwid:'));
    expect(rows.single['score'], anyOf(1, 3));

    final Finder next = find.byKey(const ValueKey<String>('tajwid-quiz-next'));
    await tester.scrollUntilVisible(
      next,
      260,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(next);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(find.textContaining('Soal 2 / 8'), findsOneWidget);
    expect(
      tester.widget<QuranArabicText>(find.byType(QuranArabicText)).showTajwid,
      isFalse,
    );
  });
}
