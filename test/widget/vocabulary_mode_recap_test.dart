import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/vocabulary_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';

void main() {
  Future<void> pumpFlow(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: VocabularyStudyFlow(
            settings: const SettingsModel(),
            repository: null,
            onBack: () {},
            onProgressChanged: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> revealAndTap(WidgetTester tester, Finder target) async {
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
      find.byKey(const ValueKey<String>('quiz-direction-meaning')),
    );
    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-start')),
    );
  }

  VocabularyItem currentTarget(WidgetTester tester) {
    final Text prompt = tester.widget<Text>(
      find.byKey(const ValueKey<String>('quiz-prompt')),
    );
    return QFlowCorpus.vocabulary.firstWhere(
      (VocabularyItem item) => item.word == prompt.data,
    );
  }

  testWidgets(
    'result recap shows questions, wrong answers, and accuracy by mode',
    (WidgetTester tester) async {
      await pumpFlow(tester);
      await startQuiz(tester);

      final VocabularyItem missed = currentTarget(tester);
      final Finder options = find.byWidgetPredicate(
        (Widget widget) =>
            widget is OutlinedButton &&
            widget.key is ValueKey<String> &&
            (widget.key! as ValueKey<String>).value.startsWith('quiz-option-'),
      );
      final Key correctKey = ValueKey<String>('quiz-option-${missed.id}');
      final Key wrongKey = tester
          .widgetList<OutlinedButton>(options)
          .map((OutlinedButton button) => button.key!)
          .firstWhere((Key key) => key != correctKey);
      await revealAndTap(tester, find.byKey(wrongKey));
      await revealAndTap(
        tester,
        find.byKey(const ValueKey<String>('quiz-next')),
      );

      for (int i = 2; i <= 8; i++) {
        final VocabularyItem item = currentTarget(tester);
        await revealAndTap(
          tester,
          find.byKey(ValueKey<String>('quiz-option-${item.id}')),
        );
        await revealAndTap(
          tester,
          find.byKey(const ValueKey<String>('quiz-next')),
        );
      }

      expect(find.text('Hasil latihan'), findsOneWidget);
      final Finder card = find.byKey(
        const ValueKey<String>('vocab-mode-recap-card'),
      );
      expect(card, findsOneWidget);
      expect(find.text('Rekap per mode latihan'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('vocab-mode-recap-meaningToWord')),
        findsOneWidget,
      );
      expect(find.text('Arti → Arab · 7/8 benar'), findsOneWidget);
      final Text total = tester.widget<Text>(
        find.byKey(const ValueKey<String>('vocab-mode-recap-total')),
      );
      expect(total.data, '1 mode · 8 soal · 1 salah');
      final Text detail = tester.widget<Text>(
        find.byKey(
          const ValueKey<String>('vocab-mode-recap-detail-meaningToWord'),
        ),
      );
      expect(detail.data, '8 soal · 1 salah · 88% akurasi');
    },
  );

  testWidgets('weakest mode action restarts a deterministic mode quiz', (
    WidgetTester tester,
  ) async {
    await pumpFlow(tester);
    await startQuiz(tester);

    final VocabularyItem missed = currentTarget(tester);
    final Finder options = find.byWidgetPredicate(
      (Widget widget) =>
          widget is OutlinedButton &&
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith('quiz-option-'),
    );
    final Key correctKey = ValueKey<String>('quiz-option-${missed.id}');
    final Key wrongKey = tester
        .widgetList<OutlinedButton>(options)
        .map((OutlinedButton button) => button.key!)
        .firstWhere((Key key) => key != correctKey);
    await revealAndTap(tester, find.byKey(wrongKey));
    await revealAndTap(tester, find.byKey(const ValueKey<String>('quiz-next')));
    for (int i = 2; i <= 8; i++) {
      final VocabularyItem item = currentTarget(tester);
      await revealAndTap(
        tester,
        find.byKey(ValueKey<String>('quiz-option-${item.id}')),
      );
      await revealAndTap(
        tester,
        find.byKey(const ValueKey<String>('quiz-next')),
      );
    }

    final Finder retry = find.byKey(
      const ValueKey<String>('vocab-retry-weak-mode'),
    );
    expect(retry, findsOneWidget);
    expect(find.text('Latih ulang mode Arti → Arab'), findsOneWidget);
    await revealAndTap(tester, retry);

    expect(find.textContaining('Soal 1 / 8'), findsOneWidget);
    expect(find.text('Uji ingatan kata'), findsOneWidget);
    expect(find.text('Hasil latihan'), findsNothing);
  });
}
