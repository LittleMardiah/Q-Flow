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

void main() {
  testWidgets('repeated Quran-Tajwid handoff stops shared Qari audio', (
    WidgetTester tester,
  ) async {
    final _FakePlayer player = _FakePlayer();
    final QariAudioService service = _playingService(player);
    final ValueNotifier<bool> tajwid = ValueNotifier<bool>(false);
    addTearDown(service.dispose);
    addTearDown(tajwid.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: ValueListenableBuilder<bool>(
            valueListenable: tajwid,
            builder: (BuildContext context, bool value, Widget? child) {
              if (value) {
                return TajwidStudyFlow(
                  key: const ValueKey<String>('tajwid'),
                  db: null,
                  settings: const SettingsModel(),
                  audioService: service,
                  onBack: () {},
                );
              }
              return QuranStudyFlow(
                key: const ValueKey<String>('quran'),
                db: null,
                settings: const SettingsModel(),
                repository: null,
                studyDecks: const <StudyDeckEntry>[],
                audioService: service,
                onBack: () {},
                onProgressChanged: () {},
              );
            },
          ),
        ),
      ),
    );
    await _waitFor(tester, find.text('Mulai Sesi Hafalan'));

    for (int i = 0; i < 3; i++) {
      await service.toggle(
        verse: QFlowCorpus.verses.first,
        qariId: 'qari-001',
        qariName: 'Mishari Al-Ajamy',
      );
      expect(service.state.status, QariAudioStatus.playing);
      final int stopsBefore = player.stopCalls;

      tajwid.value = !tajwid.value;
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();

      expect(
        service.state.status,
        QariAudioStatus.idle,
        reason: 'handoff harus menghentikan audio pada service bersama',
      );
      expect(player.stopCalls, greaterThan(stopsBefore));
      await _waitFor(
        tester,
        tajwid.value
            ? find.text('Mode Tes Tajwid')
            : find.text('Mulai Sesi Hafalan'),
      );
    }

    expect(tester.takeException(), isNull);
  });
}

QariAudioService _playingService(_FakePlayer player) {
  return QariAudioService(
    resolveAsset: ({required String qariId, required String verseKey}) async =>
        null,
    localStore: _FakeStore(),
    playerFactory: () => player,
  );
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

class _FakeStore implements QariLocalAudioStore {
  @override
  Future<String?> findExisting({
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) async {
    return '/tmp/qflow-fake-qari.aac';
  }

  @override
  Future<String?> cacheAsset(
    QariAudioAsset asset, {
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) async {
    return '/tmp/qflow-fake-qari.aac';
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
