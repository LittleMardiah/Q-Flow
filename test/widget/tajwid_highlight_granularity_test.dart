import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/quran_study_widgets.dart';

const QuranVerse _coarse = QuranVerse(
  id: 'test:coarse',
  juz: 1,
  surah: 'Test',
  surahNumber: 1,
  ayah: 1,
  arabic: 'طِبَاقًا ۖ مَّا',
  translation: 'Test',
  tajwidMarkup: '[idgham_bighunnah]طِبَاقًا ۖ مَّا[/idgham_bighunnah]',
);

Future<List<TextSpan>> _pump(
  WidgetTester tester, {
  required bool showTajwid,
  ThemeData? theme,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? QFlowTheme.light,
      home: Scaffold(
        body: QuranArabicText(
          verse: _coarse,
          showTajwid: showTajwid,
          fontSize: 30,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  final RichText rich = tester.widget<RichText>(
    find.descendant(
      of: find.byType(QuranArabicText),
      matching: find.byType(RichText),
    ),
  );
  return _leaves(rich.text);
}

List<TextSpan> _leaves(InlineSpan span) {
  if (span is! TextSpan) {
    return const <TextSpan>[];
  }
  final List<InlineSpan>? children = span.children;
  if (children == null || children.isEmpty) {
    return span.text == null ? const <TextSpan>[] : <TextSpan>[span];
  }
  return <TextSpan>[for (final InlineSpan child in children) ..._leaves(child)];
}

void main() {
  test('palette follows the Al-Quran Indonesia standard in both themes', () {
    final ColorScheme light = QFlowTheme.light.colorScheme;
    final ColorScheme dark = QFlowTheme.dark.colorScheme;

    expect(
      TajwidPalette.colorFor(light, TajwidRule.ikhfa),
      const Color(0xFFBE1B1B),
    );
    expect(
      TajwidPalette.colorFor(dark, TajwidRule.ikhfa),
      const Color(0xFFFF6B6B),
    );
    expect(
      TajwidPalette.colorFor(light, TajwidRule.ikhfaSyafawi),
      const Color(0xFF4338CA),
    );
    expect(
      TajwidPalette.colorFor(light, TajwidRule.qalqalah),
      const Color(0xFF147236),
    );
    expect(
      TajwidPalette.colorFor(dark, TajwidRule.qalqalah),
      const Color(0xFF4ADE80),
    );
    expect(
      TajwidPalette.colorFor(light, TajwidRule.idghamBighunnah),
      const Color(0xFF7E22CE),
    );
    expect(
      TajwidPalette.colorFor(dark, TajwidRule.idghamBighunnah),
      const Color(0xFFC084FC),
    );
    expect(
      TajwidPalette.colorFor(light, TajwidRule.idgham),
      const Color(0xFF475569),
    );
    expect(
      TajwidPalette.colorFor(light, TajwidRule.iqlab),
      const Color(0xFF0369A1),
    );
    expect(
      TajwidPalette.colorFor(dark, TajwidRule.iqlab),
      const Color(0xFF38BDF8),
    );
    expect(
      TajwidPalette.colorFor(light, TajwidRule.mad),
      const Color(0xFFA64B08),
    );
    expect(
      TajwidPalette.colorFor(dark, TajwidRule.madMunfasil),
      const Color(0xFFF59E0B),
    );
    expect(
      TajwidPalette.colorFor(light, TajwidRule.izharHalqi),
      const Color(0xFF0B6A63),
    );
    expect(
      TajwidPalette.colorFor(dark, TajwidRule.izharHalqi),
      const Color(0xFF2DD4BF),
    );

    expect(TajwidPalette.colorForLaw(light, 'Ikhfa'), const Color(0xFFBE1B1B));
    expect(
      TajwidPalette.colorForLaw(light, 'Qalqalah'),
      const Color(0xFF147236),
    );
    expect(
      TajwidPalette.colorForLaw(light, 'Idgham Bighunnah'),
      const Color(0xFF7E22CE),
    );
    expect(
      TajwidPalette.colorForLaw(light, 'Idgham Bilaghunnah'),
      const Color(0xFF475569),
    );
    expect(TajwidPalette.colorForLaw(light, 'Iqlab'), const Color(0xFF0369A1));
    expect(
      TajwidPalette.colorForLaw(light, 'Mad Lazim'),
      const Color(0xFFA64B08),
    );
    expect(
      TajwidPalette.colorForLaw(light, 'Izhar Halqi'),
      const Color(0xFF0B6A63),
    );
  });

  testWidgets('renders per-letter TextSpans without WidgetSpan or padding', (
    WidgetTester tester,
  ) async {
    final List<TextSpan> spans = await _pump(tester, showTajwid: true);

    expect(spans.map((TextSpan span) => span.text).join(), _coarse.arabic);
    expect(
      spans.every((TextSpan span) => span.style?.backgroundColor == null),
      isTrue,
    );
    final List<String> colored = <String>[
      for (final TextSpan span in spans)
        if (span.style?.color == const Color(0xFF7E22CE)) span.text ?? '',
    ];
    expect(colored, <String>['قًا', 'مَّ']);
    expect(colored.join(), isNot(_coarse.arabic));
  });

  testWidgets('test mode hides every colored letter and restores it', (
    WidgetTester tester,
  ) async {
    final List<TextSpan> visible = await _pump(tester, showTajwid: true);
    expect(visible.length, greaterThan(3));

    final List<TextSpan> hidden = await _pump(tester, showTajwid: false);
    expect(hidden, hasLength(1));
    expect(hidden.single.text, _coarse.arabic);
    expect(hidden.single.style?.color, QFlowTheme.light.colorScheme.onSurface);

    final List<TextSpan> restored = await _pump(tester, showTajwid: true);
    expect(restored.map((TextSpan span) => span.text).join(), _coarse.arabic);
    expect(restored.length, visible.length);
    expect(
      restored.where(
        (TextSpan span) => span.style?.color == const Color(0xFF7E22CE),
      ),
      hasLength(2),
    );
  });
}
