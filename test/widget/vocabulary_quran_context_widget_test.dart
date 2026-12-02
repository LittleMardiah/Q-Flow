import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/vocabulary_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_test_utils.dart';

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

  void useTallSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(1400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  Future<void> pumpVocabulary(
    WidgetTester tester, {
    String initialQuery = '',
    TextScaler? textScaler,
    bool realAsyncPump = false,
  }) async {
    final Widget app = MaterialApp(
      theme: QFlowTheme.light,
      builder: (BuildContext context, Widget? child) {
        if (textScaler == null) {
          return child!;
        }
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: textScaler),
          child: child!,
        );
      },
      home: Scaffold(
        body: VocabularyStudyFlow(
          settings: const SettingsModel(),
          repository: null,
          corpus: corpus,
          initialQuery: initialQuery,
          onBack: () {},
          onProgressChanged: () {},
        ),
      ),
    );
    if (realAsyncPump) {
      await pumpRealAsync(
        tester,
        app,
        dwell: const Duration(milliseconds: 1500),
      );
    } else {
      await pumpAsync(tester, app, dwell: const Duration(milliseconds: 1500));
    }
  }

  testWidgets('word detail shows the real Quran verse reference and text', (
    WidgetTester tester,
  ) async {
    useTallSurface(tester);
    await pumpVocabulary(tester);

    await tester.tap(find.text('Membaca'));
    await settleAsync(tester);

    final Finder context = find.byKey(
      const ValueKey<String>('vocab-quran-context-vocab-2'),
    );
    expect(context, findsOneWidget);
    expect(
      find.textContaining("Dalam Al-Qur'an · Al-'Alaq : 1"),
      findsOneWidget,
    );
    expect(
      find.textContaining('Bacalah dengan (menyebut) nama Tuhanmu'),
      findsOneWidget,
    );
  });

  testWidgets('quiz feedback shows context only for linked targets', (
    WidgetTester tester,
  ) async {
    useTallSurface(tester);
    await pumpVocabulary(tester, initialQuery: 'ك ت ب');

    final Finder rootStart = find.byKey(
      const ValueKey<String>('vocab-root-quick-start'),
    );
    await tester.scrollUntilVisible(
      rootStart,
      260,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(rootStart);
    await settleAsync(tester);
    await tester.tap(rootStart);
    await settleAsync(tester);

    bool sawLinked = false;
    bool sawUnlinked = false;
    for (int question = 0; question < 4; question++) {
      final Text prompt = tester.widget<Text>(
        find.byKey(const ValueKey<String>('quiz-prompt')),
      );
      final VocabularyItem target = QFlowCorpus.vocabulary.firstWhere(
        (VocabularyItem item) => item.arabic == prompt.data,
      );
      await tester.tap(
        find.byKey(ValueKey<String>('quiz-option-${target.id}')),
      );
      await settleAsync(tester);

      final Finder context = find.byKey(
        ValueKey<String>('quiz-quran-context-${target.id}'),
      );
      if (target.hasQuranContext) {
        sawLinked = true;
        expect(
          context,
          findsOneWidget,
          reason: '${target.id} harus punya ayat',
        );
      } else {
        sawUnlinked = true;
        expect(context, findsNothing, reason: '${target.id} tidak punya ayat');
      }

      if (question < 3) {
        await tester.tap(find.byKey(const ValueKey<String>('quiz-next')));
        await settleAsync(tester);
      }
    }

    expect(sawLinked, isTrue);
    expect(sawUnlinked, isTrue);
  });

  testWidgets('vocabulary Quran context stays clean at 320 px @200%', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await pumpVocabulary(
      tester,
      textScaler: const TextScaler.linear(2.0),
      realAsyncPump: true,
    );

    final Finder card = find.text('Membaca');
    await tester.scrollUntilVisible(
      card,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(card);
    await settleAsync(tester);
    await tester.tap(card);
    await settleAsync(tester);

    expect(
      find.byKey(const ValueKey<String>('vocab-quran-context-vocab-2')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
