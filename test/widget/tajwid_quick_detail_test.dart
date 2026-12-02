import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/presentation/widgets/quran_study_widgets.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';

const QuranVerse _qalqalahVerse = QuranVerse(
  id: 'uji-qalqalah',
  juz: 30,
  surah: 'Al-Ikhlas',
  surahNumber: 112,
  ayah: 1,
  arabic: 'قُلْ هُوَ اللَّهُ أَحَدٌ',
  tajwidMarkup: '[qalqalah]قُلْ هُوَ اللَّهُ أَحَدٌ[/qalqalah]',
  translation: 'Katakanlah, Dialah Allah Yang Maha Esa.',
);

Widget _app(Widget child, {TextScaler? textScaler}) {
  return MaterialApp(
    theme: QFlowTheme.light,
    builder: (BuildContext context, Widget? widget) {
      final MediaQueryData data = MediaQuery.of(context);
      return MediaQuery(
        data: textScaler == null ? data : data.copyWith(textScaler: textScaler),
        child: widget!,
      );
    },
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TajwidRuleDetail', () {
    test(
      'maps every colored rule to a law, palette color, and reading tip',
      () {
        for (final TajwidRule rule in TajwidRule.values) {
          final TajwidRuleDetail? detail = TajwidRuleDetail.forRule(rule);
          if (rule == TajwidRule.none) {
            expect(detail, isNull);
            continue;
          }
          expect(detail, isNotNull, reason: '$rule harus punya detail');
          expect(detail!.law.trim(), isNotEmpty);
          expect(detail.colorName.trim(), isNotEmpty);
          expect(detail.readingTip.trim(), isNotEmpty);
        }
        expect(TajwidRuleDetail.forRule(TajwidRule.ikhfa)!.colorName, 'merah');
        expect(
          TajwidRuleDetail.forRule(TajwidRule.qalqalah)!.colorName,
          'hijau',
        );
        expect(
          TajwidRuleDetail.forRule(TajwidRule.idghamBighunnah)!.colorName,
          'ungu',
        );
      },
    );
  });

  testWidgets('tapping a colored cluster shows a non-intrusive quick detail', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const QuranArabicText(
          verse: _qalqalahVerse,
          showTajwid: true,
          fontSize: 30,
        ),
      ),
    );

    await tester.tapOnText(find.textRange.ofSubstring('أَحَدٌ'));
    await tester.pump();

    expect(
      find.byKey(const ValueKey<String>('tajwid-quick-detail')),
      findsOneWidget,
    );
    expect(find.textContaining('Qalqalah (hijau)'), findsOneWidget);
    expect(find.textContaining('Pantulkan huruf qalqalah'), findsOneWidget);
    // SnackBar, bukan kartu/dialog baru: tata letak ayat tidak bergeser.
    expect(find.byType(Dialog), findsNothing);
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('Mode Tes hides colors and never leaks law names on tap', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const QuranArabicText(
          verse: _qalqalahVerse,
          showTajwid: false,
          tajwidDetailEnabled: false,
          fontSize: 30,
        ),
      ),
    );

    await tester.tapOnText(find.textRange.ofSubstring('أَحَدٌ'));
    await tester.pump();

    expect(
      find.byKey(const ValueKey<String>('tajwid-quick-detail')),
      findsNothing,
    );
    expect(find.textContaining('Qalqalah'), findsNothing);
    expect(find.textContaining('Tajwid Kilat'), findsNothing);
  });

  testWidgets('disabled detail keeps colored text silent (defense in depth)', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const QuranArabicText(
          verse: _qalqalahVerse,
          showTajwid: true,
          tajwidDetailEnabled: false,
          fontSize: 30,
        ),
      ),
    );

    await tester.tapOnText(find.textRange.ofSubstring('أَحَدٌ'));
    await tester.pump();

    expect(
      find.byKey(const ValueKey<String>('tajwid-quick-detail')),
      findsNothing,
    );
  });

  testWidgets('quick detail stays readable at 320 px and 200% text scale', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      _app(
        const QuranArabicText(
          verse: _qalqalahVerse,
          showTajwid: true,
          fontSize: 26,
        ),
        textScaler: const TextScaler.linear(2.0),
      ),
    );

    await tester.tapOnText(find.textRange.ofSubstring('أَحَدٌ'));
    await tester.pump();

    expect(
      find.byKey(const ValueKey<String>('tajwid-quick-detail')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
