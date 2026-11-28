import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_audio_catalog.dart';
import 'package:q_flow/data/audio/qari_audio_player.dart';
import 'package:q_flow/data/audio/qari_audio_service.dart';
import 'package:q_flow/data/audio/qari_local_audio_store.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/quran_study_flow.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../widget/db_test_utils.dart';

/// E2E: query/filter ekstrem dan perpindahan sesi saat audio berjalan tidak
/// boleh meninggalkan state setengah jadi atau error tak tertangani.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> wait(WidgetTester tester, int milliseconds) async {
    await tester.runAsync(
      () => Future<void>.delayed(Duration(milliseconds: milliseconds)),
    );
    await tester.pump();
  }

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    final DateTime deadline = DateTime.now().add(const Duration(seconds: 15));
    while (DateTime.now().isBefore(deadline)) {
      await wait(tester, 120);
      if (finder.evaluate().isNotEmpty) {
        return;
      }
    }
    throw TestFailure('Timed out waiting for $finder');
  }

  void useTallSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  Future<void> openStudy(
    WidgetTester tester,
    Database db, {
    QuranCorpusRepository? corpus,
  }) async {
    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: StudyScreen(db: db, corpus: corpus),
        ),
      ),
      dwell: const Duration(milliseconds: 900),
    );
    await waitFor(tester, find.text('Deck Quran'));
  }

  Future<void> openCard(WidgetTester tester, String title) async {
    final Finder card = find.text(title).first;
    await tester.ensureVisible(card);
    await tester.pump();
    await tester.tap(card);
    await wait(tester, 700);
  }

  String vocabCount(WidgetTester tester) {
    return tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('vocab-result-count')),
            )
            .data ??
        '';
  }

  testWidgets(
    'vocabulary deck normalizes extreme queries and keeps filters in sync',
    (WidgetTester tester) async {
      useTallSurface(tester);
      final Database db = await openTestDbAsync(tester);
      addTearDown(db.close);
      await openStudy(tester, db);
      await openCard(tester, 'Vocabulary');
      await waitFor(
        tester,
        find.byKey(const ValueKey<String>('vocab-search-field')),
      );

      final Finder field = find.byKey(
        const ValueKey<String>('vocab-search-field'),
      );

      await tester.enterText(field, 'ك ت ب');
      await wait(tester, 300);
      final String clean = vocabCount(tester);
      expect(clean, isNot('0 kata cocok'));

      // Spasi/tab/newline berlebih harus menghasilkan himpunan kata yang sama.
      await tester.enterText(field, '   ك\tت\n\nب  ');
      await wait(tester, 300);
      expect(vocabCount(tester), clean);

      // Hanya harakat: tidak cocok dengan apa pun, bukan seluruh korpus.
      await tester.enterText(field, 'َُِّْ');
      await wait(tester, 300);
      expect(vocabCount(tester), '0 kata cocok');

      // Query sangat panjang tetap mendarat pada keadaan kosong yang stabil.
      await tester.enterText(field, 'ك' * 3000);
      await wait(tester, 300);
      expect(vocabCount(tester), '0 kata cocok');
      expect(tester.takeException(), isNull);

      // Ganti kategori saat query ekstrem masih aktif: hasil tetap deterministik.
      final String category = QFlowCorpus.vocabularyCategories.first;
      final Finder chip = find.byKey(
        ValueKey<String>('vocab-category-$category'),
      );
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await wait(tester, 300);
      expect(vocabCount(tester), '0 kata cocok');
      expect(find.text('Al-Fatihah : 1'), findsNothing);

      // Reset filter mengembalikan seluruh korpus dan tidak menyisakan query.
      final Finder reset = find.byKey(
        const ValueKey<String>('vocab-filter-reset'),
      );
      await tester.ensureVisible(reset);
      await tester.tap(reset);
      await wait(tester, 300);
      expect(vocabCount(tester), '${QFlowCorpus.vocabulary.length} kata cocok');
    },
  );

  testWidgets('general search recovers from whitespace and oversized queries', (
    WidgetTester tester,
  ) async {
    useTallSurface(tester);
    final Database db = await openTestDbAsync(tester);
    addTearDown(db.close);
    final QuranCorpusRepository corpus = QuranCorpusRepository(db: db);
    await realAsync(tester, corpus.initialize);
    await openStudy(tester, db, corpus: corpus);
    await openCard(tester, 'General · Pencarian');

    await waitFor(tester, find.textContaining('2190 hasil'));

    final Finder field = find.byType(TextField);
    final Finder pagination = find.text('Hal Next');

    // Debounce 250ms memakai timer Flutter; majukan jam fake dulu, lalu beri
    // waktu nyata agar query SQLite/ffi selesai.
    Future<void> search(String query, {int dwell = 800}) async {
      await tester.enterText(field, query);
      await tester.pump(const Duration(milliseconds: 350));
      await wait(tester, dwell);
    }

    await search('   ', dwell: 300);
    expect(find.textContaining('Ketik kata kunci'), findsOneWidget);

    await search('Allah' * 400, dwell: 1500);
    expect(find.textContaining('tidak ditemukan'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      pagination,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Hal 1 / 1 · 0 hasil'), findsOneWidget);

    // Pencarian normal harus tetap akurat setelah query ekstrem.
    await search('Pengasih');
    await tester.scrollUntilVisible(
      pagination,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('65 hasil'), findsOneWidget);
  });

  testWidgets('starting a new Quran session stops audio that is playing', (
    WidgetTester tester,
  ) async {
    useTallSurface(tester);
    final Database db = await openTestDbAsync(tester);
    addTearDown(db.close);
    final QuranCorpusRepository corpus = QuranCorpusRepository(db: db);
    await realAsync(tester, corpus.initialize);
    final _FakePlayer player = _FakePlayer();
    final QariAudioService audio = QariAudioService(
      localStore: _FakeStore(),
      resolveAsset: ({
        required String qariId,
        required String verseKey,
      }) async => null,
      playerFactory: () => player,
    );
    addTearDown(audio.dispose);

    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: QuranStudyFlow(
            db: db,
            settings: const SettingsModel(),
            repository: StudyRepositoryImpl(db),
            corpus: corpus,
            audioService: audio,
            studyDecks: const <StudyDeckEntry>[],
            onBack: () {},
            onProgressChanged: () {},
          ),
        ),
      ),
      dwell: const Duration(milliseconds: 1400),
    );
    await waitFor(tester, find.text('Mulai Sesi Hafalan'));

    await realAsync<void>(tester, () async {
      await audio.toggle(
        verse: QFlowCorpus.verses.first,
        qariId: 'qari-001',
        qariName: 'Mishari Al-Ajamy',
      );
    });
    expect(audio.state.status, QariAudioStatus.playing);

    final Finder start = find.text('Mulai Sesi Hafalan');
    await tester.ensureVisible(start);
    await tester.pump();
    await tester.tap(start);
    await wait(tester, 900);

    expect(find.textContaining('Ayat 1 /'), findsOneWidget);
    expect(player.stopCalls, greaterThan(0));
    expect(audio.state.status, QariAudioStatus.idle);
  });
}

class _FakeStore implements QariLocalAudioStore {
  @override
  Future<String?> findExisting({
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) async {
    return '/tmp/qflow-e2e-qari.aac';
  }

  @override
  Future<String?> cacheAsset(
    QariAudioAsset asset, {
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) async {
    return '/tmp/qflow-e2e-qari.aac';
  }
}

class _FakePlayer implements QariAudioPlayer {
  final StreamController<void> _completed = StreamController<void>.broadcast();
  final StreamController<Object> _errors = StreamController<Object>.broadcast();

  int stopCalls = 0;

  @override
  Stream<void> get completed => _completed.stream;

  @override
  Stream<Object> get errors => _errors.stream;

  @override
  Future<void> setFilePath(String path) async {}

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> stop() async {
    stopCalls++;
  }

  @override
  Future<void> dispose() async {
    await _completed.close();
    await _errors.close();
  }
}
