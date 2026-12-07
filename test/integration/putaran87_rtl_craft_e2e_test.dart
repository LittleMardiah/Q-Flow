import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_audio_catalog.dart';
import 'package:q_flow/data/audio/qari_audio_player.dart';
import 'package:q_flow/data/audio/qari_audio_service.dart';
import 'package:q_flow/data/audio/qari_local_audio_store.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/settings_repository_impl.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/l10n/qflow_l10n.dart';
import 'package:q_flow/presentation/pages/quran_mushaf_page.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../widget/db_test_utils.dart';

/// E2E Putaran 87 — alur murojaah penuh dalam mode Arab (RTL):
/// preferensi tersimpan (`ar`), pemutaran audio, flip ikon arah RTL,
/// ringkasan sesi dengan angka tabular, dan navigasi ayat tanpa regresi
/// scroll maupun assertion `PrimaryScrollController`.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late QuranCorpusRepository corpus;
  late SettingsRepositoryImpl settingsRepo;

  setUp(() async {
    db = await openTestDatabase();
    corpus = QuranCorpusRepository(db: db);
    await corpus.initialize();
    settingsRepo = SettingsRepositoryImpl(db);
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

  testWidgets(
    'murojaah Arab (RTL) memutar ayat, membalik ikon arah, menampilkan ringkasan sesi tabular, dan berpindah ayat bersih',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(430, 950);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await realAsync(
        tester,
        () => settingsRepo.updateSetting(
          SettingsRepositoryImpl.defaultUserId,
          'languageCode',
          'ar',
        ),
      );
      final SettingsModel stored = await realAsync(
        tester,
        () => settingsRepo.getSettings(SettingsRepositoryImpl.defaultUserId),
      );
      expect(stored.languageCode, 'ar');

      final QariAudioService audio = QariAudioService(
        localStore: _FakeStore(),
        resolveAsset: ({
          required String qariId,
          required String verseKey,
        }) async => null,
        playerFactory: _FakePlayer.new,
      );
      addTearDown(audio.dispose);

      await pumpRealAsync(
        tester,
        MaterialApp(
          theme: QFlowTheme.dark,
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: QFlowL10nScope(
              languageCode: 'ar',
              child: QuranMushafPage(
                key: UniqueKey(),
                db: db,
                corpus: corpus,
                settings: stored,
                initialSurah: 1,
                initialAyah: 1,
                audioService: audio,
              ),
            ),
          ),
        ),
      );
      await waitFor(
        tester,
        find.byKey(const ValueKey<String>('mushaf-verse-surface-1:1')),
      );

      // Mulai pemutaran dengan pintasan Space lalu verifikasi island RTL.
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await waitFor(
        tester,
        find.byKey(const ValueKey<String>('mushaf-audio-island')),
      );

      final Transform nextAyahFlip = tester.widget<Transform>(
        find.descendant(
          of: find.byKey(const ValueKey<String>('mushaf-audio-next-ayah')),
          matching: find.byType(Transform),
        ),
      );
      expect(nextAyahFlip.transform.storage[0], lessThan(0));

      // Pindah ke ayat berikutnya via tombol audio next-ayah.
      await tester.tap(
        find.byKey(const ValueKey<String>('mushaf-audio-next-ayah')),
      );
      await wait(tester, 250);
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(audio.state.verseId, '1:2');

      // Buka Ringkasan Sesi dalam bahasa Arab dan cek angka tabular + tombol lanjut RTL.
      final Finder summaryPill = find.byKey(
        const ValueKey<String>('mushaf-session-summary'),
      );
      await tester.ensureVisible(summaryPill);
      await tester.pump();
      await tester.tap(summaryPill);
      await waitFor(
        tester,
        find.byKey(const ValueKey<String>('mushaf-session-verses')),
      );
      final Text versesText = tester.widget<Text>(
        find.byKey(const ValueKey<String>('mushaf-session-verses')),
      );
      expect(versesText.style?.fontFeatures, QFlowTheme.tabularFigures);
      expect(versesText.data, contains('2'));

      final Transform sessionNextFlip = tester.widget<Transform>(
        find.descendant(
          of: find.byKey(const ValueKey<String>('mushaf-session-next')),
          matching: find.byType(Transform),
        ),
      );
      expect(sessionNextFlip.transform.storage[0], lessThan(0));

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
