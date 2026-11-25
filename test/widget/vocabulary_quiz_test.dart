import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/vocabulary_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import 'db_test_utils.dart';

void main() {
  Future<int Function()> pumpFlow(WidgetTester tester) async {
    int progressCalls = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: VocabularyStudyFlow(
            settings: const SettingsModel(),
            repository: null,
            onBack: () {},
            onProgressChanged: () => progressCalls++,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return () => progressCalls;
  }

  Future<void> revealAndTap(WidgetTester tester, Finder target) async {
    if (target.evaluate().isEmpty) {
      // Daftar kuis bersifat lazy; setelah pindah soal, pastikan posisi kembali
      // ke atas sebelum mencari opsi yang belum dibangun.
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 600));
      await tester.pumpAndSettle();
    }
    if (target.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        target,
        260,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> startQuiz(WidgetTester tester) async {
    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-start')),
    );
    expect(find.byKey(const ValueKey<String>('quiz-prompt')), findsOneWidget);
  }

  VocabularyItem currentTarget(WidgetTester tester) {
    // Dua pasangan korpus memiliki teks Arab sama dengan id/arti berbeda.
    // Baca item dari opsi yang ditandai benar agar target tidak ambigu.
    final dynamic correct = tester.widget(
      find
          .byWidgetPredicate(
            (Widget widget) =>
                widget.runtimeType.toString() == '_QuizOptionButton' &&
                (widget as dynamic).isTarget == true,
          )
          .first,
    );
    return correct.item as VocabularyItem;
  }

  Finder wrongOption() {
    return find
        .byWidgetPredicate(
          (Widget widget) =>
              widget.runtimeType.toString() == '_QuizOptionButton' &&
              (widget as dynamic).isTarget == false,
        )
        .first;
  }

  Future<void> answerCorrect(WidgetTester tester) async {
    final VocabularyItem item = currentTarget(tester);
    await revealAndTap(
      tester,
      find.byKey(ValueKey<String>('quiz-option-${item.id}')),
    );
    expect(find.text('Benar — ${item.word}'), findsOneWidget);
  }

  Future<void> answerRootCorrect(WidgetTester tester) async {
    final VocabularyItem item = currentTarget(tester);
    await revealAndTap(
      tester,
      find.byKey(ValueKey<String>('quiz-option-${item.id}')),
    );
    expect(find.text('Benar — akar ${item.root}'), findsOneWidget);
  }

  Future<void> next(WidgetTester tester) async {
    await revealAndTap(tester, find.byKey(const ValueKey<String>('quiz-next')));
  }

  testWidgets('quiz completes eight questions and records progress once', (
    WidgetTester tester,
  ) async {
    final int Function() progressCalls = await pumpFlow(tester);
    await startQuiz(tester);

    expect(find.textContaining('Soal 1 / 8'), findsOneWidget);
    for (int i = 1; i <= 8; i++) {
      expect(find.textContaining('Soal $i / 8'), findsOneWidget);
      await answerCorrect(tester);
      await next(tester);
    }

    expect(find.text('8 dari 8 benar'), findsOneWidget);
    expect(find.textContaining('0 kata perlu diulang'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey<String>('quiz-restart')),
      80,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const ValueKey<String>('quiz-restart')), findsOneWidget);
    expect(progressCalls(), 1);

    await revealAndTap(tester, find.byKey(const ValueKey<String>('quiz-exit')));

    expect(find.text('Kosakata Bahasa Arab'), findsOneWidget);
    expect(find.text('Mulai latihan'), findsOneWidget);
  });

  testWidgets('wrong answer can be retried without losing score context', (
    WidgetTester tester,
  ) async {
    final int Function() progressCalls = await pumpFlow(tester);
    await startQuiz(tester);

    final VocabularyItem missed = currentTarget(tester);
    final Finder options = find.byWidgetPredicate(
      (Widget widget) =>
          widget is OutlinedButton &&
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith('quiz-option-'),
    );
    final Key correctKey = ValueKey<String>('quiz-option-${missed.id}');
    final List<Key> keys = tester
        .widgetList<OutlinedButton>(options)
        .map((OutlinedButton button) => button.key!)
        .toList();
    expect(keys, hasLength(4));
    final Key wrongKey = keys.firstWhere((Key key) => key != correctKey);
    await revealAndTap(tester, find.byKey(wrongKey));
    expect(find.text('Belum tepat — arti: ${missed.word}'), findsOneWidget);

    await next(tester);
    for (int i = 2; i <= 8; i++) {
      await answerCorrect(tester);
      await next(tester);
    }

    expect(find.text('7 dari 8 benar'), findsOneWidget);
    expect(find.textContaining('1 kata perlu diulang'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Kata yang salah (1)'),
      80,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Kata yang salah (1)'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(ValueKey<String>('vocab-missed-${missed.id}')),
      80,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.byKey(ValueKey<String>('vocab-missed-${missed.id}')),
      findsOneWidget,
    );
    expect(find.textContaining('Arti: ${missed.word}'), findsOneWidget);
    if (missed.hasRoot) {
      expect(find.textContaining('Akar: ${missed.root}'), findsOneWidget);
    }
    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-retry-missed')),
    );

    expect(find.textContaining('Soal 1 / 1'), findsOneWidget);
    expect(currentTarget(tester).id, missed.id);
    await answerCorrect(tester);
    await next(tester);

    expect(find.text('1 dari 1 benar'), findsOneWidget);
    expect(find.textContaining('0 kata perlu diulang'), findsOneWidget);
    expect(progressCalls(), 2);
  });

  testWidgets('weak-word murojaah starts only words marked for repeat', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final StudyRepositoryImpl repo = StudyRepositoryImpl(db);
    final VocabularyItem weak = QFlowCorpus.vocabulary[0];
    final VocabularyItem strong = QFlowCorpus.vocabulary[1];
    await realAsync(tester, () async {
      await repo.recordSession(
        kind: 'vocabulary',
        contentKey: strong.id,
        title: strong.word,
        score: 3,
      );
      await repo.recordSession(
        kind: 'vocabulary',
        contentKey: weak.id,
        title: weak.word,
        score: 1,
      );
    });

    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: VocabularyStudyFlow(
            settings: const SettingsModel(),
            repository: repo,
            onBack: () {},
            onProgressChanged: () {},
          ),
        ),
      ),
      dwell: const Duration(milliseconds: 700),
    );

    expect(find.text('Murojaah kata lemah'), findsOneWidget);
    expect(
      find.textContaining('1 kata dengan evaluasi terakhir'),
      findsOneWidget,
    );
    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-start-weak')),
    );

    expect(find.textContaining('Soal 1 / 1'), findsOneWidget);
    expect(currentTarget(tester).id, weak.id);
    await answerCorrect(tester);

    await realAsync(tester, db.close);
  });

  testWidgets('reverse quiz prompts meaning and answers with Arabic', (
    WidgetTester tester,
  ) async {
    await pumpFlow(tester);
    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-direction-meaning')),
    );
    await startQuiz(tester);

    expect(find.text('Kata Arab apa untuk arti berikut?'), findsOneWidget);
    final Text prompt = tester.widget<Text>(
      find.byKey(const ValueKey<String>('quiz-prompt')),
    );
    final VocabularyItem target = QFlowCorpus.vocabulary.firstWhere(
      (VocabularyItem item) => item.word == prompt.data,
    );
    expect(find.text(target.arabic), findsOneWidget);
    await revealAndTap(
      tester,
      find.byKey(ValueKey<String>('quiz-option-${target.id}')),
    );
    expect(find.text('Benar — ${target.word}'), findsOneWidget);
  });

  testWidgets('missed list shows root/category and retries only missed words', (
    WidgetTester tester,
  ) async {
    await pumpFlow(tester);
    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-mode-root')),
    );
    await startQuiz(tester);

    final VocabularyItem missed = currentTarget(tester);
    expect(missed.hasRoot, isTrue);
    await revealAndTap(tester, wrongOption());
    expect(find.text('Belum tepat — akar: ${missed.root}'), findsOneWidget);
    await next(tester);
    for (int i = 2; i <= 8; i++) {
      await answerRootCorrect(tester);
      await next(tester);
    }

    await tester.scrollUntilVisible(
      find.text('Kata yang salah (1)'),
      80,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Kata yang salah (1)'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(ValueKey<String>('vocab-missed-${missed.id}')),
      80,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.byKey(ValueKey<String>('vocab-missed-${missed.id}')),
      findsOneWidget,
    );
    final Text meta = tester.widget<Text>(
      find.byKey(ValueKey<String>('vocab-missed-meta-${missed.id}')),
    );
    expect(
      meta.data,
      'Arti: ${missed.word} · Kategori: ${missed.category} · '
      'Akar: ${missed.root}',
    );

    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-retry-missed')),
    );
    expect(find.textContaining('Soal 1 / 1'), findsOneWidget);
    expect(currentTarget(tester).id, missed.id);
    await answerRootCorrect(tester);
  });

  testWidgets('root mode shows full feedback and four unique roots', (
    WidgetTester tester,
  ) async {
    await pumpFlow(tester);
    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-mode-root')),
    );
    await startQuiz(tester);

    expect(find.text('Tebak akar kata'), findsOneWidget);
    expect(
      find.text('Tentukan akar kata (3–4 huruf) dari kata berikut'),
      findsOneWidget,
    );
    final VocabularyItem target = currentTarget(tester);
    final Finder options = find.byWidgetPredicate(
      (Widget widget) =>
          widget is OutlinedButton &&
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith('quiz-option-'),
    );
    expect(options, findsNWidgets(4));
    final Set<String> rootLabels = tester
        .widgetList<Text>(
          find.descendant(of: options, matching: find.byType(Text)),
        )
        .map((Text text) => text.data!)
        .toSet();
    expect(rootLabels, hasLength(4));
    expect(rootLabels, contains(target.root));

    await revealAndTap(
      tester,
      find.byKey(ValueKey<String>('quiz-option-${target.id}')),
    );

    expect(find.text('Benar — akar ${target.root}'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('quiz-feedback-arabic')),
      findsOneWidget,
    );
    expect(find.text('Arti: ${target.word}'), findsOneWidget);
    expect(find.text('Akar kata: ${target.root}'), findsOneWidget);
    expect(find.text(target.exampleArabic), findsOneWidget);
    expect(find.text(target.exampleTranslation), findsOneWidget);
  });

  testWidgets(
    'sentence mode uses example context and records unique meanings',
    (WidgetTester tester) async {
      await pumpFlow(tester);
      await revealAndTap(
        tester,
        find.byKey(const ValueKey<String>('quiz-mode-sentence')),
      );
      await startQuiz(tester);

      expect(find.text('Makna dalam kalimat'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('quiz-sentence-target')),
        findsOneWidget,
      );
      final Text prompt = tester.widget<Text>(
        find.byKey(const ValueKey<String>('quiz-prompt')),
      );
      final VocabularyItem target = QFlowCorpus.vocabulary.firstWhere(
        (VocabularyItem item) => item.exampleArabic == prompt.data,
      );
      final Finder options = find.byWidgetPredicate(
        (Widget widget) =>
            widget is OutlinedButton &&
            widget.key is ValueKey<String> &&
            (widget.key! as ValueKey<String>).value.startsWith('quiz-option-'),
      );
      expect(options, findsNWidgets(4));
      final Set<String> meaningLabels = tester
          .widgetList<Text>(
            find.descendant(of: options, matching: find.byType(Text)),
          )
          .map((Text text) => text.data!)
          .toSet();
      expect(meaningLabels, hasLength(4));
      expect(meaningLabels, contains(target.word));

      await revealAndTap(
        tester,
        find.byKey(ValueKey<String>('quiz-option-${target.id}')),
      );
      expect(find.text('Benar — ${target.word}'), findsOneWidget);
      expect(find.text('Arti: ${target.word}'), findsOneWidget);
      expect(find.text(target.exampleArabic), findsWidgets);
    },
  );

  testWidgets('quiz obeys the active search filter', (
    WidgetTester tester,
  ) async {
    await pumpFlow(tester);
    await tester.enterText(find.byType(TextField), 'keluarga');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.textContaining('Hal 1 / 1 · 1 kata'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Hal 1 / 1 · 1 kata'), findsOneWidget);

    await startQuiz(tester);
    expect(find.textContaining('Soal 1 / 1'), findsOneWidget);
    expect(currentTarget(tester).word, 'Keluarga');
  });
}
