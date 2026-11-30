import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/quran_study_widgets.dart';

const List<TajwidRule> _rules = <TajwidRule>[
  TajwidRule.ikhfa,
  TajwidRule.ikhfaSyafawi,
  TajwidRule.qalqalah,
  TajwidRule.idghamBighunnah,
  TajwidRule.idgham,
  TajwidRule.iqlab,
  TajwidRule.mad,
  TajwidRule.madBadal,
  TajwidRule.madMunfasil,
  TajwidRule.izharHalqi,
  TajwidRule.ghunnah,
];

const List<String> _laws = <String>[
  'Ikhfa',
  'Ikhfa Syafawi',
  'Qalqalah',
  'Idgham Bighunnah',
  'Idgham Bilaghunnah',
  'Iqlab',
  'Mad Thabi’i',
  'Mad Lazim',
  'Mad Badal',
  'Mad Munfasil',
  'Izhar Halqi',
  'Ghunnah',
];

double _contrast(Color a, Color b) {
  final double la = a.computeLuminance();
  final double lb = b.computeLuminance();
  final double hi = la > lb ? la : lb;
  final double lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

Color _over(Color foreground, Color background, double alpha) {
  return Color.alphaBlend(foreground.withValues(alpha: alpha), background);
}

void main() {
  for (final MapEntry<String, ThemeData> entry in <String, ThemeData>{
    'terang': QFlowTheme.light,
    'gelap': QFlowTheme.dark,
  }.entries) {
    test('palet tajwid ${entry.key} >= 4.5:1 pada teks, chip, dan lencana', () {
      final ColorScheme scheme = entry.value.colorScheme;
      for (final TajwidRule rule in _rules) {
        final Color color = TajwidPalette.colorFor(scheme, rule);
        for (final double alpha in <double>[0, 0.06, 0.10]) {
          final Color background = alpha == 0
              ? scheme.surface
              : _over(color, scheme.surface, alpha);
          expect(
            _contrast(color, background),
            greaterThanOrEqualTo(4.5),
            reason:
                '${rule.name} alpha $alpha gagal di tema ${entry.key}: '
                '${_contrast(color, background).toStringAsFixed(2)}:1',
          );
        }
      }
    });

    test('label hukum ${entry.key} memakai warna palet yang sama', () {
      final ColorScheme scheme = entry.value.colorScheme;
      for (final String law in _laws) {
        final TajwidRule rule = TajwidPalette.ruleForLaw(law);
        expect(
          rule,
          isNot(TajwidRule.none),
          reason: 'label $law tidak dipetakan',
        );
        expect(
          TajwidPalette.colorForLaw(scheme, law),
          TajwidPalette.colorFor(scheme, rule),
          reason: 'chip/lencana $law tidak konsisten',
        );
        expect(
          _contrast(
            TajwidPalette.colorForLaw(scheme, law),
            _over(TajwidPalette.colorForLaw(scheme, law), scheme.surface, 0.10),
          ),
          greaterThanOrEqualTo(4.5),
          reason: 'chip $law gagal kontras di tema ${entry.key}',
        );
      }
    });
  }

  testWidgets('teks Arab 320 px tetap terbaca di tema terang dan gelap', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    const QuranVerse verse = QuranVerse(
      id: 'test:contrast',
      juz: 1,
      surah: 'Test',
      ayah: 1,
      arabic: 'طِبَاقًا ۖ مَّا',
      translation: 'Test',
      tajwidMarkup: '[idgham_bighunnah]طِبَاقًا ۖ مَّا[/idgham_bighunnah]',
    );

    for (final ThemeData theme in <ThemeData>[
      QFlowTheme.light,
      QFlowTheme.dark,
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(12),
              child: QuranArabicText(
                verse: verse,
                showTajwid: true,
                fontSize: 30,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final RichText rich = tester.widget<RichText>(
        find.descendant(
          of: find.byType(QuranArabicText),
          matching: find.byType(RichText),
        ),
      );
      final List<TextSpan> leaves = <TextSpan>[];
      void collect(InlineSpan span) {
        if (span is! TextSpan) return;
        if (span.children == null || span.children!.isEmpty) {
          if (span.text != null) leaves.add(span);
          return;
        }
        for (final InlineSpan child in span.children!) {
          collect(child);
        }
      }

      collect(rich.text);
      expect(leaves.map((TextSpan span) => span.text).join(), verse.arabic);
      final Color expected = TajwidPalette.colorFor(
        theme.colorScheme,
        TajwidRule.idghamBighunnah,
      );
      expect(
        leaves.where((TextSpan span) => span.style?.color == expected),
        hasLength(2),
      );
    }
  });
}
