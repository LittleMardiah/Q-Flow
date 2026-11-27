import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/domain/usecases/vocabulary_deck_filter.dart';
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

  VocabularyItem currentTarget(WidgetTester tester) {
    final Text prompt = tester.widget<Text>(
      find.byKey(const ValueKey<String>('quiz-prompt')),
    );
    return QFlowCorpus.vocabulary.firstWhere(
      (VocabularyItem item) => item.arabic == prompt.data,
    );
  }

  Finder firstOption() {
    return find
        .byWidgetPredicate(
          (Widget widget) =>
              widget is OutlinedButton &&
              widget.key is ValueKey<String> &&
              (widget.key! as ValueKey<String>).value.startsWith(
                'quiz-option-',
              ),
        )
        .first;
  }

  Finder wrongOption() {
    return find.byWidgetPredicate((Widget widget) {
      if (widget.runtimeType.toString() != '_QuizOptionButton') {
        return false;
      }
      return (widget as dynamic).isTarget == false;
    }).first;
  }

  testWidgets('results show correct/total per normalized root family', (
    WidgetTester tester,
  ) async {
    await pumpFlow(tester);
    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-start')),
    );

    final Map<String, int> correctByRoot = <String, int>{};
    final Map<String, int> totalByRoot = <String, int>{};
    for (int i = 1; i <= 8; i++) {
      final VocabularyItem item = currentTarget(tester);
      if (item.hasRoot) {
        final String root = VocabularyItem.normalizeRoot(item.root);
        totalByRoot.update(root, (int value) => value + 1, ifAbsent: () => 1);
      }
      await revealAndTap(tester, firstOption());
      final bool correct = find.textContaining('Benar —').evaluate().isNotEmpty;
      if (correct && item.hasRoot) {
        final String root = VocabularyItem.normalizeRoot(item.root);
        correctByRoot.update(root, (int value) => value + 1, ifAbsent: () => 1);
      }
      await revealAndTap(
        tester,
        find.byKey(const ValueKey<String>('quiz-next')),
      );
    }

    expect(find.text('Hasil latihan'), findsOneWidget);
    final Finder recap = find.byKey(
      const ValueKey<String>('vocab-root-recap-card'),
    );
    await tester.scrollUntilVisible(
      recap,
      260,
      scrollable: find.byType(Scrollable).first,
    );
    expect(recap, findsOneWidget);
    expect(find.text('Rekap per akar kata'), findsOneWidget);
    for (final MapEntry<String, int> entry in totalByRoot.entries) {
      final int correct = correctByRoot[entry.key] ?? 0;
      expect(
        find.byKey(ValueKey<String>('vocab-root-recap-${entry.key}')),
        findsOneWidget,
        reason: 'akar ${entry.key} harus tampil pada rekap',
      );
      expect(
        find.text('${entry.key} · $correct/${entry.value} benar'),
        findsOneWidget,
        reason: 'rekap ${entry.key} harus memakai benar/total sesi nyata',
      );
      final Finder answers = find.byKey(
        ValueKey<String>('vocab-root-recap-answers-${entry.key}'),
      );
      expect(answers, findsOneWidget);
      expect(
        tester.widget<Text>(answers).data,
        '$correct benar · ${entry.value - correct} salah',
        reason: 'rekap ${entry.key} harus memisahkan jumlah benar dan salah',
      );
    }
  });

  testWidgets('root recap shows accuracy and wrong count per root', (
    WidgetTester tester,
  ) async {
    await pumpFlow(tester);
    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-mode-root')),
    );
    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-start')),
    );

    final List<String> rootOrder = <String>[];
    final Map<String, int> totalByRoot = <String, int>{};
    for (int i = 1; i <= 8; i++) {
      await revealAndTap(tester, wrongOption());
      final String feedback = tester
          .widget<Text>(find.textContaining('Belum tepat — akar: '))
          .data!;
      const String prefix = 'Belum tepat — akar: ';
      final String root = VocabularyItem.normalizeRoot(
        feedback.substring(prefix.length),
      );
      if (!rootOrder.contains(root)) {
        rootOrder.add(root);
      }
      totalByRoot.update(root, (int value) => value + 1, ifAbsent: () => 1);
      await revealAndTap(
        tester,
        find.byKey(const ValueKey<String>('quiz-next')),
      );
    }

    final Finder recap = find.byKey(
      const ValueKey<String>('vocab-root-recap-card'),
    );
    await tester.scrollUntilVisible(
      recap,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(recap, findsOneWidget);
    expect(
      find.text('${rootOrder.length} akar · 8 soal · 8 salah'),
      findsOneWidget,
    );
    for (final String root in rootOrder) {
      final int total = totalByRoot[root]!;
      final Finder detail = find.byKey(
        ValueKey<String>('vocab-root-recap-detail-$root'),
      );
      expect(detail, findsOneWidget);
      expect(
        tester.widget<Text>(detail).data,
        '$total soal · $total salah · 0% akurasi',
        reason: 'rekap $root harus memuat soal, salah, dan akurasi',
      );
    }
    expect(
      find.text(
        'Urutan mengikuti kemunculan soal · akar terlemah: salah terbanyak, '
        'lalu rasio terendah.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('weakest root starts a focused retry with the active mode', (
    WidgetTester tester,
  ) async {
    await pumpFlow(tester);
    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-mode-root')),
    );
    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-start')),
    );

    // Sengaja salah pada seluruh soal agar setiap akar pada sesi menjadi
    // kandidat lemah tanpa bergantung pada undian teks Arab duplikat.
    for (int i = 1; i <= 8; i++) {
      await revealAndTap(tester, wrongOption());
      expect(find.textContaining('Belum tepat — akar: '), findsOneWidget);
      await revealAndTap(
        tester,
        find.byKey(const ValueKey<String>('quiz-next')),
      );
    }

    expect(find.text('Hasil latihan'), findsOneWidget);
    final Finder retry = find.byKey(
      const ValueKey<String>('vocab-retry-weak-root'),
    );
    await tester.scrollUntilVisible(
      retry,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(retry, findsOneWidget);
    final String label = tester
        .widget<Text>(
          find.descendant(
            of: retry,
            matching: find.textContaining('Latih ulang akar '),
          ),
        )
        .data!;
    const String prefix = 'Latih ulang akar ';
    final String root = label.substring(prefix.length);
    expect(root, isNotEmpty);

    await revealAndTap(tester, retry);
    final Text progress = tester.widget<Text>(find.textContaining('Soal 1 / '));
    final int total = int.parse(
      RegExp(r'Soal 1 / (\d+)').firstMatch(progress.data!)!.group(1)!,
    );
    expect(total, greaterThan(0));
    expect(total, lessThanOrEqualTo(8));

    await revealAndTap(tester, wrongOption());
    final String feedback = tester
        .widget<Text>(find.textContaining('Belum tepat — akar: '))
        .data!;
    const String feedbackPrefix = 'Belum tepat — akar: ';
    expect(
      VocabularyItem.normalizeRoot(feedback.substring(feedbackPrefix.length)),
      root,
      reason: 'kuis ulang harus fokus pada akar terlemah yang sama',
    );
  });

  testWidgets('each root row exposes counts and starts a quick retry', (
    WidgetTester tester,
  ) async {
    await pumpFlow(tester);
    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-mode-root')),
    );
    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-start')),
    );

    final List<String> rootOrder = <String>[];
    final Map<String, int> totalByRoot = <String, int>{};
    for (int i = 1; i <= 8; i++) {
      await revealAndTap(tester, wrongOption());
      final String feedback = tester
          .widget<Text>(find.textContaining('Belum tepat — akar: '))
          .data!;
      const String prefix = 'Belum tepat — akar: ';
      final String root = VocabularyItem.normalizeRoot(
        feedback.substring(prefix.length),
      );
      if (!rootOrder.contains(root)) {
        rootOrder.add(root);
      }
      totalByRoot.update(root, (int value) => value + 1, ifAbsent: () => 1);
      await revealAndTap(
        tester,
        find.byKey(const ValueKey<String>('quiz-next')),
      );
    }

    final Finder recap = find.byKey(
      const ValueKey<String>('vocab-root-recap-card'),
    );
    await tester.scrollUntilVisible(
      recap,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(recap, findsOneWidget);
    for (final String root in rootOrder) {
      final Finder answers = find.byKey(
        ValueKey<String>('vocab-root-recap-answers-$root'),
      );
      expect(answers, findsOneWidget);
      expect(
        tester.widget<Text>(answers).data,
        '0 benar · ${totalByRoot[root]} salah',
      );
      expect(
        find.byKey(ValueKey<String>('vocab-root-retry-$root')),
        findsOneWidget,
      );
    }

    final String targetRoot = rootOrder.first;
    final Finder retry = find.byKey(
      ValueKey<String>('vocab-root-retry-$targetRoot'),
    );
    await tester.scrollUntilVisible(
      retry,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await revealAndTap(tester, retry);

    final Text progress = tester.widget<Text>(find.textContaining('Soal 1 / '));
    final int total = int.parse(
      RegExp(r'Soal 1 / (\d+)').firstMatch(progress.data!)!.group(1)!,
    );
    expect(total, greaterThan(0));
    expect(total, lessThanOrEqualTo(8));

    await revealAndTap(tester, wrongOption());
    final String feedback = tester
        .widget<Text>(find.textContaining('Belum tepat — akar: '))
        .data!;
    const String prefix = 'Belum tepat — akar: ';
    expect(
      VocabularyItem.normalizeRoot(feedback.substring(prefix.length)),
      targetRoot,
      reason: 'aksi ulang cepat harus fokus pada akar baris tersebut',
    );
  });

  testWidgets('root recap opens the exact-family deck', (
    WidgetTester tester,
  ) async {
    await pumpFlow(tester);
    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-mode-root')),
    );
    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-start')),
    );

    final List<String> rootOrder = <String>[];
    for (int i = 1; i <= 8; i++) {
      await revealAndTap(tester, wrongOption());
      final String feedback = tester
          .widget<Text>(find.textContaining('Belum tepat — akar: '))
          .data!;
      const String prefix = 'Belum tepat — akar: ';
      final String root = VocabularyItem.normalizeRoot(
        feedback.substring(prefix.length),
      );
      if (!rootOrder.contains(root)) {
        rootOrder.add(root);
      }
      await revealAndTap(
        tester,
        find.byKey(const ValueKey<String>('quiz-next')),
      );
    }

    final String targetRoot = rootOrder.first;
    final int familyCount = VocabularyDeckFilter.forRoot(targetRoot)
        .apply(QFlowCorpus.vocabulary)
        .length;
    final Finder viewDeck = find.byKey(
      ValueKey<String>('vocab-root-view-deck-$targetRoot'),
    );
    await tester.scrollUntilVisible(
      viewDeck,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.descendant(
        of: viewDeck,
        matching: find.text('Lihat di deck ($familyCount)'),
      ),
      findsOneWidget,
    );
    await revealAndTap(tester, viewDeck);

    expect(find.text('Hasil latihan'), findsNothing);
    expect(find.text('DECK VOCABULARY'), findsOneWidget);
    expect(find.text('$familyCount kata cocok'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey<String>('vocab-search-field')),
          )
          .controller
          ?.text,
      targetRoot,
    );
  });
}
