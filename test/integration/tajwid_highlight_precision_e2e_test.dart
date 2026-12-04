import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/tajwid_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/quran_study_widgets.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../widget/db_test_utils.dart';

const Color _ikhfaRed = Color(0xFFBE1B1B);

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

  Future<void> pumpTajwid(WidgetTester tester) async {
    await pumpAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: TajwidStudyFlow(
            db: db,
            settings: const SettingsModel(),
            corpus: corpus,
            initialVerseId: '2:6',
            onBack: () {},
          ),
        ),
      ),
      dwell: const Duration(milliseconds: 6000),
    );
  }

  testWidgets('real corpus verse highlights only the ikhfa trigger letters', (
    WidgetTester tester,
  ) async {
    await pumpTajwid(tester);
    final Finder reference = find.byKey(
      const ValueKey<String>('tajwid-active-reference'),
    );
    await tester.scrollUntilVisible(
      reference,
      260,
      scrollable: find.byType(Scrollable).first,
    );
    expect(reference, findsOneWidget);
    expect(find.textContaining('Al-Baqarah : 6'), findsWidgets);

    final RichText rich = tester.widget<RichText>(
      find.descendant(
        of: find.byType(QuranArabicText),
        matching: find.byType(RichText),
      ),
    );
    final List<TextSpan> spans = _leaves(rich.text);
    final List<String> colored = <String>[
      for (final TextSpan span in spans)
        if (span.style?.color == _ikhfaRed) span.text ?? '',
    ];

    expect(colored, <String>['نذَ', 'نذِ']);
    expect(colored.join(), isNot(contains('ءَأَنذَرۡتَهُمۡ')));
    expect(
      spans.every((TextSpan span) => span.style?.backgroundColor == null),
      isTrue,
    );

    final Chip chip = tester.widget<Chip>(
      find.byKey(const ValueKey<String>('tajwid-law-count-Ikhfa')),
    );
    expect((chip.label as Text).style?.color, _ikhfaRed);
  });

  testWidgets('test mode hides per-letter colors and restores them', (
    WidgetTester tester,
  ) async {
    await pumpTajwid(tester);

    await tester.scrollUntilVisible(
      find.text('Mode Tes Tajwid'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    final Finder testSwitch = find.byType(Switch);
    await tester.tap(testSwitch);
    await tester.pumpAndSettle();
    expect(find.text('MODE TES'), findsOneWidget);

    final RichText hidden = tester.widget<RichText>(
      find.descendant(
        of: find.byType(QuranArabicText),
        matching: find.byType(RichText),
      ),
    );
    final List<TextSpan> hiddenSpans = _leaves(hidden.text);
    expect(hiddenSpans, hasLength(1));
    expect(
      hiddenSpans.single.style?.color,
      QFlowTheme.light.colorScheme.onSurface,
    );

    await tester.tap(testSwitch);
    await tester.pumpAndSettle();
    expect(find.text('MODE TES'), findsNothing);

    final RichText restored = tester.widget<RichText>(
      find.descendant(
        of: find.byType(QuranArabicText),
        matching: find.byType(RichText),
      ),
    );
    final List<String> colored = <String>[
      for (final TextSpan span in _leaves(restored.text))
        if (span.style?.color == _ikhfaRed) span.text ?? '',
    ];
    expect(colored, <String>['نذَ', 'نذِ']);
  });
}
