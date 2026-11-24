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

  Finder count(String value) => find.text(value);

  testWidgets('category and compact root filters update the visible count', (
    WidgetTester tester,
  ) async {
    await pumpFlow(tester);

    expect(
      find.byKey(const ValueKey<String>('vocab-result-count')),
      findsOneWidget,
    );
    expect(count('200 kata cocok'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('vocab-filter-reset')),
      findsNothing,
    );

    final Finder keluarga = find.byKey(
      const ValueKey<String>('vocab-category-Keluarga'),
    );
    await tester.ensureVisible(keluarga);
    await tester.pumpAndSettle();
    await tester.tap(keluarga);
    await tester.pumpAndSettle();

    expect(count('17 kata cocok'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('vocab-filter-reset')),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField), 'أبو');
    await tester.pumpAndSettle();

    expect(count('1 kata cocok'), findsOneWidget);
    expect(find.text('Ayah'), findsOneWidget);
    expect(find.text('Ibu'), findsNothing);

    final Finder reset = find.byKey(
      const ValueKey<String>('vocab-filter-reset'),
    );
    await tester.ensureVisible(reset);
    await tester.pumpAndSettle();
    await tester.tap(reset);
    await tester.pumpAndSettle();

    expect(count('200 kata cocok'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('vocab-filter-reset')),
      findsNothing,
    );
  });

  testWidgets('compact Arabic root finds the same words as spaced root', (
    WidgetTester tester,
  ) async {
    await pumpFlow(tester);

    await tester.enterText(find.byType(TextField), 'كتب');
    await tester.pumpAndSettle();
    expect(count('8 kata cocok'), findsOneWidget);
    expect(find.text('Menulis'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'ك ت ب');
    await tester.pumpAndSettle();
    expect(count('4 kata cocok'), findsOneWidget);
    expect(find.text('Menulis'), findsOneWidget);
  });
}
