import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_audio_catalog.dart';
import 'package:q_flow/data/audio/qari_audio_player.dart';
import 'package:q_flow/data/audio/qari_audio_service.dart';
import 'package:q_flow/data/audio/qari_local_audio_store.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/presentation/widgets/quran_study_widgets.dart';

const QuranVerse _verse = QuranVerse(
  id: '1:1',
  juz: 1,
  surah: 'Al-Fatihah',
  surahNumber: 1,
  ayah: 1,
  arabic: 'بِسْمِ اللَّهِ',
  translation: 'Dengan nama Allah.',
);

void main() {
  Future<void> pumpButton(WidgetTester tester, QariAudioService service) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: QuranAudioButton(
            db: null,
            verse: _verse,
            audioService: service,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('instant completion shows replay instead of a stuck stop', (
    WidgetTester tester,
  ) async {
    final List<_FakePlayer> players = <_FakePlayer>[];
    final QariAudioService service = QariAudioService(
      localStore: _FakeStore('/tmp/qari/1_1.aac'),
      resolveAsset: ({
        required String qariId,
        required String verseKey,
      }) async => null,
      playerFactory: () {
        final _FakePlayer player = _FakePlayer(completeOnPlay: true);
        players.add(player);
        return player;
      },
    );
    addTearDown(service.dispose);

    await pumpButton(tester, service);
    await tester.tap(find.text('Dengar Qari'));
    await tester.pumpAndSettle();

    expect(find.text('Hentikan'), findsNothing);
    expect(find.text('Putar Ulang'), findsOneWidget);
    expect(players.single.disposed, isTrue);
    expect(service.state.status, QariAudioStatus.completed);
  });

  testWidgets('double tap while audio is loading creates one player', (
    WidgetTester tester,
  ) async {
    final Completer<String?> gate = Completer<String?>();
    final List<_FakePlayer> players = <_FakePlayer>[];
    final QariAudioService service = QariAudioService(
      localStore: _GatedStore(gate),
      resolveAsset: ({
        required String qariId,
        required String verseKey,
      }) async => null,
      playerFactory: () {
        final _FakePlayer player = _FakePlayer();
        players.add(player);
        return player;
      },
    );
    addTearDown(service.dispose);

    await pumpButton(tester, service);
    await tester.tap(find.text('Dengar Qari'));
    // Ketukan kedua datang sebelum frame berikutnya; guard `_busy` harus
    // menahannya alih-alih memulai pemuatan kedua.
    await tester.tap(find.byType(OutlinedButton));

    gate.complete('/tmp/qari/1_1.aac');
    await tester.pumpAndSettle();

    expect(players, hasLength(1));
    expect(find.text('Hentikan'), findsOneWidget);
    expect(service.state.status, QariAudioStatus.playing);
  });

  testWidgets('repeated taps on missing audio never spawn a player', (
    WidgetTester tester,
  ) async {
    int playerFactories = 0;
    final QariAudioService service = QariAudioService(
      localStore: _FakeStore(null),
      resolveAsset: ({
        required String qariId,
        required String verseKey,
      }) async => null,
      playerFactory: () {
        playerFactories++;
        return _FakePlayer();
      },
    );
    addTearDown(service.dispose);

    await pumpButton(tester, service);
    await tester.tap(find.text('Dengar Qari'));
    await tester.pumpAndSettle();
    expect(find.text('Audio Belum Ada'), findsOneWidget);

    for (int i = 0; i < 3; i++) {
      await tester.tap(find.text('Audio Belum Ada'));
      await tester.pumpAndSettle();
      expect(find.text('Dengar Qari'), findsNothing);
      expect(find.text('Audio Belum Ada'), findsOneWidget);
    }

    expect(playerFactories, 0);
    expect(service.state.status, QariAudioStatus.missing);
  });
}

class _FakeStore implements QariLocalAudioStore {
  _FakeStore(this.existingPath);

  final String? existingPath;

  @override
  Future<String?> findExisting({
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) async {
    return existingPath;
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

class _GatedStore implements QariLocalAudioStore {
  _GatedStore(this.gate);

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
  _FakePlayer({this.completeOnPlay = false});

  final bool completeOnPlay;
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
  Future<void> play() async {
    if (completeOnPlay) {
      _completed.add(null);
    }
  }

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
