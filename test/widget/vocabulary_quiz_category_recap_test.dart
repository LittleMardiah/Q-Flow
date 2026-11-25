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

  testWidgets('results group correct/total per category for a perfect quiz', (
    WidgetTester tester,
  ) async {
    await pumpFlow(tester);
    await startQuiz(tester);

    final Set<String> categories = <String>{};
    for (int i = 1; i <= 8; i++) {
      final VocabularyItem item = currentTarget(tester);
      categories.add(item.category);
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
    expect(
      find.byKey(const ValueKey<String>('vocab-recap-card')),
      findsOneWidget,
    );
    expect(find.text('Rekap per kategori'), findsOneWidget);
    expect(find.text('Jenis latihan: Arti → Arab'), findsOneWidget);
    for (final String category in categories) {
      expect(
        find.byKey(ValueKey<String>('vocab-recap-$category')),
        findsOneWidget,
        reason: 'kategori $category harus muncul pada rekap',
      );
    }
    expect(find.text('Semua kategori pada sesi ini benar.'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('vocab-retry-weak-category')),
      findsNothing,
      reason:
          'aksi fokus hanya tersedia saat ada kategori yang perlu diperkuat',
    );

    // Rekap tidak menggantikan ulang latihan dan daftar kata salah.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey<String>('quiz-restart')),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const ValueKey<String>('quiz-restart')), findsOneWidget);
  });

  testWidgets('category recap shows accuracy and wrong count per category', (
    WidgetTester tester,
  ) async {
    await pumpFlow(tester);
    await startQuiz(tester);

    final Set<String> categories = <String>{};
    for (int i = 1; i <= 8; i++) {
      final VocabularyItem item = currentTarget(tester);
      categories.add(item.category);
      await revealAndTap(
        tester,
        find.byKey(ValueKey<String>('quiz-option-${item.id}')),
      );
      await revealAndTap(
        tester,
        find.byKey(const ValueKey<String>('quiz-next')),
      );
    }

    expect(
      find.byKey(const ValueKey<String>('vocab-recap-total')),
      findsOneWidget,
    );
    for (final String category in categories) {
      final Text detail = tester.widget<Text>(
        find.byKey(ValueKey<String>('vocab-recap-detail-$category')),
      );
      expect(
        detail.data,
        endsWith('0 salah · 100% akurasi'),
        reason: 'detail akurasi kategori $category harus terlihat',
      );
    }
  });

  testWidgets('a missed answer highlights its category in the recap', (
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

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey<String>('vocab-recap-hint')),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.byKey(ValueKey<String>('vocab-recap-${missed.category}')),
      findsOneWidget,
    );
    expect(
      find.textContaining('Perlu diperkuat: ${missed.category}'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.text('Kata yang salah (1)'),
      80,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Kata yang salah (1)'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(ValueKey<String>('quiz-retry-missed')),
      60,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(ValueKey<String>('quiz-retry-missed')), findsOneWidget);
  });
}
