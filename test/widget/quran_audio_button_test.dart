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
  id: 'fatihah-1',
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

  testWidgets('plays, pauses, resumes, and replays with one active player', (
    WidgetTester tester,
  ) async {
    final _FakeLocalStore store = _FakeLocalStore()
      ..existingPath = '/tmp/qari/1_1.aac';
    final List<_FakePlayer> players = <_FakePlayer>[];
    final QariAudioService service = QariAudioService(
      localStore: store,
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
    expect(find.text('Dengar Qari'), findsOneWidget);

    await tester.tap(find.text('Dengar Qari'));
    await tester.pumpAndSettle();
    expect(find.text('Hentikan'), findsOneWidget);
    expect(players, hasLength(1));
    expect(players.single.playing, isTrue);

    await tester.tap(find.text('Hentikan'));
    await tester.pumpAndSettle();
    expect(find.text('Lanjutkan'), findsOneWidget);
    expect(players.single.playing, isFalse);

    await tester.tap(find.text('Lanjutkan'));
    await tester.pumpAndSettle();
    expect(find.text('Hentikan'), findsOneWidget);

    players.single.completedController.add(null);
    await tester.pump();
    await tester.pump();
    expect(find.text('Putar Ulang'), findsOneWidget);

    await tester.tap(find.byType(OutlinedButton));
    await tester.pumpAndSettle();
    expect(find.text('Hentikan'), findsOneWidget);
    expect(players, hasLength(2));
  });

  testWidgets('external stop resets the button and disposes the player', (
    WidgetTester tester,
  ) async {
    final _FakeLocalStore store = _FakeLocalStore()
      ..existingPath = '/tmp/qari/1_1.aac';
    final List<_FakePlayer> players = <_FakePlayer>[];
    final QariAudioService service = QariAudioService(
      localStore: store,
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
    await tester.pumpAndSettle();
    expect(find.text('Hentikan'), findsOneWidget);

    await service.stop();
    await tester.pumpAndSettle();

    expect(find.text('Dengar Qari'), findsOneWidget);
    expect(find.text('Hentikan'), findsNothing);
    expect(players.single.disposed, isTrue);
    expect(service.state.status, QariAudioStatus.idle);
  });

  testWidgets('shows an honest missing status and message', (
    WidgetTester tester,
  ) async {
    final QariAudioService service = QariAudioService(
      localStore: _FakeLocalStore(),
      resolveAsset: ({
        required String qariId,
        required String verseKey,
      }) async => null,
      playerFactory: _FakePlayer.new,
    );
    addTearDown(service.dispose);

    await pumpButton(tester, service);
    await tester.tap(find.text('Dengar Qari'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Audio Belum Ada'), findsOneWidget);
    expect(find.textContaining('belum tersedia di perangkat'), findsOneWidget);
  });
}

class _FakeLocalStore implements QariLocalAudioStore {
  String? existingPath;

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
    return '/tmp/qari/${asset.fileName}';
  }
}

class _FakePlayer implements QariAudioPlayer {
  final StreamController<void> completedController =
      StreamController<void>.broadcast();
  final StreamController<Object> errorController =
      StreamController<Object>.broadcast();

  bool playing = false;
  bool disposed = false;

  @override
  Stream<void> get completed => completedController.stream;

  @override
  Stream<Object> get errors => errorController.stream;

  @override
  Future<void> setFilePath(String path) async {}

  @override
  Future<void> play() async {
    playing = true;
  }

  @override
  Future<void> pause() async {
    playing = false;
  }

  @override
  Future<void> stop() async {
    playing = false;
  }

  @override
  Future<void> dispose() async {
    if (disposed) {
      return;
    }
    disposed = true;
    await completedController.close();
    await errorController.close();
  }
}
