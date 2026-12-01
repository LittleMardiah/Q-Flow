import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_audio_service.dart';
import 'package:q_flow/data/corpus/tajwid_catalog.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/tajwid_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_test_utils.dart';

class _CountingAudio extends QariAudioService {
  int stops = 0;

  @override
  Future<void> stop() async {
    stops++;
    await super.stop();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late QuranCorpusRepository corpus;
  late _CountingAudio audio;

  setUp(() async {
    db = await openTestDatabase();
    corpus = QuranCorpusRepository(db: db);
    await corpus.initialize();
    audio = _CountingAudio();
  });

  tearDown(() async {
    audio.dispose();
    await db.close();
  });

  Future<void> pumpTajwid(
    WidgetTester tester, {
    String? initialVerseId,
    ValueNotifier<bool>? active,
  }) async {
    final Widget flow = TajwidStudyFlow(
      db: db,
      settings: const SettingsModel(),
      corpus: corpus,
      audioService: audio,
      onBack: () {},
      initialVerseId: initialVerseId,
    );
    await pumpAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: active == null
              ? flow
              : ValueListenableBuilder<bool>(
                  valueListenable: active,
                  builder: (BuildContext context, bool value, Widget? child) {
                    return TickerMode(enabled: value, child: child!);
                  },
                  child: flow,
                ),
        ),
      ),
      dwell: const Duration(milliseconds: 1600),
    );
  }

  Finder optionButton() {
    return find
        .byWidgetPredicate(
          (Widget widget) =>
              widget is OutlinedButton &&
              widget.key is ValueKey<String> &&
              (widget.key! as ValueKey<String>).value.startsWith(
                'tajwid-quiz-option-',
              ),
        )
        .first;
  }

  testWidgets('handoff to an unannotated verse explains the fallback', (
    WidgetTester tester,
  ) async {
    // 20:1 termasuk 17 ayat yang tidak memiliki entri anotasi Tajwid.
    const String plainId = '20:1';
    expect(
      TajwidCatalog.items.any((TajwidItem item) => item.verseId == plainId),
      isFalse,
    );

    await pumpTajwid(tester, initialVerseId: plainId);

    final Finder notice = find.byKey(
      const ValueKey<String>('tajwid-selection-notice'),
    );
    expect(notice, findsOneWidget);
    expect(
      find.textContaining('$plainId belum memiliki anotasi tajwid'),
      findsOneWidget,
    );
    final Finder activeReference = find.byKey(
      const ValueKey<String>('tajwid-active-reference'),
    );
    await tester.scrollUntilVisible(
      activeReference,
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      activeReference,
      findsOneWidget,
      reason: 'ayat beranotasi pertama tetap ditampilkan tanpa error',
    );
  });

  testWidgets('filter with no match names the law and offers no stale nav', (
    WidgetTester tester,
  ) async {
    final Set<String> annotatedFatihah = TajwidCatalog.items
        .where((TajwidItem item) => item.verseId.startsWith('1:'))
        .map((TajwidItem item) => item.verseId)
        .toSet();
    final Set<String> lawsInFatihah = <String>{
      for (final String id in annotatedFatihah)
        ...TajwidCatalog.lawsForVerse(id),
    };
    final String absentLaw = TajwidCatalog.laws.firstWhere(
      (String law) => !lawsInFatihah.contains(law),
    );

    await pumpTajwid(tester);
    await tester.tap(find.byType(DropdownButton<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Al-Fatihah').last);
    await tester.pumpAndSettle();

    final Finder filter = find.byKey(
      const ValueKey<String>('tajwid-law-filter'),
    );
    await tester.ensureVisible(filter);
    await tester.tap(filter);
    await tester.pumpAndSettle();
    await tester.tap(find.text(absentLaw).last);
    await tester.pumpAndSettle();

    expect(find.text('0 ayat cocok · $absentLaw'), findsOneWidget);
    final Finder empty = find.byKey(
      const ValueKey<String>('tajwid-empty-scope'),
    );
    await tester.scrollUntilVisible(
      empty,
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(empty, findsOneWidget);
    expect(
      tester.widget<Text>(empty).data,
      contains('Tidak ada ayat berhukum $absentLaw pada Al-Fatihah'),
    );
    expect(find.byKey(const ValueKey<String>('tajwid-law-next')), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('tajwid-law-previous')),
      findsNothing,
    );
  });

  testWidgets(
    'quiz highlight survives tab switch and clears on next question',
    (WidgetTester tester) async {
      final ValueNotifier<bool> active = ValueNotifier<bool>(true);
      addTearDown(active.dispose);
      await pumpTajwid(tester, active: active);

      final Finder start = find.byKey(
        const ValueKey<String>('tajwid-quiz-start'),
      );
      await tester.scrollUntilVisible(
        start,
        260,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(start);
      await tester.tap(start);
      await tester.pumpAndSettle();
      expect(find.textContaining('Soal 1 /'), findsOneWidget);

      await tester.tap(optionButton());
      await settleAsync(tester, dwell: const Duration(milliseconds: 500));
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      final Finder answeredOption = optionButton();

      final int stopsBefore = audio.stops;
      active.value = false;
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pump();
      expect(audio.stops, greaterThan(stopsBefore));
      expect(
        find.byIcon(Icons.check_circle),
        findsOneWidget,
        reason: 'sorotan jawaban tidak boleh hilang/berpindah karena tab',
      );

      active.value = true;
      await tester.pumpAndSettle();
      expect(
        tester.widget<OutlinedButton>(answeredOption).onPressed,
        isNull,
        reason: 'soal yang sama tetap terkunci setelah tab kembali aktif',
      );

      final Finder next = find.byKey(
        const ValueKey<String>('tajwid-quiz-next'),
      );
      await tester.scrollUntilVisible(
        next,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(next);
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.check_circle), findsNothing);
      expect(
        tester.widget<OutlinedButton>(optionButton()).onPressed,
        isNotNull,
      );

      await tester.tap(find.byTooltip('Kembali').first);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        start,
        260,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(start);
      await tester.tap(start);
      await tester.pumpAndSettle();
      expect(find.textContaining('Soal 1 /'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsNothing);
    },
  );

  testWidgets('double taps on answer and next apply only once', (
    WidgetTester tester,
  ) async {
    await pumpTajwid(tester);
    final Finder start = find.byKey(
      const ValueKey<String>('tajwid-quiz-start'),
    );
    await tester.scrollUntilVisible(
      start,
      260,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(start);
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(find.textContaining('Soal 1 /'), findsOneWidget);

    final Finder option = optionButton();
    await tester.ensureVisible(option);
    await tester.tap(option);
    await tester.tap(option);
    await settleAsync(tester, dwell: const Duration(milliseconds: 400));
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(
      tester.widget<OutlinedButton>(option).onPressed,
      isNull,
      reason: 'ketukan ganda tidak boleh menilai dua kali',
    );

    final Finder next = find.byKey(const ValueKey<String>('tajwid-quiz-next'));
    await tester.scrollUntilVisible(
      next,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(next);
    await tester.tap(next);
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(find.textContaining('Soal 2 /'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsNothing);
    expect(tester.widget<OutlinedButton>(optionButton()).onPressed, isNotNull);
  });
}
