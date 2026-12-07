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
import 'package:sqflite/sqflite.dart';

import 'db_test_utils.dart';

/// Widget test Putaran 86 — Smooth Center Scroll:
/// - aktif: perpindahan ke ayat aktif beranimasi (~380 ms, easeInOutCubic);
/// - nonaktif: lompat langsung tanpa frame perantara;
/// - drag manual & Pause mengalah/membatalkan gulir otomatis;
/// - sorotan ayat aktif tetap jelas di tema terang dan gelap.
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

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> pumpMushaf(
    WidgetTester tester, {
    required bool smooth,
    ThemeData? theme,
  }) async {
    tester.view.physicalSize = const Size(430, 950);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final QariAudioService audio = QariAudioService(
      localStore: _FakeStore(),
      resolveAsset: ({
        required String qariId,
        required String verseKey,
      }) async => null,
      playerFactory: _FakePlayer.new,
    );
    addTearDown(audio.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? QFlowTheme.light,
        home: QuranMushafPage(
          key: UniqueKey(),
          db: db,
          corpus: corpus,
          settings: SettingsModel(
            showTranslation: false,
            smoothCenterScroll: smooth,
          ),
          initialSurah: 1,
          initialAyah: 1,
          audioService: audio,
        ),
      ),
    );
    await settle(tester);
  }

  ScrollPosition flowPosition(WidgetTester tester) {
    final ListView list = tester.widget<ListView>(
      find.byKey(const ValueKey<String>('mushaf-flow')),
    );
    return list.controller!.position;
  }

  /// Memutar ayat 1:1 lalu maju tiga ayat dengan animasi yang sudah selesai,
  /// sehingga posisi awal pengukuran stabil di sekitar ayat 4.
  Future<void> warmUpToVerseFour(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey<String>('mushaf-seal-1')));
    await settle(tester);
    for (int i = 0; i < 3; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await settle(tester);
    }
  }

  testWidgets(
    'smooth aktif: posisi bergerak bertahap lalu berhenti di tengah',
    (WidgetTester tester) async {
      await pumpMushaf(tester, smooth: true);
      await warmUpToVerseFour(tester);

      final ScrollPosition position = flowPosition(tester);
      final double start = position.pixels;
      final List<double> samples = <double>[];

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      for (int i = 0; i < 27; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        samples.add(position.pixels);
      }
      final double at430ms = position.pixels;
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final double finalOffset = position.pixels;

      // Perpindahan nyata dan berakhir di tengah ayat aktif.
      expect((finalOffset - start).abs(), greaterThan(20));
      expect(finalOffset, isNot(start));

      // Masih di tengah animasi pada ~64 ms, belum melompat tuntas.
      expect((samples[3] - finalOffset).abs(), greaterThan(2));

      // Ada beberapa posisi perantara: bukti animasi, bukan lompatan instan.
      final List<double> distinct = <double>[
        for (final double sample in samples)
          if ((sample - start).abs() > 1 && (sample - finalOffset).abs() > 1)
            sample,
      ];
      expect(distinct.length, greaterThanOrEqualTo(3));
      // Perpindahan monoton menuju target (tidak memantul/berbalik arah).
      double previous = start;
      final bool movingForward = finalOffset > start;
      for (final double sample in samples) {
        if (movingForward) {
          expect(sample, greaterThanOrEqualTo(previous - 1));
        } else {
          expect(sample, lessThanOrEqualTo(previous + 1));
        }
        previous = sample;
      }
      // Durasi terukur: setelah 430 ms animasi sudah selesai.
      expect((at430ms - finalOffset).abs(), lessThan(2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('smooth nonaktif: lompat langsung tanpa frame perantara', (
    WidgetTester tester,
  ) async {
    await pumpMushaf(tester, smooth: false);
    await warmUpToVerseFour(tester);

    final ScrollPosition position = flowPosition(tester);
    final double start = position.pixels;

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    for (int i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final double after64ms = position.pixels;
    for (int i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final double finalOffset = position.pixels;

    expect((finalOffset - start).abs(), greaterThan(20));
    // Sudah tuntas dalam <64 ms: tidak ada animasi 380 ms.
    expect((after64ms - finalOffset).abs(), lessThan(1.5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('drag manual mengalahkan animasi dan tidak direbut kembali', (
    WidgetTester tester,
  ) async {
    await pumpMushaf(tester, smooth: true);
    await warmUpToVerseFour(tester);
    final ScrollPosition position = flowPosition(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    // Pengguna menggulir manual ketika animasi masih berjalan.
    await tester.drag(
      find.byKey(const ValueKey<String>('mushaf-flow')),
      const Offset(0, -220),
    );
    await tester.pump();
    final double afterDrag = position.pixels;

    for (int i = 0; i < 35; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    // Animasi lama dibatalkan; posisi tetap di tempat pengguna melepas.
    expect((position.pixels - afterDrag).abs(), lessThan(2));
    // Jendela tahan-gulir habis tanpa menggulir balik ke ayat aktif.
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect((position.pixels - afterDrag).abs(), lessThan(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Pause membatalkan animasi gulir yang sedang berjalan', (
    WidgetTester tester,
  ) async {
    await pumpMushaf(tester, smooth: true);
    await warmUpToVerseFour(tester);
    final ScrollPosition position = flowPosition(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    final Finder pause = find.byKey(
      const ValueKey<String>('mushaf-audio-playpause'),
    );
    expect(pause, findsOneWidget);
    await tester.tap(pause);
    await settle(tester);
    final double afterPause = position.pixels;

    for (int i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect((position.pixels - afterPause).abs(), lessThan(2));
    // Stop juga tidak memulai gulir baru.
    await tester.tap(find.byKey(const ValueKey<String>('mushaf-audio-stop')));
    await settle(tester);
    final double afterStop = position.pixels;
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect((position.pixels - afterStop).abs(), lessThan(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('sorotan ayat aktif jelas di tema terang maupun gelap', (
    WidgetTester tester,
  ) async {
    Future<Color?> activeTint(ThemeData theme) async {
      await pumpMushaf(tester, smooth: true, theme: theme);
      final Container surface = tester.widget<Container>(
        find.byKey(const ValueKey<String>('mushaf-verse-surface-1:1')),
      );
      final BoxDecoration decoration = surface.decoration! as BoxDecoration;
      expect(decoration.border, isNotNull);
      return decoration.color;
    }

    final Color? light = await activeTint(QFlowTheme.light);
    expect(light, isNotNull);
    expect(light!.a, greaterThan(0));

    final Color? dark = await activeTint(QFlowTheme.dark);
    expect(dark, isNotNull);
    expect(dark!.a, greaterThan(0));
    // Tint gelap dibuat lebih tegas agar tetap terbaca di Basalt Night.
    expect(dark.a, greaterThan(light.a));
    expect(tester.takeException(), isNull);
  });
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
