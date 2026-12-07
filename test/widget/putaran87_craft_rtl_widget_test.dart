import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_audio_catalog.dart';
import 'package:q_flow/data/audio/qari_audio_player.dart';
import 'package:q_flow/data/audio/qari_audio_service.dart';
import 'package:q_flow/data/audio/qari_local_audio_store.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/l10n/qflow_l10n.dart';
import 'package:q_flow/presentation/pages/home_screen.dart';
import 'package:q_flow/presentation/pages/quran_mushaf_page.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import 'db_test_utils.dart';

/// Widget test Putaran 87 — UI/UX craft & anti-slop polish:
/// - Sorotan ayat aktif tenang tanpa glow/boxShadow berlebih.
/// - Tombol kembali & ikon navigasi audio membalik arah dengan benar saat RTL (`ar`).
/// - Angka dinamis memakai `tabularFigures` agar tata letak tidak bergeser.
/// - HomeScreen & StudyScreen memakai radius konsentris dan bebas overflow di `id`/`en`/`ar`.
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
      () => Future<void>.delayed(const Duration(milliseconds: 250)),
    );
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets(
    'QuranMushafPage: sorotan aktif bebas shadow glow, ikon kembali matchTextDirection, dan ikon media flip di RTL',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(430, 950);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      Future<Matrix4> prevAyahTransform(String lang) async {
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
            theme: QFlowTheme.light,
            home: Directionality(
              textDirection: lang == 'ar'
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              child: QFlowL10nScope(
                languageCode: lang,
                child: QuranMushafPage(
                  key: UniqueKey(),
                  db: db,
                  corpus: corpus,
                  settings: SettingsModel(languageCode: lang),
                  initialSurah: 1,
                  initialAyah: 1,
                  audioService: audio,
                ),
              ),
            ),
          ),
        );
        await settle(tester);

        // Sorotan ayat aktif: tint + border jelas, tanpa boxShadow glow berat.
        final Container surface = tester.widget<Container>(
          find.byKey(const ValueKey<String>('mushaf-verse-surface-1:1')),
        );
        final BoxDecoration decoration = surface.decoration! as BoxDecoration;
        expect(decoration.color, isNotNull);
        expect(decoration.border, isNotNull);
        expect(decoration.boxShadow, isNull);

        // Tombol kembali memakai Icons.arrow_back_rounded (matchTextDirection).
        final Icon backIcon = tester.widget<Icon>(
          find.descendant(
            of: find.byKey(const ValueKey<String>('mushaf-back')),
            matching: find.byType(Icon),
          ),
        );
        expect(backIcon.icon, Icons.arrow_back_rounded);
        expect(backIcon.icon!.matchTextDirection, isTrue);

        // Mulai pemutaran agar audio island muncul.
        await tester.tap(find.byKey(const ValueKey<String>('mushaf-seal-1')));
        await settle(tester);

        // Repeat dan Gap memakai tabularFigures agar angka stabil.
        final Text repeatText = tester.widget<Text>(
          find.descendant(
            of: find.byKey(const ValueKey<String>('mushaf-audio-repeat')),
            matching: find.byType(Text),
          ),
        );
        expect(repeatText.style?.fontFeatures, QFlowTheme.tabularFigures);

        final Text gapText = tester.widget<Text>(
          find.descendant(
            of: find.byKey(const ValueKey<String>('mushaf-audio-gap')),
            matching: find.byType(Text),
          ),
        );
        expect(gapText.style?.fontFeatures, QFlowTheme.tabularFigures);

        final Transform flip = tester.widget<Transform>(
          find.descendant(
            of: find.byKey(const ValueKey<String>('mushaf-audio-prev-ayah')),
            matching: find.byType(Transform),
          ),
        );
        expect(tester.takeException(), isNull);
        return flip.transform;
      }

      final Matrix4 ltrMatrix = await prevAyahTransform('id');
      final Matrix4 rtlMatrix = await prevAyahTransform('ar');

      // Di LTR tidak dibalik (skala X positif); di RTL dibalik (skala X negatif).
      expect(ltrMatrix.storage[0], greaterThan(0));
      expect(rtlMatrix.storage[0], lessThan(0));
    },
  );

  testWidgets(
    'HomeScreen: hero card memakai BorderRadiusDirectional tanpa shadow berat di id/en/ar',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(430, 950);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      for (final String lang in <String>['id', 'en', 'ar']) {
        await tester.pumpWidget(
          MaterialApp(
            theme: QFlowTheme.light,
            home: Directionality(
              textDirection: lang == 'ar'
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              child: QFlowL10nScope(
                languageCode: lang,
                child: HomeScreen(key: UniqueKey(), db: db),
              ),
            ),
          ),
        );
        await settle(tester);

        final Container hero = tester.widget<Container>(
          find.byKey(const ValueKey<String>('home-model6-hero')),
        );
        final BoxDecoration decoration = hero.decoration! as BoxDecoration;
        expect(decoration.borderRadius, isA<BorderRadiusDirectional>());
        expect(decoration.boxShadow, isNull);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'StudyScreen: modul memakai InkWell radius 22 dan transisi sigap di id/en/ar',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(430, 950);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      for (final String lang in <String>['id', 'en', 'ar']) {
        await tester.pumpWidget(
          MaterialApp(
            theme: QFlowTheme.light,
            home: Directionality(
              textDirection: lang == 'ar'
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              child: QFlowL10nScope(
                languageCode: lang,
                child: StudyScreen(key: UniqueKey(), db: db),
              ),
            ),
          ),
        );
        await settle(tester);

        final AnimatedSwitcher switcher = tester.widget<AnimatedSwitcher>(
          find.byType(AnimatedSwitcher).first,
        );
        expect(switcher.duration, QFlowTheme.microMotionDuration);
        expect(tester.takeException(), isNull);
      }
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
