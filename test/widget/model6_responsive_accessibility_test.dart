import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/home_screen.dart';
import 'package:q_flow/presentation/pages/quran_mushaf_page.dart';
import 'package:q_flow/presentation/pages/review_hub_screen.dart';
import 'package:q_flow/presentation/pages/settings_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/main_scaffold.dart';
import 'package:sqflite/sqflite.dart';

import 'db_test_utils.dart';

/// Uji responsivitas & bebas overflow Model 6 pada 320 px, 392 px, dan
/// skala teks 200% lintas tema Sunlit Sand (terang) & Basalt Night (gelap).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late QuranCorpusRepository corpus;

  setUp(() async {
    db = await openTestDatabase();
    corpus = QuranCorpusRepository(db: db);
    await corpus.initialize();
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> pumpSurface(
    WidgetTester tester, {
    required Size size,
    required double textScale,
    required ThemeData theme,
    required Widget child,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        builder: (BuildContext context, Widget? content) {
          return MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: content!,
          );
        },
        home: child,
      ),
    );
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 350)),
    );
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets(
    'MainScaffold + Home bebas overflow pada 320px @200% (Sunlit Sand & Basalt Night)',
    (WidgetTester tester) async {
      for (final ThemeData theme in <ThemeData>[
        QFlowTheme.light,
        QFlowTheme.dark,
      ]) {
        await pumpSurface(
          tester,
          size: const Size(320, 720),
          textScale: 2.0,
          theme: theme,
          child: const MainScaffold(db: null),
        );
        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const ValueKey<String>('main-nav-capsule')),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey<String>('home-model6-hero')),
          180,
          scrollable: find.byType(Scrollable).first,
        );
        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const ValueKey<String>('home-model6-hero')),
          findsOneWidget,
        );
      }
    },
  );

  testWidgets(
    'QuranMushafPage Lembaran & Fokus bebas overflow pada 320px dan 392px @200%',
    (WidgetTester tester) async {
      for (final Size size in const <Size>[Size(320, 740), Size(392, 828)]) {
        for (final QuranMushafMode mode in QuranMushafMode.values) {
          await pumpSurface(
            tester,
            size: size,
            textScale: 2.0,
            theme: mode == QuranMushafMode.flow
                ? QFlowTheme.light
                : QFlowTheme.dark,
            child: QuranMushafPage(
              db: db,
              settings: const SettingsModel(showTranslation: true),
              corpus: corpus,
              initialMode: mode,
              initialSurah: 1,
            ),
          );
          expect(
            tester.takeException(),
            isNull,
            reason: 'Overflow pada ${size.width}px mode=${mode.name}',
          );
        }
      }
    },
  );

  testWidgets(
    'SettingsScreen & ReviewHubScreen bebas overflow pada 320px @200%',
    (WidgetTester tester) async {
      await pumpSurface(
        tester,
        size: const Size(320, 740),
        textScale: 2.0,
        theme: QFlowTheme.light,
        child: SettingsScreen(db: db),
      );
      expect(tester.takeException(), isNull);

      await pumpSurface(
        tester,
        size: const Size(320, 740),
        textScale: 2.0,
        theme: QFlowTheme.dark,
        child: Scaffold(body: ReviewHubScreen(db: db)),
      );
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey<String>('review-hub')), findsOneWidget);
    },
  );

  testWidgets('HomeScreen bebas overflow pada 392px @100% dan 320px @200%', (
    WidgetTester tester,
  ) async {
    await pumpSurface(
      tester,
      size: const Size(392, 828),
      textScale: 1.0,
      theme: QFlowTheme.light,
      child: HomeScreen(db: db),
    );
    expect(tester.takeException(), isNull);

    await pumpSurface(
      tester,
      size: const Size(320, 740),
      textScale: 2.0,
      theme: QFlowTheme.dark,
      child: HomeScreen(db: db),
    );
    expect(tester.takeException(), isNull);
  });
}
