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

/// Audio Qari harus berhenti saat konteks Study tidak lagi aktif.
///
/// MainScaffold membungkus tab non-aktif dengan TickerMode(false); flow wajib
/// memakai sinyal itu untuk menghentikan playback agar audio tidak berlanjut
/// saat pengguna berpindah tab.
void main() {
  testWidgets('Quran flow stops Qari audio when its tab becomes inactive', (
    WidgetTester tester,
  ) async {
    final _FakePlayer player = _FakePlayer();
    final QariAudioService service = _playingService(player);
    final ValueNotifier<bool> active = ValueNotifier<bool>(true);
    addTearDown(service.dispose);
    addTearDown(active.dispose);

    await service.toggle(
      verse: QFlowCorpus.verses.first,
      qariId: 'qari-001',
      qariName: 'Mishari Al-Ajamy',
    );
    expect(service.state.status, QariAudioStatus.playing);

    await tester.pumpWidget(
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: ValueListenableBuilder<bool>(
            valueListenable: active,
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
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 250)),
    );
    await tester.pump();

    active.value = false;
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();

    expect(player.stopCalls, 1);
    expect(service.state.status, QariAudioStatus.idle);
  });

  testWidgets('Scoring a Quran verse stops the active Qari audio', (
    WidgetTester tester,
  ) async {
    final _FakePlayer player = _FakePlayer();
    final QariAudioService service = _playingService(player);
    addTearDown(service.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: QuranStudyFlow(
            db: null,
            settings: const SettingsModel(),
            repository: null,
            studyDecks: const <StudyDeckEntry>[],
            audioService: service,
            onBack: () {},
            onProgressChanged: () {},
          ),
        ),
      ),
    );
    await _waitFor(tester, find.text('Mulai Sesi Hafalan'));
    await tester.ensureVisible(find.text('Mulai Sesi Hafalan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mulai Sesi Hafalan'));
    await _waitFor(tester, find.text('Al-Fatihah : 1'));

    await service.toggle(
      verse: QFlowCorpus.verses.first,
      qariId: 'qari-001',
      qariName: 'Mishari Al-Ajamy',
    );
    expect(service.state.status, QariAudioStatus.playing);

    await tester.tap(find.text('Cukup Ingat'));
    await _waitFor(tester, find.text('Al-Fatihah : 2'));

    expect(player.stopCalls, 1);
    expect(service.state.status, QariAudioStatus.idle);
  });

  testWidgets('Tajwid test mode stops the active Qari audio', (
    WidgetTester tester,
  ) async {
    final _FakePlayer player = _FakePlayer();
    final QariAudioService service = _playingService(player);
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
    await tester.tap(find.byType(Switch));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();

    expect(find.text('MODE TES'), findsOneWidget);
    expect(player.stopCalls, 1);
    expect(service.state.status, QariAudioStatus.idle);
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

  int playCalls = 0;
  int pauseCalls = 0;
  int stopCalls = 0;
  int disposeCalls = 0;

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
  Future<void> pause() async {
    pauseCalls++;
  }

  @override
  Future<void> stop() async {
    stopCalls++;
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
    await _completed.close();
    await _errors.close();
  }
}
