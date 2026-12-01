import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/vocabulary_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import 'db_test_utils.dart';

class _StatsLoadRaceRepository extends StudyRepositoryImpl {
  _StatsLoadRaceRepository(super.db);

  final Completer<StudyProgressStats> first = Completer<StudyProgressStats>();
  int calls = 0;

  @override
  Future<StudyProgressStats> getStats({
    int recentLimit = 500,
    bool includeWeakItems = true,
  }) {
    calls++;
    if (calls == 1) {
      return first.future;
    }
    return Future<StudyProgressStats>.value(
      const StudyProgressStats(
        totalSessions: 0,
        veryStrong: 0,
        fairlyStrong: 0,
        notRemembered: 0,
        activeDays: 0,
        weakItems: <StudyWeakItem>[],
        recentSessions: <StudySessionEntry>[],
      ),
    );
  }
}

void main() {
  Future<void> pumpFlow(
    WidgetTester tester, {
    StudyRepositoryImpl? repository,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: VocabularyStudyFlow(
            settings: const SettingsModel(),
            repository: repository,
            onBack: () {},
            onProgressChanged: () {},
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> revealAndTap(WidgetTester tester, Finder target) async {
    if (target.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        target,
        240,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
  }

  Finder anyOption() {
    return find
        .byWidgetPredicate(
          (Widget widget) =>
              widget.runtimeType.toString() == '_QuizOptionButton',
        )
        .first;
  }

  testWidgets('rapid answer/next taps score once and reset the hint', (
    WidgetTester tester,
  ) async {
    await pumpFlow(tester);
    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-start')),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey<String>('quiz-prompt')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('quiz-root-hint')), findsNothing);

    // Dua ketukan pada opsi yang sama sebelum frame berikutnya tidak boleh
    // menghasilkan dua umpan balik/skor.
    final Finder option = anyOption();
    await tester.tap(option);
    await tester.tap(option);
    await tester.pump();
    expect(
      find.byKey(const ValueKey<String>('quiz-feedback-arabic')),
      findsOneWidget,
    );

    // Dua ketukan "berikutnya" hanya memajukan satu soal.
    final Finder next = find.byKey(const ValueKey<String>('quiz-next'));
    await tester.ensureVisible(next);
    await tester.pump();
    await tester.tap(next);
    await tester.tap(next);
    await tester.pump();
    expect(find.textContaining('Soal 2 /'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('quiz-feedback-arabic')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey<String>('quiz-root-hint')), findsNothing);
    expect(find.text('Petunjuk akar & kategori'), findsOneWidget);
  });

  testWidgets('older weak-word load cannot overwrite the newest state', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    addTearDown(db.close);
    final _StatsLoadRaceRepository repository = _StatsLoadRaceRepository(db);
    final List<String> oldIds = QFlowCorpus.vocabulary
        .take(2)
        .map((item) => item.id)
        .toList(growable: false);

    await pumpFlow(tester, repository: repository);
    expect(repository.calls, 1);

    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-start')),
    );
    await tester.pump();
    await tester.tap(find.byTooltip('Kembali').first);
    await tester.pump();
    expect(repository.calls, greaterThanOrEqualTo(2));

    // Hasil baru (tanpa kata lemah) sudah dipasang. Hasil lama yang selesai
    // belakangan tidak boleh memunculkan kembali kartu kata lemah.
    repository.first.complete(
      StudyProgressStats(
        totalSessions: oldIds.length,
        veryStrong: 0,
        fairlyStrong: 0,
        notRemembered: oldIds.length,
        activeDays: 1,
        weakItems: <StudyWeakItem>[
          for (final String id in oldIds)
            StudyWeakItem(
              contentKey: id,
              kind: 'vocabulary',
              title: id,
              lastReviewedAt: DateTime(2026, 12, 1),
            ),
        ],
        recentSessions: const <StudySessionEntry>[],
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const ValueKey<String>('weak-words-card')), findsNothing);
  });
}
