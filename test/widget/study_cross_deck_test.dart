import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/quran_study_flow.dart';
import 'package:q_flow/presentation/pages/study/tajwid_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';

void main() {
  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
  }

  testWidgets('Quran deep-link starts at the exact verse and hands off', (
    WidgetTester tester,
  ) async {
    String? openedTajwid;
    await tester.pumpWidget(
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: QuranStudyFlow(
            db: null,
            settings: const SettingsModel(),
            repository: null,
            studyDecks: const <StudyDeckEntry>[],
            initialVerseId: 'fatihah-2',
            onBack: () {},
            onProgressChanged: () {},
            onOpenTajwid: (String verseId) => openedTajwid = verseId,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ayat 1 / 1'), findsOneWidget);
    expect(find.text('Al-Fatihah : 2'), findsWidgets);

    await tester.ensureVisible(find.text('Sangat Ingat'));
    await settle(tester);
    await tester.tap(find.text('Sangat Ingat'));
    await settle(tester);

    expect(find.text('Sesi selesai'), findsOneWidget);
    final Finder handoff = find.byKey(
      const ValueKey<String>('quran-open-tajwid'),
    );
    await tester.ensureVisible(handoff);
    await settle(tester);
    await tester.tap(handoff);
    await settle(tester);

    expect(openedTajwid, 'fatihah-2');
  });

  testWidgets('Tajwid active verse can be opened back in Deck Quran', (
    WidgetTester tester,
  ) async {
    String? openedQuran;
    await tester.pumpWidget(
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: TajwidStudyFlow(
            db: null,
            settings: const SettingsModel(),
            initialVerseId: 'baqarah-3',
            onBack: () {},
            onOpenQuran: (String verseId) => openedQuran = verseId,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final Finder handoff = find.text('Buka ayat ini di Deck Quran');
    await tester.scrollUntilVisible(
      handoff,
      260,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(handoff);
    await settle(tester);
    await tester.tap(handoff);
    await settle(tester);

    expect(openedQuran, 'baqarah-3');
  });
}
