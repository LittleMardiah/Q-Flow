import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_audio_catalog.dart';
import 'package:q_flow/data/audio/qari_audio_player.dart';
import 'package:q_flow/data/audio/qari_audio_service.dart';
import 'package:q_flow/data/audio/qari_local_audio_store.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/quran_mushaf_page.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../widget/db_test_utils.dart';

/// E2E Putaran 85 di atas database + korpus nyata: pintasan keyboard (Space,
/// panah, Ctrl+panah), lompat Juz dari data korpus, jeda otomatis antar-ayat,
/// ringkasan sesi, dan indikator status audio. Player audio dipalsukan agar
/// tidak membutuhkan plugin just_audio di lingkungan test.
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

  Future<void> wait(WidgetTester tester, int milliseconds) async {
    await tester.runAsync(
      () => Future<void>.delayed(Duration(milliseconds: milliseconds)),
    );
    await tester.pump();
  }

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    final DateTime deadline = DateTime.now().add(const Duration(seconds: 20));
    while (DateTime.now().isBefore(deadline)) {
      await wait(tester, 120);
      if (finder.evaluate().isNotEmpty) {
        return;
      }
    }
    throw TestFailure('Timed out waiting for $finder');
  }

  Future<void> settle(WidgetTester tester) async {
    await wait(tester, 350);
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  testWidgets(
    'keyboard, lompat Juz, jeda, status audio, dan ringkasan sesi bekerja',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(430, 950);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final List<_FakePlayer> players = <_FakePlayer>[];
      final QariAudioService service = QariAudioService(
        localStore: _FakeStore(),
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

      await pumpRealAsync(
        tester,
        MaterialApp(
          theme: QFlowTheme.light,
          home: QuranMushafPage(
            db: db,
            corpus: corpus,
            settings: const SettingsModel(showTranslation: false),
            initialSurah: 1,
            initialAyah: 1,
            audioService: service,
          ),
        ),
      );
      await waitFor(
        tester,
        find.byKey(const ValueKey<String>('mushaf-verse-surface-1:1')),
      );
      expect(tester.takeException(), isNull);

      // Space = Play/Pause tanpa fokus mengetik.
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await waitFor(
        tester,
        find.byKey(const ValueKey<String>('mushaf-audio-island')),
      );
      expect(service.state.status, QariAudioStatus.playing);
      expect(service.state.verseId, '1:1');
      expect(tester.takeException(), isNull);

      // Jeda otomatis 2 dtk: ayat berikutnya menunggu, bukan langsung putar.
      await tester.tap(find.byKey(const ValueKey<String>('mushaf-audio-gap')));
      await tester.pump();
      expect(find.text('Jeda 2s'), findsOneWidget);
      players.first.completedController.add(null);
      await settle(tester);
      expect(service.state.verseId, '1:1');
      await tester.pump(const Duration(seconds: 3));
      await settle(tester);
      expect(service.state.verseId, '1:2');

      // Ctrl + panah kanan = surah berikutnya (2:1).
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await waitFor(
        tester,
        find.byKey(const ValueKey<String>('mushaf-verse-surface-2:1')),
      );
      expect(tester.takeException(), isNull);

      // Lompat Juz 1 -> Al-Fatihah 1:1 memakai data korpus.
      final Finder quickJump = find.byKey(
        const ValueKey<String>('mushaf-quick-jump'),
      );
      await tester.ensureVisible(quickJump);
      await tester.pump();
      await tester.tap(quickJump);
      await waitFor(
        tester,
        find.byKey(const ValueKey<String>('mushaf-jump-juz')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('mushaf-jump-juz')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Juz 1').last);
      await waitFor(
        tester,
        find.byKey(const ValueKey<String>('mushaf-verse-surface-1:1')),
      );
      expect(tester.takeException(), isNull);

      // Ringkasan sesi berisi ayat & surah yang sudah dikunjungi.
      final Finder summaryPill = find.byKey(
        const ValueKey<String>('mushaf-session-summary'),
      );
      await tester.ensureVisible(summaryPill);
      await tester.pump();
      await tester.tap(summaryPill);
      await waitFor(
        tester,
        find.byKey(const ValueKey<String>('mushaf-session-summary-sheet')),
      );
      final Text verses = tester.widget<Text>(
        find.byKey(const ValueKey<String>('mushaf-session-verses')),
      );
      expect(verses.data, isNotNull);
      expect(RegExp(r'\d+').firstMatch(verses.data!)!.group(0), isNot('0'));
      final Text surahs = tester.widget<Text>(
        find.byKey(const ValueKey<String>('mushaf-session-surahs')),
      );
      expect(RegExp(r'\d+').firstMatch(surahs.data!)!.group(0), isNot('0'));
      expect(
        find.byKey(const ValueKey<String>('mushaf-session-next')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('mushaf-session-repeat')),
        findsOneWidget,
      );

      // Tutup sheet: tidak ada assertion `PrimaryScrollController` ganda.
      await tester.tapAt(const Offset(8, 8));
      await wait(tester, 250);
      expect(tester.takeException(), isNull);
    },
  );
}

class _FakeStore implements QariLocalAudioStore {
  @override
  Future<String?> findExisting({
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) async {
    return '/tmp/qari/${surahNumber}_$ayah.aac';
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
  final StreamController<void> completedController =
      StreamController<void>.broadcast();
  final StreamController<Object> errorController =
      StreamController<Object>.broadcast();
  bool disposed = false;

  @override
  Stream<void> get completed => completedController.stream;

  @override
  Stream<Object> get errors => errorController.stream;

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
    await completedController.close();
    await errorController.close();
  }
}
