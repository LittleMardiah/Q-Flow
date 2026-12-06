import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: total Study melewati 500 baris tetap all-time, kata lemah lama tetap
/// ditemukan, dan murojaah dari kartu kata lemah menyimpan evaluasi baru.
void main() {
  Future<void> wait(WidgetTester tester, int milliseconds) async {
    await tester.runAsync(
      () => Future<void>.delayed(Duration(milliseconds: milliseconds)),
    );
    await tester.pump();
  }

  Future<void> revealAndTap(WidgetTester tester, Finder target) async {
    if (target.evaluate().isEmpty) {
      final DateTime scrollableDeadline = DateTime.now().add(
        const Duration(seconds: 15),
      );
      while (find.byType(Scrollable).evaluate().isEmpty &&
          DateTime.now().isBefore(scrollableDeadline)) {
        await wait(tester, 100);
      }
      expect(find.byType(Scrollable), findsWidgets);
      await tester.scrollUntilVisible(
        target,
        240,
        scrollable: find.byType(Scrollable).last,
      );
    }
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await tester.pump();
  }

  testWidgets('all-time stats feed a focused weak-word review', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final StudyRepositoryImpl repo = StudyRepositoryImpl(db);
    final VocabularyItem weak = QFlowCorpus.vocabulary.first;
    await realAsync(tester, () async {
      await repo.ensureSchema();
      final Batch batch = db.batch();
      final DateTime now = DateTime.now();
      batch.insert('study_sessions', <String, Object?>{
        'id': 'outside-window',
        'user_id': 'default-user',
        'kind': 'vocabulary',
        'content_key': weak.id,
        'title': weak.word,
        'score': 1,
        'created_at': now
            .subtract(const Duration(minutes: 1000))
            .toIso8601String(),
        'created_at_unix':
            now
                .subtract(const Duration(minutes: 1000))
                .millisecondsSinceEpoch ~/
            1000,
      });
      for (int i = 0; i < 500; i++) {
        final DateTime created = now.subtract(Duration(minutes: i));
        batch.insert('study_sessions', <String, Object?>{
          'id': 'strong-$i',
          'user_id': 'default-user',
          'kind': 'quran',
          'content_key': 'strong-$i',
          'title': 'Ayat $i',
          'score': 3,
          'created_at': created.toIso8601String(),
          'created_at_unix': created.millisecondsSinceEpoch ~/ 1000,
        });
      }
      await batch.commit(noResult: true);
    });

    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(body: StudyScreen(db: db)),
      ),
      dwell: const Duration(milliseconds: 1000),
    );
    await wait(tester, 500);

    expect(find.textContaining('501 sesi'), findsOneWidget);
    expect(find.textContaining('1 item perlu diulang'), findsOneWidget);

    await tester.tap(find.text('Vocabulary'));
    await wait(tester, 1000);
    expect(find.text('Kosakata Bahasa Arab'), findsOneWidget);
    final Finder weakCard = find.text('Murojaah kata lemah');
    if (weakCard.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        weakCard,
        240,
        scrollable: find.byType(Scrollable).last,
      );
    }
    expect(weakCard, findsOneWidget);
    expect(
      find.textContaining('1 kata dengan evaluasi terakhir'),
      findsOneWidget,
    );

    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-start-weak')),
    );
    await wait(tester, 300);
    expect(find.textContaining('Soal 1 / 1'), findsOneWidget);

    // Dua pasangan korpus berbagi teks Arab yang sama; baca item aktif dari
    // opsi yang ditandai benar agar id tidak tertukar dengan duplikat.
    final Finder correctOption = find.byWidgetPredicate(
      (Widget widget) =>
          widget.runtimeType.toString() == '_QuizOptionButton' &&
          (widget as dynamic).isTarget == true,
    );
    expect(correctOption, findsWidgets);
    final VocabularyItem target =
        (tester.widget(correctOption.first) as dynamic).item as VocabularyItem;
    expect(target.id, weak.id);

    await revealAndTap(
      tester,
      find.byKey(ValueKey<String>('quiz-option-${target.id}')),
    );
    await wait(tester, 500);
    expect(find.text('Benar — ${target.word}'), findsOneWidget);
    await revealAndTap(tester, find.byKey(const ValueKey<String>('quiz-next')));
    await wait(tester, 400);
    expect(find.text('1 dari 1 benar'), findsOneWidget);

    await revealAndTap(tester, find.byKey(const ValueKey<String>('quiz-exit')));
    await wait(tester, 600);
    await revealAndTap(tester, find.byTooltip('Kembali'));
    await wait(tester, 900);

    expect(find.text('Mau latihan apa sekarang?'), findsOneWidget);
    expect(find.textContaining('502 sesi'), findsOneWidget);
    expect(find.textContaining('0 item perlu diulang'), findsOneWidget);

    final int rows = await realAsync(tester, () async {
      return Sqflite.firstIntValue(
        await db.rawQuery('SELECT COUNT(*) FROM study_sessions'),
      )!;
    });
    expect(rows, 502);

    await realAsync(tester, db.close);
  });
}
