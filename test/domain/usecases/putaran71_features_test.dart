import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_audio_catalog.dart';
import 'package:q_flow/data/audio/qari_audio_player.dart';
import 'package:q_flow/data/audio/qari_audio_service.dart';
import 'package:q_flow/data/audio/qari_local_audio_store.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/data/corpus/tajwid_catalog.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/usecases/weak_focus_summary.dart';

class _LoopFakePlayer implements QariAudioPlayer {
  final StreamController<void> _completed = StreamController<void>.broadcast();
  final StreamController<Object> _errors = StreamController<Object>.broadcast();
  int playCalls = 0;
  int stopCalls = 0;

  void finishPlayback() {
    if (!_completed.isClosed) {
      _completed.add(null);
    }
  }

  @override
  Stream<void> get completed => _completed.stream;

  @override
  Stream<Object> get errors => _errors.stream;

  @override
  Future<void> setFilePath(String path) async {}

  @override
  Future<void> play() async {
    playCalls++;
  }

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

class _FakeStore implements QariLocalAudioStore {
  @override
  Future<String?> findExisting({
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) async => '/fake/$qariId/$ayah.mp3';

  @override
  Future<String?> cacheAsset(
    QariAudioAsset asset, {
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) async => '/fake/$qariId/$ayah.mp3';
}

void main() {
  const QuranVerse verse = QuranVerse(
    id: '1:1',
    juz: 1,
    surah: 'Al-Fatihah',
    surahNumber: 1,
    ayah: 1,
    arabic: 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
    translation: 'Dengan nama Allah Yang Maha Pengasih lagi Maha Penyayang.',
  );

  group('QariAudioService repeat loop & pause gap', () {
    test('mengulang 2x dengan jeda singkat lalu selesai', () async {
      final List<_LoopFakePlayer> players = <_LoopFakePlayer>[];
      final QariAudioService service = QariAudioService(
        localStore: _FakeStore(),
        repeatGap: const Duration(milliseconds: 25),
        playerFactory: () {
          final _LoopFakePlayer p = _LoopFakePlayer();
          players.add(p);
          return p;
        },
      );
      addTearDown(service.dispose);

      service.setRepeatCount(2);
      await service.toggle(
        verse: verse,
        qariId: 'qari-alafasy',
        qariName: 'Mishary Rashid Alafasy',
      );
      expect(players, hasLength(1));
      expect(service.state.currentRepeat, 1);
      expect(service.state.targetRepeats, 2);

      // Putaran 1 selesai -> jeda singkat -> mulai putaran 2.
      players.first.finishPlayback();
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(players, hasLength(2));
      expect(service.state.status, QariAudioStatus.playing);
      expect(service.state.currentRepeat, 2);

      // Putaran 2 selesai -> status completed, tidak membuat player ke-3.
      players.last.finishPlayback();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(players, hasLength(2));
      expect(service.state.status, QariAudioStatus.completed);
    });

    test(
      'stop() saat jeda repeat membatalkan pengulangan berikutnya',
      () async {
        final List<_LoopFakePlayer> players = <_LoopFakePlayer>[];
        final QariAudioService service = QariAudioService(
          localStore: _FakeStore(),
          repeatGap: const Duration(milliseconds: 80),
          playerFactory: () {
            final _LoopFakePlayer p = _LoopFakePlayer();
            players.add(p);
            return p;
          },
        );
        addTearDown(service.dispose);

        service.setRepeatCount(3);
        await service.toggle(
          verse: verse,
          qariId: 'qari-alafasy',
          qariName: 'Mishary Rashid Alafasy',
        );
        players.first.finishPlayback();
        await Future<void>.delayed(const Duration(milliseconds: 15));
        await service.stop();
        await Future<void>.delayed(const Duration(milliseconds: 100));

        expect(players, hasLength(1));
        expect(service.state.status, QariAudioStatus.idle);
      },
    );
  });

  group('WeakFocusSummary', () {
    test(
      'memilih hukum Tajwid dan akar kata terlemah secara deterministik',
      () {
        final List<VocabularyItem> vocab = QFlowCorpus.vocabulary;
        final VocabularyItem withRoot = vocab.firstWhere(
          (VocabularyItem v) => v.root.trim().isNotEmpty,
        );
        final List<StudyWeakItem> weak = <StudyWeakItem>[
          StudyWeakItem(
            kind: 'tajwid',
            contentKey: 'tajwid:67:3',
            title: 'Ikhfa · Al-Mulk : 3',
            lastReviewedAt: DateTime(2026, 12, 4),
          ),
          StudyWeakItem(
            kind: 'tajwid',
            contentKey: 'tajwid:67:4',
            title: 'Ikhfa · Al-Mulk : 4',
            lastReviewedAt: DateTime(2026, 12, 4),
          ),
          StudyWeakItem(
            kind: 'tajwid',
            contentKey: 'tajwid:112:1',
            title: 'Qalqalah · Al-Ikhlas : 1',
            lastReviewedAt: DateTime(2026, 12, 4),
          ),
          StudyWeakItem(
            kind: 'vocabulary',
            contentKey: withRoot.id,
            title: 'Kata uji',
            lastReviewedAt: DateTime(2026, 12, 4),
          ),
        ];

        final WeakFocusSummary summary = WeakFocusSummary.fromWeakItems(
          weak,
          vocab,
        );
        expect(summary.isEmpty, isFalse);
        expect(summary.topTajwidLaw, 'Ikhfa');
        expect(summary.tajwidWeakCount, 2);
        expect(summary.topVocabRoot, withRoot.root.trim());
        expect(summary.vocabWeakCount, 1);
      },
    );

    test('mengembalikan summary kosong jika tidak ada item lemah', () {
      final WeakFocusSummary summary = WeakFocusSummary.fromWeakItems(
        const <StudyWeakItem>[],
        QFlowCorpus.vocabulary,
      );
      expect(summary.isEmpty, isTrue);
      expect(summary.topTajwidLaw, isNull);
      expect(summary.topVocabRoot, isNull);
    });
  });

  group('Audit 17 ayat bersih TD-QF-029 (74:1 Mad Munfasil)', () {
    test('74:1 teranotasi Mad Munfasil tanpa mengubah teks Arab asli', () {
      const String original = 'يَـٰٓأَيُّهَا ٱلۡمُدَّثِّرُ';
      final String markup = TajwidCatalog.markupFor('74:1', original);
      expect(markup, contains('[mad_munfasil]'));
      expect(QuranVerse.isValidTajwidMarkup(markup, original), isTrue);
      expect(TajwidCatalog.annotatedVerseIds, hasLength(6220));
    });
  });
}
