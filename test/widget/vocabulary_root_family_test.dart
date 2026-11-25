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

  VocabularyItem item(String id) =>
      QFlowCorpus.vocabulary.firstWhere((VocabularyItem item) => item.id == id);

  int rootCount(String root) =>
      VocabularyDeckFilter.forRoot(root).apply(QFlowCorpus.vocabulary).length;

  testWidgets('card action applies exact root filter and resets category', (
    WidgetTester tester,
  ) async {
    await pumpFlow(tester);
    final VocabularyItem target = item('vocab-3');
    final int count = rootCount(target.root);
    expect(count, 4);

    final Finder category = find.byKey(
      const ValueKey<String>('vocab-category-Kegiatan'),
    );
    await tester.ensureVisible(category);
    await tester.tap(category);
    await tester.pumpAndSettle();

    final Finder rootAction = find.byKey(
      ValueKey<String>('vocab-root-search-${target.id}'),
    );
    await tester.scrollUntilVisible(
      rootAction,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(rootAction);
    await tester.pumpAndSettle();
    await tester.tap(rootAction);
    await tester.pumpAndSettle();

    expect(
      find.text('$count kata seakar akar ${target.root}.'),
      findsOneWidget,
    );
    final Finder searchField = find.byKey(
      const ValueKey<String>('vocab-search-field'),
    );
    await tester.scrollUntilVisible(
      searchField,
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    final TextField field = tester.widget<TextField>(searchField);
    expect(field.controller!.text, target.root);
    expect(
      tester
          .widget<ChoiceChip>(
            find.byKey(const ValueKey<String>('vocab-category-Semua')),
          )
          .selected,
      isTrue,
    );
    expect(find.text('$count kata cocok'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('vocab-filter-reset')),
      findsOneWidget,
    );
  });

  testWidgets('detail action applies the same root family filter', (
    WidgetTester tester,
  ) async {
    await pumpFlow(tester);
    final VocabularyItem target = item('vocab-1');
    final Finder word = find.text(target.word);
    await tester.scrollUntilVisible(
      word,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(word);
    await tester.pumpAndSettle();

    final Finder detailAction = find.byKey(
      ValueKey<String>('vocab-root-search-detail-${target.id}'),
    );
    expect(detailAction, findsOneWidget);
    await tester.ensureVisible(detailAction);
    await tester.tap(detailAction);
    await tester.pumpAndSettle();

    final TextField field = tester.widget<TextField>(
      find.byKey(const ValueKey<String>('vocab-search-field')),
    );
    expect(field.controller!.text, target.root);
    expect(find.text('${rootCount(target.root)} kata cocok'), findsOneWidget);
  });
}
