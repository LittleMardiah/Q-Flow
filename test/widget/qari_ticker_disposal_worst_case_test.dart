import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_audio_catalog.dart';
import 'package:q_flow/data/audio/qari_audio_player.dart';
import 'package:q_flow/data/audio/qari_audio_service.dart';
import 'package:q_flow/data/audio/qari_local_audio_store.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/quran_study_flow.dart';
import 'package:q_flow/presentation/pages/study/tajwid_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';

/// TickerMode dipakai MainScaffold untuk mematikan tab yang tidak terlihat.
/// Audio Qari harus berhenti deterministik saat tab nonaktif, termasuk ketika
/// permintaan pemutaran masih menunggu berkas, tanpa state loading nyangkut.
void main() {
  testWidgets(
    'hiding the tab stops playing Qari audio and disposes the player',
    (WidgetTester tester) async {
      final List<_FakePlayer> players = <_FakePlayer>[];
      final QariAudioService service = _service(
        store: _FakeStore('/tmp/qflow-qari.aac'),
        players: players,
      );
      final ValueNotifier<bool> enabled = ValueNotifier<bool>(true);
      addTearDown(service.dispose);
      addTearDown(enabled.dispose);

      await _pumpFlow(tester, service, enabled);
      await _waitFor(tester, find.text('Mulai Sesi Hafalan'));

      final QariAudioResult result = await service.toggle(
        verse: QFlowCorpus.verses.first,
        qariId: 'qari-001',
        qariName: 'Mishari Al-Ajamy',
      );
      expect(result.status, QariAudioStatus.playing);
      expect(players, hasLength(1));
      expect(players.single.disposed, isFalse);

      enabled.value = false;
      await _settle(tester);
      expect(service.state.status, QariAudioStatus.idle);
      expect(players.single.disposed, isTrue);

      // Kembali ke tab aktif: service tetap dapat memutar ayat yang sama.
      enabled.value = true;
      await _settle(tester);
      final QariAudioResult replay = await service.toggle(
        verse: QFlowCorpus.verses.first,
        qariId: 'qari-001',
        qariName: 'Mishari Al-Ajamy',
      );
      expect(replay.status, QariAudioStatus.playing);
      expect(players, hasLength(2));
      expect(players.last.disposed, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('entering and leaving Tajwid test mode stops Qari audio', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final List<_FakePlayer> players = <_FakePlayer>[];
    final QariAudioService service = _service(
      store: _FakeStore('/tmp/qflow-qari.aac'),
      players: players,
    );
    addTearDown(service.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: TajwidStudyFlow(
            db: null,
            settings: const SettingsModel(),
            audioService: service,
            onBack: () {},
          ),
        ),
      ),
    );
    await _waitFor(tester, find.text('Mode Tes Tajwid'));

    await service.toggle(
      verse: QFlowCorpus.verses.first,
      qariId: 'qari-001',
      qariName: 'Mishari Al-Ajamy',
    );
    expect(service.state.status, QariAudioStatus.playing);

    await tester.ensureVisible(find.text('Mode Tes Tajwid'));
    await tester.tap(find.text('Mode Tes Tajwid'));
    await _settle(tester);
    expect(
      service.state.status,
      QariAudioStatus.idle,
      reason: 'masuk Mode Tes harus menghentikan murottal ayat lama',
    );
    expect(players.single.disposed, isTrue);

    // Kembali ke mode belajar dan putar lagi: service tidak terkunci.
    await tester.tap(find.text('Mode Tes Tajwid'));
    await _settle(tester);
    final QariAudioResult replay = await service.toggle(
      verse: QFlowCorpus.verses.first,
      qariId: 'qari-001',
      qariName: 'Mishari Al-Ajamy',
    );
    expect(replay.status, QariAudioStatus.playing);
    expect(players, hasLength(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('tab hidden during a pending lookup cancels without a player', (
    WidgetTester tester,
  ) async {
    final Completer<String?> gate = Completer<String?>();
    final List<_FakePlayer> players = <_FakePlayer>[];
    final QariAudioService service = _service(
      store: _GatedStore(gate),
      players: players,
    );
    final ValueNotifier<bool> enabled = ValueNotifier<bool>(true);
    addTearDown(service.dispose);
    addTearDown(enabled.dispose);

    await _pumpFlow(tester, service, enabled);
    await _waitFor(tester, find.text('Mulai Sesi Hafalan'));

    final Future<QariAudioResult> pending = service.toggle(
      verse: QFlowCorpus.verses.first,
      qariId: 'qari-001',
      qariName: 'Mishari Al-Ajamy',
    );
    await _settle(tester);
    expect(service.state.status, QariAudioStatus.loading);

    enabled.value = false;
    await _settle(tester);
    expect(service.state.status, QariAudioStatus.idle);

    // Berkas "ditemukan" setelah tab sudah nonaktif; tidak boleh ada player
    // baru atau status loading yang tertinggal.
    gate.complete('/tmp/qflow-qari.aac');
    final QariAudioResult result = await pending;
    await _settle(tester);

    expect(result.status, isNot(QariAudioStatus.loading));
    expect(players, isEmpty);
    expect(service.state.status, QariAudioStatus.idle);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pumpFlow(
  WidgetTester tester,
  QariAudioService service,
  ValueNotifier<bool> enabled,
) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: QFlowTheme.light,
      home: Scaffold(
        body: ValueListenableBuilder<bool>(
          valueListenable: enabled,
          builder: (BuildContext context, bool value, Widget? child) {
            return TickerMode(
              enabled: value,
              child: QuranStudyFlow(
                db: null,
                settings: const SettingsModel(),
                repository: null,
                studyDecks: const <StudyDeckEntry>[],
                audioService: service,
                onBack: () {},
                onProgressChanged: () {},
              ),
            );
          },
        ),
      ),
    ),
  );
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 120)),
  );
  await tester.pump();
}

Future<void> _waitFor(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 10),
}) async {
  final DateTime deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump();
    if (finder.evaluate().isNotEmpty) {
      return;
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
  }
  throw TestFailure('Timed out waiting for $finder');
}

QariAudioService _service({
  required QariLocalAudioStore store,
  required List<_FakePlayer> players,
}) {
  return QariAudioService(
    localStore: store,
    resolveAsset: ({required String qariId, required String verseKey}) async =>
        null,
    playerFactory: () {
      final _FakePlayer player = _FakePlayer();
      players.add(player);
      return player;
    },
  );
}

class _FakeStore implements QariLocalAudioStore {
  _FakeStore(this.path);

  final String? path;

  @override
  Future<String?> findExisting({
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) async {
    return path;
  }

  @override
  Future<String?> cacheAsset(
    QariAudioAsset asset, {
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) async {
    return path;
  }
}

class _GatedStore extends _FakeStore {
  _GatedStore(this.gate) : super(null);

  final Completer<String?> gate;

  @override
  Future<String?> findExisting({
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) {
    return gate.future;
  }
}

class _FakePlayer implements QariAudioPlayer {
  final StreamController<void> _completed = StreamController<void>.broadcast();
  final StreamController<Object> _errors = StreamController<Object>.broadcast();

  bool disposed = false;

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
    if (disposed) {
      return;
    }
    disposed = true;
    await _completed.close();
    await _errors.close();
  }
}
