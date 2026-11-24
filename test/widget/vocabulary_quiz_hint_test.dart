import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/domain/usecases/vocabulary_quiz_hint.dart';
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
      find.byKey(const ValueKey<String>('quiz-start')),
    );
    expect(find.byKey(const ValueKey<String>('quiz-prompt')), findsOneWidget);
  }

  VocabularyItem currentTarget(WidgetTester tester) {
    final Text prompt = tester.widget<Text>(
      find.byKey(const ValueKey<String>('quiz-prompt')),
    );
    return QFlowCorpus.vocabulary.firstWhere(
      (VocabularyItem item) => item.arabic == prompt.data,
    );
  }

  testWidgets('hint is hidden by default, opens per question, resets on next', (
    WidgetTester tester,
  ) async {
    await pumpFlow(tester);
    await startQuiz(tester);

    final VocabularyItem target = currentTarget(tester);
    final VocabularyQuizHint hint = VocabularyQuizHint(item: target);
    expect(hint.hasRoot, isTrue);

    expect(
      find.byKey(const ValueKey<String>('quiz-root-hint-toggle')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('quiz-root-hint')), findsNothing);
    expect(find.text('Kategori: ${target.category}'), findsNothing);
    expect(find.text('Akar kata: ${target.root}'), findsNothing);

    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-root-hint-toggle')),
    );
    expect(
      find.byKey(const ValueKey<String>('quiz-root-hint')),
      findsOneWidget,
    );
    expect(find.text('Akar kata: ${target.root}'), findsOneWidget);
    expect(find.text('Kategori: ${target.category}'), findsOneWidget);

    await revealAndTap(
      tester,
      find.byKey(ValueKey<String>('quiz-option-${target.id}')),
    );
    expect(find.text('Benar — ${target.word}'), findsOneWidget);
    // Petunjuk tetap terlihat selama umpan balik soal yang sama.
    expect(
      find.byKey(const ValueKey<String>('quiz-root-hint')),
      findsOneWidget,
    );

    await revealAndTap(tester, find.byKey(const ValueKey<String>('quiz-next')));

    expect(find.byKey(const ValueKey<String>('quiz-root-hint')), findsNothing);
    expect(find.text('Petunjuk akar & kategori'), findsOneWidget);
    expect(find.text('Sembunyikan petunjuk akar & kategori'), findsNothing);
  });

  testWidgets('reverse mode also gates root and category behind the hint', (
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

    expect(find.byKey(const ValueKey<String>('quiz-root-hint')), findsNothing);
    expect(find.text('Kategori: ${target.category}'), findsNothing);

    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-root-hint-toggle')),
    );
    expect(find.text('Akar kata: ${target.root}'), findsOneWidget);
    expect(find.text('Kategori: ${target.category}'), findsOneWidget);
  });

  testWidgets('root quiz never exposes the hint toggle', (
    WidgetTester tester,
  ) async {
    await pumpFlow(tester);
    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-mode-root')),
    );
    await startQuiz(tester);

    expect(
      find.byKey(const ValueKey<String>('quiz-root-hint-toggle')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey<String>('quiz-root-hint')), findsNothing);
  });
}
