import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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

  testWidgets('weakest categories can start a focused deterministic retry', (
    WidgetTester tester,
  ) async {
    await pumpFlow(tester);
    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-start')),
    );

    final Finder optionFinder = find.byWidgetPredicate(
      (Widget widget) =>
          widget is OutlinedButton &&
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith('quiz-option-'),
    );
    // Jawab opsi pertama setiap soal; sesi normal pasti menyisakan kategori
    // lemah dengan peluang sangat tinggi, tanpa bergantung pada pemetaan prompt
    // ke id korpus (dua kata Arab berbagi teks yang sama).
    for (int i = 1; i <= 8; i++) {
      await revealAndTap(tester, optionFinder.first);
      await revealAndTap(
        tester,
        find.byKey(const ValueKey<String>('quiz-next')),
      );
    }

    final Finder retry = find.byKey(
      const ValueKey<String>('vocab-retry-weak-category'),
    );
    await tester.scrollUntilVisible(
      retry,
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(retry, findsOneWidget);
    final String label = tester
        .widget<Text>(find.textContaining('Latih ulang kategori '))
        .data!;
    const String prefix = 'Latih ulang kategori ';
    final String category = label.substring(prefix.length);
    expect(category, isNotEmpty);

    await revealAndTap(tester, retry);
    final Text progress = tester.widget<Text>(find.textContaining('Soal 1 / '));
    final int total = int.parse(
      RegExp(r'Soal 1 / (\d+)').firstMatch(progress.data!)!.group(1)!,
    );
    expect(total, greaterThan(0));
    expect(total, lessThanOrEqualTo(8));

    int focusedAnswers = 0;
    while (find.text('Hasil latihan').evaluate().isEmpty &&
        focusedAnswers < 8) {
      await revealAndTap(tester, optionFinder.first);
      await revealAndTap(
        tester,
        find.byKey(const ValueKey<String>('quiz-next')),
      );
      focusedAnswers++;
    }
    expect(focusedAnswers, total);
    expect(find.text('Hasil latihan'), findsOneWidget);
    expect(
      find.byKey(ValueKey<String>('vocab-recap-$category')),
      findsOneWidget,
      reason: 'sesi fokus hanya menghasilkan kategori terlemah',
    );
    final int recapChips = tester
        .widgetList<Chip>(find.byType(Chip))
        .where(
          (Chip chip) =>
              chip.key is ValueKey<String> &&
              (chip.key! as ValueKey<String>).value.startsWith('vocab-recap-'),
        )
        .length;
    expect(recapChips, 1);
  });
}
