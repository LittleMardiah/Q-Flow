import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_audio_service.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/tajwid_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../widget/db_test_utils.dart';

/// E2E: satu jawaban kuis menulis tepat satu study_sessions kind tajwid;
/// keluar kuis membersihkan sorotan, dan Mode Tes tidak membawa jawaban lama.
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
            audioService: audio,
            onBack: () {},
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

  testWidgets('quiz answer persists once and does not leak into test mode', (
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

    await tester.tap(optionButton());
    await settleAsync(tester, dwell: const Duration(milliseconds: 500));
    expect(find.byIcon(Icons.check_circle), findsOneWidget);

    final List<Map<String, Object?>> rows =
        await tester.runAsync(
          () => db.query(
            'study_sessions',
            where: 'kind = ?',
            whereArgs: <Object?>['tajwid'],
          ),
        ) ??
        <Map<String, Object?>>[];
    expect(rows, hasLength(1));
    expect(rows.single['score'], anyOf(1, 3));

    await tester.tap(find.byTooltip('Kembali').first);
    await tester.pumpAndSettle();
    expect(find.text('MODE TES'), findsNothing);
    expect(find.byIcon(Icons.check_circle), findsNothing);

    final Finder testMode = find.text('Mode Tes Tajwid');
    await tester.scrollUntilVisible(
      testMode,
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(testMode);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('MODE TES'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsNothing);

    await tester.scrollUntilVisible(
      start,
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(start);
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(find.textContaining('Soal 1 /'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsNothing);
    expect(tester.widget<OutlinedButton>(optionButton()).onPressed, isNotNull);

    final List<Map<String, Object?>> after =
        await tester.runAsync(
          () => db.query(
            'study_sessions',
            where: 'kind = ?',
            whereArgs: <Object?>['tajwid'],
          ),
        ) ??
        <Map<String, Object?>>[];
    expect(
      after,
      hasLength(1),
      reason: 'memulai ulang kuis tidak boleh menulis sesi baru',
    );
  });
}

class _CountingAudio extends QariAudioService {
  int stops = 0;

  @override
  Future<void> stop() async {
    stops++;
    await super.stop();
  }
}
