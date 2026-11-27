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

  Finder wrongOption() {
    return find.byWidgetPredicate((Widget widget) {
      if (widget.runtimeType.toString() != '_QuizOptionButton') {
        return false;
      }
      return (widget as dynamic).isTarget == false;
    }).first;
  }

  testWidgets('empty filter shows guidance and never opens a broken quiz', (
    WidgetTester tester,
  ) async {
    await pumpFlow(tester);
    await tester.enterText(
      find.byKey(const ValueKey<String>('vocab-search-field')),
      'zzz-tidak-ada',
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Kosakata tidak ditemukan untuk filter ini.'),
      findsOneWidget,
    );
    final FilledButton start = tester.widget<FilledButton>(
      find.byKey(const ValueKey<String>('quiz-start')),
    );
    expect(
      start.onPressed,
      isNull,
      reason: 'tombol latihan tidak boleh membuka sesi tanpa kandidat',
    );
    expect(find.byKey(const ValueKey<String>('quiz-prompt')), findsNothing);
    expect(find.text('Hasil latihan'), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('vocab-search-field')),
      findsOneWidget,
      reason: 'deck tetap terbuka dan filter dapat diubah lagi',
    );
  });

  testWidgets('rapid repeated retry keeps one fresh quiz and clears hints', (
    WidgetTester tester,
  ) async {
    await pumpFlow(tester);
    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-start')),
    );

    for (int i = 1; i <= 8; i++) {
      await revealAndTap(tester, wrongOption());
      await revealAndTap(
        tester,
        find.byKey(const ValueKey<String>('quiz-next')),
      );
    }

    expect(find.text('Hasil latihan'), findsOneWidget);
    final Finder retry = find.byKey(
      const ValueKey<String>('quiz-retry-missed'),
    );
    await tester.scrollUntilVisible(
      retry,
      260,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(retry);
    await tester.pumpAndSettle();

    // Dua ketukan sebelum frame berikutnya: pemanggilan kedua harus menjadi
    // no-op karena sesi retry baru belum punya jawaban salah.
    await tester.tap(retry);
    await tester.tap(retry);
    await tester.pumpAndSettle();

    expect(find.text('Hasil latihan'), findsNothing);
    expect(find.textContaining('Soal 1 / 8'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('quiz-prompt')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('quiz-next')), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('quiz-retry-missed')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey<String>('quiz-restart')), findsNothing);

    // Sesi retry tetap dapat dijawab normal setelah ketukan berulang.
    await revealAndTap(tester, wrongOption());
    expect(find.textContaining('Soal 1 / 8'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('quiz-next')), findsOneWidget);
  });
}
