import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/tajwid_catalog.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/quran_study_widgets.dart';

const QuranVerse _verse = QuranVerse(
  id: 'test:1',
  juz: 1,
  surah: 'Test',
  surahNumber: 1,
  ayah: 1,
  arabic: 'إِنَّ ٱللَّهَ غَفُورٞ رَّحِيمٌ',
  translation: 'Sesungguhnya Allah Maha Pengampun, Maha Penyayang.',
  tajwidMarkup: 'إِ[ghunnah]نَّ[/ghunnah] ٱللَّهَ غَفُورٞ رَّحِ[mad]يمٌ[/mad]',
);

void main() {
  Future<List<TextSpan>> pump(
    WidgetTester tester, {
    required ThemeData theme,
    required bool showTajwid,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: QuranArabicText(
            verse: _verse,
            showTajwid: showTajwid,
            fontSize: 28,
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

  testWidgets('colors letters only, without background blocks', (
    WidgetTester tester,
  ) async {
    final List<TextSpan> light = await pump(
      tester,
      theme: QFlowTheme.light,
      showTajwid: true,
    );

    expect(light, hasLength(5));
    expect(light.map((TextSpan span) => span.text).join(), _verse.arabic);
    expect(
      light.every((TextSpan span) => span.style?.backgroundColor == null),
      isTrue,
    );
    expect(light[1].style?.color, isNot(light[0].style?.color));
    expect(light[3].style?.color, isNot(light[0].style?.color));
    expect(light[4].style?.color, light[0].style?.color);

    final List<TextSpan> dark = await pump(
      tester,
      theme: QFlowTheme.dark,
      showTajwid: true,
    );
    expect(dark, hasLength(5));
    expect(
      dark.every((TextSpan span) => span.style?.backgroundColor == null),
      isTrue,
    );
    expect(dark[1].style?.color, isNot(light[1].style?.color));
  });

  testWidgets('showTajwid false renders one clean Arabic span', (
    WidgetTester tester,
  ) async {
    final List<TextSpan> plain = await pump(
      tester,
      theme: QFlowTheme.light,
      showTajwid: false,
    );

    expect(plain, hasLength(1));
    expect(plain.single.text, _verse.arabic);
    expect(plain.single.style?.backgroundColor, isNull);
  });

  testWidgets('new Juz 30 batch renders validated multi-law spans', (
    WidgetTester tester,
  ) async {
    const String arabic = 'فَأَمَّا مَن ثَقُلَتۡ مَوَٰزِينُهُۥ';
    final String markup = TajwidCatalog.markupFor('101:6', arabic);
    expect(markup, isNotEmpty, reason: 'Markup 101:6 harus lolos validasi.');
    final QuranVerse verse = QuranVerse(
      id: '101:6',
      juz: 30,
      surah: 'Al-Qari’ah',
      surahNumber: 101,
      ayah: 6,
      arabic: arabic,
      translation: 'Maka adapun orang yang berat timbangan kebaikannya.',
      tajwidMarkup: markup,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: QFlowTheme.dark,
        home: Scaffold(
          body: QuranArabicText(verse: verse, showTajwid: true, fontSize: 28),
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
    final List<TextSpan> spans = _leaves(rich.text);

    expect(spans.map((TextSpan span) => span.text).join(), arabic);
    expect(spans.length, greaterThan(4));
    expect(
      spans.every((TextSpan span) => span.style?.backgroundColor == null),
      isTrue,
    );
    expect(
      spans.map((TextSpan span) => span.style?.color).toSet().length,
      greaterThan(2),
    );
  });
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
