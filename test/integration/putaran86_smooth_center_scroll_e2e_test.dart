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
import 'package:q_flow/presentation/pages/settings_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../widget/db_test_utils.dart';

/// E2E Putaran 86 di atas database + korpus nyata:
/// toggle Smooth Center Scroll di Setelan tersimpan ke preferensi lokal dan
/// langsung mengubah perilaku gulir halaman Quran (halus vs lompat), tanpa
/// assertion `PrimaryScrollController` ganda.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const ValueKey<String> switchKey = ValueKey<String>(
    'settings-smooth-center-scroll',
  );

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

  Future<void> settle(WidgetTester tester) async {
    await wait(tester, 250);
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  testWidgets(
    'toggle Setelan tersimpan lalu mengubah gulir halaman Quran jadi instan',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(430, 950);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      // 1) Preferensi bawaan aktif dan label Setelan berbahasa Inggris.
      final SettingsModel initial = await realAsync(
        tester,
        () => settingsRepo.getSettings(SettingsRepositoryImpl.defaultUserId),
      );
      expect(initial.smoothCenterScroll, isTrue);
      await tester.pumpWidget(
        MaterialApp(
          theme: QFlowTheme.light,
          home: QFlowL10nScope(
            languageCode: 'en',
            child: SettingsScreen(db: db),
          ),
        ),
      );
      await wait(tester, 400);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.scrollUntilVisible(
        find.byKey(switchKey),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.byKey(switchKey));
      await tester.pump();
      expect(
        find.descendant(
          of: find.byKey(switchKey),
          matching: find.text('Smooth Center Scroll'),
        ),
        findsOneWidget,
      );
      expect(
        tester.widget<SwitchListTile>(find.byKey(switchKey)).value,
        isTrue,
      );

      // 2) Ketuk switch: nilai off benar-benar tersimpan ke DB lokal.
      await tester.tap(find.byKey(switchKey));
      await wait(tester, 400);
      await tester.pump(const Duration(milliseconds: 300));
      if (find.byKey(switchKey).evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          find.byKey(switchKey),
          180,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(find.byKey(switchKey));
        await tester.pump();
      }
      expect(
        tester.widget<SwitchListTile>(find.byKey(switchKey)).value,
        isFalse,
      );
      final SettingsModel stored = await realAsync(
        tester,
        () => settingsRepo.getSettings(SettingsRepositoryImpl.defaultUserId),
      );
      expect(stored.smoothCenterScroll, isFalse);
      final List<Map<String, Object?>> rows = await realAsync(
        tester,
        () => db.query(
          'settings',
          columns: const <String>['smooth_center_scroll'],
          where: 'user_id = ?',
          whereArgs: const <Object?>[SettingsRepositoryImpl.defaultUserId],
        ),
      );
      expect(rows.first['smooth_center_scroll'], 0);

      // 3) Halaman Quran memakai preferensi tersimpan (instan) lalu diaktifkan
      //    lagi lewat settingsListenable yang sama seperti layar Setelan.
      final ValueNotifier<SettingsModel> live = ValueNotifier<SettingsModel>(
        stored,
      );
      addTearDown(live.dispose);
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
          theme: QFlowTheme.light,
          home: QuranMushafPage(
            key: UniqueKey(),
            db: db,
            corpus: corpus,
            settings: stored,
            settingsListenable: live,
            initialSurah: 1,
            initialAyah: 1,
            audioService: audio,
          ),
        ),
      );
      await waitFor(
        tester,
        find.byKey(const ValueKey<String>('mushaf-verse-surface-1:1')),
      );

      ScrollPosition flow() => tester
          .widget<ListView>(find.byKey(const ValueKey<String>('mushaf-flow')))
          .controller!
          .position;

      Future<void> nextVerseInstantly() async {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        for (int i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
      }

      // Mulai pemutaran agar Center Focus aktif, lalu maju beberapa ayat.
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await waitFor(
        tester,
        find.byKey(const ValueKey<String>('mushaf-audio-island')),
      );
      for (int i = 0; i < 3; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await settle(tester);
      }

      // Preferensi off: posisi sudah final dalam <64 ms (tanpa animasi).
      final double beforeInstant = flow().pixels;
      await nextVerseInstantly();
      final double afterInstant = flow().pixels;
      for (int i = 0; i < 25; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect((afterInstant - beforeInstant).abs(), greaterThan(10));
      expect((flow().pixels - afterInstant).abs(), lessThan(2));

      // Aktifkan lagi lewat notifier (jalur yang sama dengan layar Setelan).
      live.value = stored.copyWith(smoothCenterScroll: true);
      await tester.pump();
      await settle(tester);

      final double beforeSmooth = flow().pixels;
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      for (int i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final double midAnimation = flow().pixels;
      for (int i = 0; i < 27; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final double afterSmooth = flow().pixels;
      expect((afterSmooth - beforeSmooth).abs(), greaterThan(10));
      // Masih di tengah animasi pada ~64 ms: bukti gulir halus.
      expect((midAnimation - afterSmooth).abs(), greaterThan(2));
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
