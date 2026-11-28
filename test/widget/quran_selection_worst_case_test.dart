import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_audio_catalog.dart';
import 'package:q_flow/data/audio/qari_audio_player.dart';
import 'package:q_flow/data/audio/qari_audio_service.dart';
import 'package:q_flow/data/audio/qari_local_audio_store.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/quran_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_test_utils.dart';

/// Memaksa kegagalan pemuatan ayat untuk surah tertentu.
class _FlakyCorpus extends QuranCorpusRepository {
  _FlakyCorpus({required super.db});

  final Set<String> failingSurahs = <String>{};

  @override
  Future<List<QuranVerse>> versesFor({
    required int juz,
    required String surah,
    int? fromAyah,
    int? toAyah,
    int? limit,
    int? offset,
  }) {
    if (failingSurahs.contains(surah)) {
      throw const QuranCorpusException('surah load failure (test)');
    }
    return super.versesFor(
      juz: juz,
      surah: surah,
      fromAyah: fromAyah,
      toAyah: toAyah,
      limit: limit,
      offset: offset,
    );
  }
}

/// Menahan pembacaan status ayat lama agar responsnya datang terlambat.
class _GatedMarksStore extends QuranMemorizationStore {
  _GatedMarksStore(super._db);

  Completer<void>? gate;

  @override
  Future<Map<String, QuranMemoryStatus>> statusesFor(
    Iterable<String> verseIds,
  ) async {
    final List<String> ids = verseIds.toList(growable: false);
    final Completer<void>? pending = gate;
    if (pending != null && ids.contains('1:2')) {
      await pending.future;
      gate = null;
    }
    return super.statusesFor(ids);
  }
}

QariAudioService _idleAudio() {
  return QariAudioService(
    localStore: _NoAudioStore(),
    resolveAsset: ({required String qariId, required String verseKey}) async =>
        null,
    playerFactory: _FakePlayer.new,
  );
}

class _NoAudioStore implements QariLocalAudioStore {
  @override
  Future<String?> findExisting({
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) async {
    return null;
  }

  @override
  Future<String?> cacheAsset(
    QariAudioAsset asset, {
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) async {
    return null;
  }
}

class _FakePlayer implements QariAudioPlayer {
  final StreamController<void> _completed = StreamController<void>.broadcast();
  final StreamController<Object> _errors = StreamController<Object>.broadcast();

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
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {
    await _completed.close();
    await _errors.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late _FlakyCorpus corpus;
  late QuranMemorizationStore store;
  late QariAudioService audio;

  setUp(() async {
    db = await openTestDatabase();
    corpus = _FlakyCorpus(db: db);
    await corpus.initialize();
    await StudyRepositoryImpl(db).ensureSchema();
    store = QuranMemorizationStore(db);
    await store.ensureSchema();
    audio = _idleAudio();
  });

  tearDown(() async {
    audio.dispose();
    await db.close();
  });

  void useTallSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  Future<void> pumpQuran(
    WidgetTester tester, {
    QuranMemorizationStore? memorization,
  }) async {
    await pumpAsync(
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
            memorization: memorization,
            studyDecks: const <StudyDeckEntry>[],
            onBack: () {},
            onProgressChanged: () {},
          ),
        ),
      ),
      dwell: const Duration(milliseconds: 1400),
    );
  }

  Future<void> chooseSurah(WidgetTester tester, String surah) async {
    await tester.ensureVisible(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text(surah).last);
    await settleAsync(tester, dwell: const Duration(milliseconds: 900));
  }

  testWidgets('failed surah load keeps the committed selection and can retry', (
    WidgetTester tester,
  ) async {
    useTallSurface(tester);
    await tester.runAsync(() async {
      await store.setStatus('1:2', QuranMemoryStatus.memorized);
    });
    corpus.failingSurahs.add('Al-Baqarah');
    await pumpQuran(tester);

    final Finder memorized = find.text('Murojaah 1 ayat terhafal');
    expect(memorized, findsOneWidget);

    await chooseSurah(tester, 'Al-Baqarah');

    expect(find.textContaining('Gagal memuat ayat'), findsOneWidget);
    expect(
      find.text('Al-Baqarah'),
      findsNothing,
      reason: 'pilihan gagal tidak boleh tampak terpasang',
    );
    expect(
      memorized,
      findsOneWidget,
      reason: 'ayat dan penanda surah lama harus tetap konsisten',
    );

    // Setelah korpus pulih, pilihan yang sama harus bisa dicoba lagi dari
    // dropdown (bukan tersangkut pada nilai yang gagal).
    corpus.failingSurahs.clear();
    await chooseSurah(tester, 'Al-Baqarah');

    expect(find.text('Al-Baqarah'), findsOneWidget);
    expect(find.textContaining('Gagal memuat ayat'), findsNothing);
    expect(
      memorized,
      findsNothing,
      reason: 'ringkasan harus mengikuti surah yang benar-benar termuat',
    );
  });

  testWidgets(
    'late marks from the previous surah cannot overwrite the new one',
    (WidgetTester tester) async {
      useTallSurface(tester);
      final _GatedMarksStore gated = _GatedMarksStore(db);
      await tester.runAsync(() async {
        await store.setStatus('1:2', QuranMemoryStatus.memorized);
        await store.setStatus('2:1', QuranMemoryStatus.memorized);
      });
      final Completer<void> gate = Completer<void>();
      gated.gate = gate;

      await pumpQuran(tester, memorization: gated);

      // Pilihan awal (Al-Fatihah) sudah terpasang, tetapi pembacaan penandanya
      // masih tertahan.
      await chooseSurah(tester, 'Al-Baqarah');
      final Finder memorized = find.text('Murojaah 1 ayat terhafal');
      expect(memorized, findsOneWidget);
      expect(find.text('Al-Baqarah'), findsOneWidget);

      gate.complete();
      await settleAsync(tester, dwell: const Duration(milliseconds: 700));

      expect(
        memorized,
        findsOneWidget,
        reason: 'penanda surah lama tidak boleh menimpa surah aktif',
      );
      expect(find.text('Al-Baqarah'), findsOneWidget);
      expect(gated.gate, isNull);
    },
  );
}
