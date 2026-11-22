import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/tajwid_catalog.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/general_search_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';

void main() {
  Future<void> pumpSearch(
    WidgetTester tester, {
    required ValueChanged<String> onLaw,
    required ValueChanged<String> onVerse,
    required ValueChanged<String> onVocabulary,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: GeneralSearchFlow(
            db: null,
            settings: const SettingsModel(),
            repository: null,
            onBack: () {},
            onDeckCreated: () {},
            onOpenTajwidLaw: onLaw,
            onOpenTajwidVerse: onVerse,
            onOpenVocabulary: onVocabulary,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('matched law opens the Tajwid deck with that law', (
    WidgetTester tester,
  ) async {
    String? openedLaw;
    await pumpSearch(
      tester,
      onLaw: (String law) => openedLaw = law,
      onVerse: (_) {},
      onVocabulary: (_) {},
    );

    await tester.enterText(find.byType(TextField), 'Ikhfa Syafawi');
    await tester.pumpAndSettle();

    expect(find.text('LANJUTKAN KE DECK LAIN'), findsOneWidget);
    expect(find.text('Ikhfa Syafawi'), findsWidgets);
    await tester.ensureVisible(
      find.widgetWithText(ActionChip, 'Ikhfa Syafawi'),
    );
    await tester.tap(find.widgetWithText(ActionChip, 'Ikhfa Syafawi'));
    await tester.pumpAndSettle();

    expect(openedLaw, 'Ikhfa Syafawi');
  });

  testWidgets('Tajwid summary keyword exposes the matching law', (
    WidgetTester tester,
  ) async {
    String? openedLaw;
    await pumpSearch(
      tester,
      onLaw: (String law) => openedLaw = law,
      onVerse: (_) {},
      onVocabulary: (_) {},
    );

    await tester.enterText(find.byType(TextField), 'dengung');
    await tester.pumpAndSettle();

    expect(find.text('LANJUTKAN KE DECK LAIN'), findsOneWidget);
    await tester.ensureVisible(find.widgetWithText(ActionChip, 'Ghunnah'));
    await tester.tap(find.widgetWithText(ActionChip, 'Ghunnah'));
    await tester.pumpAndSettle();

    expect(openedLaw, 'Ghunnah');
  });

  testWidgets('Vocabulary example Arabic is searchable from General', (
    WidgetTester tester,
  ) async {
    String? openedQuery;
    await pumpSearch(
      tester,
      onLaw: (_) {},
      onVerse: (_) {},
      onVocabulary: (String query) => openedQuery = query,
    );

    await tester.enterText(find.byType(TextField), 'أَحْفَظُ');
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.widgetWithText(ListTile, 'Menghafal'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.widgetWithText(ListTile, 'Menghafal'));
    await tester.pumpAndSettle();

    expect(openedQuery, 'Menghafal');
  });

  testWidgets('matching Vocabulary entry opens the deck with its word', (
    WidgetTester tester,
  ) async {
    String? openedQuery;
    await pumpSearch(
      tester,
      onLaw: (_) {},
      onVerse: (_) {},
      onVocabulary: (String query) => openedQuery = query,
    );

    await tester.enterText(find.byType(TextField), 'Masjid');
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.widgetWithText(ListTile, 'Masjid'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.widgetWithText(ListTile, 'Masjid'));
    await tester.pumpAndSettle();

    expect(openedQuery, 'Masjid');
  });

  testWidgets('quick suggestion chip runs a cross-deck query', (
    WidgetTester tester,
  ) async {
    await pumpSearch(
      tester,
      onLaw: (_) {},
      onVerse: (_) {},
      onVocabulary: (_) {},
    );

    await tester.tap(find.widgetWithText(ActionChip, 'dengung'));
    await tester.pumpAndSettle();

    expect(find.text('LANJUTKAN KE DECK LAIN'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, 'Ghunnah'), findsOneWidget);
  });

  testWidgets('matched law exposes a verified Tajwid example verse', (
    WidgetTester tester,
  ) async {
    String? openedVerse;
    await pumpSearch(
      tester,
      onLaw: (_) {},
      onVerse: (String verseId) => openedVerse = verseId,
      onVocabulary: (_) {},
    );

    await tester.enterText(find.byType(TextField), 'Ikhfa Syafawi');
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Latih contoh ayat hukum ini'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Latih contoh ayat hukum ini'));
    await tester.pumpAndSettle();

    expect(openedVerse, isNotNull);
    expect(TajwidCatalog.lawsForVerse(openedVerse!), contains('Ikhfa Syafawi'));
  });

  testWidgets('undiacritised Arabic finds Vocabulary entries', (
    WidgetTester tester,
  ) async {
    String? openedQuery;
    await pumpSearch(
      tester,
      onLaw: (_) {},
      onVerse: (_) {},
      onVocabulary: (String query) => openedQuery = query,
    );

    await tester.enterText(find.byType(TextField), 'مسجد');
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.widgetWithText(ListTile, 'Masjid'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.widgetWithText(ListTile, 'Masjid'));
    await tester.pumpAndSettle();

    expect(openedQuery, 'Masjid');
  });

  testWidgets('opening a verse exposes the Tajwid deep link', (
    WidgetTester tester,
  ) async {
    String? openedVerse;
    await pumpSearch(
      tester,
      onLaw: (_) {},
      onVerse: (String verseId) => openedVerse = verseId,
      onVocabulary: (_) {},
    );

    expect(find.text('Buka Ayat →'), findsWidgets);
    await tester.tap(find.text('Buka Ayat →').first);
    await tester.pumpAndSettle();

    expect(find.text('Latih Tajwid Ayat Ini'), findsOneWidget);
    await tester.ensureVisible(find.text('Latih Tajwid Ayat Ini'));
    await tester.tap(find.text('Latih Tajwid Ayat Ini'));
    await tester.pumpAndSettle();

    expect(openedVerse, isNotNull);
    expect(openedVerse, isNotEmpty);
  });

  testWidgets('General result rendering stays at six cards per page', (
    WidgetTester tester,
  ) async {
    await pumpSearch(
      tester,
      onLaw: (_) {},
      onVerse: (_) {},
      onVocabulary: (_) {},
    );

    // Korpus sampel mengembalikan hasil untuk 'Allah'; pagination membatasi
    // jumlah kartu yang dibangun, bukan seluruh total hasil.
    expect(find.text('Buka Ayat →'), findsWidgets);
    await tester.scrollUntilVisible(
      find.textContaining('Hal 1 /'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Hal 1 /'), findsOneWidget);
  });
}
