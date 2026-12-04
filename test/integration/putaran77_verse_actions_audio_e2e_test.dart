import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_audio_player.dart';
import 'package:q_flow/data/audio/qari_audio_service.dart';
import 'package:q_flow/data/audio/qari_local_audio_store.dart';
import 'package:q_flow/data/audio/qari_profiles.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/l10n/qflow_l10n.dart';
import 'package:q_flow/presentation/pages/quran_mushaf_page.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';

class _EmptyLocalStore implements QariLocalAudioStore {
  @override
  Future<String?> findExisting({
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) async => null;

  @override
  Future<String> cacheAsset(
    dynamic asset, {
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) async => '';
}

class _FakeStreamingPlayer implements QariAudioPlayer {
  _FakeStreamingPlayer({this.failOnLoad = false});

  final bool failOnLoad;
  String? loadedPath;
  bool played = false;
  final StreamController<void> _completed = StreamController<void>.broadcast();
  final StreamController<Object> _errors = StreamController<Object>.broadcast();

  @override
  Stream<void> get completed => _completed.stream;

  @override
  Stream<Object> get errors => _errors.stream;

  @override
  Future<void> setFilePath(String path) async {
    if (failOnLoad) {
      throw Exception('Network offline');
    }
    loadedPath = path;
  }

  @override
  Future<void> play() async {
    played = true;
  }

  @override
  Future<void> pause() async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {
    await _completed.close();
    await _errors.close();
  }
}

/// Regresi Putaran 77:
/// 1. Endpoint streaming resmi per-ayat (`QariProfiles.streamUrlFor`) untuk
///    `qari-alafasy` dan `qari-maher` + fallback aman saat offline/gagal.
/// 2. Bottom sheet aksi ayat di `QuranMushafPage` (Putar Ayat, Salin Ayat,
///    Salin Terjemahan, Bagikan Ayat) dalam bahasa ID/EN dan aman di 320px @200%.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<String> loadAssetFromDisk() {
    return File(QuranCorpusRepository.assetPath).readAsString();
  }

  group('Putaran 77 — streaming audio Qari resmi & fallback offline', () {
    test('QariProfiles.streamUrlFor menghasilkan URL EveryAyah valid', () {
      expect(
        QariProfiles.streamUrlFor(
          qariId: 'qari-alafasy',
          surahNumber: 1,
          ayah: 1,
        ),
        'https://everyayah.com/data/Alafasy_128kbps/001001.mp3',
      );
      expect(
        QariProfiles.streamUrlFor(
          qariId: 'qari-alafasy',
          surahNumber: 2,
          ayah: 255,
        ),
        'https://everyayah.com/data/Alafasy_128kbps/002255.mp3',
      );
      expect(
        QariProfiles.streamUrlFor(
          qariId: 'qari-maher',
          surahNumber: 114,
          ayah: 6,
        ),
        'https://everyayah.com/data/MaherAlMuaiqly128kbps/114006.mp3',
      );
      expect(
        QariProfiles.streamUrlFor(
          qariId: 'qari-unknown',
          surahNumber: 1,
          ayah: 1,
        ),
        isNull,
      );
      expect(
        QariProfiles.streamUrlFor(
          qariId: 'qari-alafasy',
          surahNumber: 0,
          ayah: 1,
        ),
        isNull,
      );
    });

    test(
      'QariAudioService memutar stream URL dan menangani offline dengan aman',
      () async {
        final _FakeStreamingPlayer okPlayer = _FakeStreamingPlayer();
        final QariAudioService service = QariAudioService(
          resolveAsset: ({
            required String qariId,
            required String verseKey,
          }) async => null,
          resolveStreamUrl:
              ({required String qariId, required QuranVerse verse}) =>
                  QariProfiles.streamUrlFor(
                    qariId: qariId,
                    surahNumber: verse.surahNumber ?? 1,
                    ayah: verse.ayah,
                  ),
          localStore: _EmptyLocalStore(),
          playerFactory: () => okPlayer,
        );
        addTearDown(service.dispose);

        const QuranVerse verse = QuranVerse(
          id: '1:1',
          juz: 1,
          surah: 'Al-Fatihah',
          surahNumber: 1,
          ayah: 1,
          arabic: 'بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ',
          translation: 'Dengan nama Allah Yang Maha Pengasih, Maha Penyayang.',
        );

        final QariAudioResult ok = await service.toggle(
          verse: verse,
          qariId: 'qari-alafasy',
          qariName: 'Mishary Rashid Alafasy',
        );
        expect(ok.status, QariAudioStatus.playing);
        expect(
          okPlayer.loadedPath,
          'https://everyayah.com/data/Alafasy_128kbps/001001.mp3',
        );
        expect(okPlayer.played, isTrue);

        final QariAudioService offlineService = QariAudioService(
          resolveAsset: ({
            required String qariId,
            required String verseKey,
          }) async => null,
          resolveStreamUrl:
              ({required String qariId, required QuranVerse verse}) =>
                  QariProfiles.streamUrlFor(
                    qariId: qariId,
                    surahNumber: verse.surahNumber ?? 1,
                    ayah: verse.ayah,
                  ),
          localStore: _EmptyLocalStore(),
          playerFactory: () => _FakeStreamingPlayer(failOnLoad: true),
        );
        addTearDown(offlineService.dispose);

        final QariAudioResult offline = await offlineService.toggle(
          verse: verse,
          qariId: 'qari-alafasy',
          qariName: 'Mishary Rashid Alafasy',
        );
        expect(offline.status, QariAudioStatus.error);
        expect(offline.message, isNotNull);
      },
    );
  });

  group('Putaran 77 — bottom sheet aksi ayat di QuranMushafPage', () {
    testWidgets(
      'ketuk ayat membuka bottom sheet (Putar, Salin Ayat, Salin Terjemahan, Bagikan)',
      (WidgetTester tester) async {
        String? copiedClipboard;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (MethodCall call) async {
            if (call.method == 'Clipboard.setData') {
              final Map<Object?, Object?> args =
                  call.arguments as Map<Object?, Object?>;
              copiedClipboard = args['text'] as String?;
            }
            return null;
          },
        );
        addTearDown(() {
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          );
        });

        final QuranCorpusRepository repo = QuranCorpusRepository(
          db: null,
          loadAssetJson: loadAssetFromDisk,
          loadFullCorpusFromAsset: true,
        );
        await tester.runAsync(repo.initialize);

        final _FakeStreamingPlayer player = _FakeStreamingPlayer();
        final QariAudioService audio = QariAudioService(
          resolveAsset: ({
            required String qariId,
            required String verseKey,
          }) async => null,
          resolveStreamUrl:
              ({required String qariId, required QuranVerse verse}) =>
                  QariProfiles.streamUrlFor(
                    qariId: qariId,
                    surahNumber: verse.surahNumber ?? 1,
                    ayah: verse.ayah,
                  ),
          localStore: _EmptyLocalStore(),
          playerFactory: () => player,
        );
        addTearDown(audio.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: QFlowTheme.light,
            home: QFlowL10nScope(
              languageCode: 'id',
              child: QuranMushafPage(
                db: null,
                corpus: repo,
                audioService: audio,
                settings: const SettingsModel(),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)),
        );
        await tester.pump();

        Future<void> tapVerse1() async {
          final Finder verseFinder = find.byKey(
            const ValueKey<String>('mushaf-verse-1:1'),
          );
          await tester.tapAt(
            tester.getTopLeft(verseFinder) + const Offset(8, 8),
          );
          await tester.pumpAndSettle();
        }

        // Ketuk ayat 1:1 -> bottom sheet muncul dengan 4 aksi.
        await tapVerse1();

        expect(
          find.byKey(const ValueKey<String>('mushaf-verse-action-sheet')),
          findsOneWidget,
        );
        expect(find.text('Putar Ayat'), findsOneWidget);
        expect(find.text('Salin Ayat'), findsOneWidget);
        expect(find.text('Salin Terjemahan'), findsOneWidget);
        expect(find.text('Bagikan Ayat'), findsOneWidget);

        // 1. Putar Ayat memicu audio Qari aktif.
        await tester.tap(
          find.byKey(const ValueKey<String>('mushaf-action-play')),
        );
        await tester.pumpAndSettle();
        expect(player.played, isTrue);
        expect(
          find.byKey(const ValueKey<String>('mushaf-audio-island')),
          findsOneWidget,
        );

        // 2. Salin Ayat menyalin teks Arab ke clipboard.
        await tapVerse1();
        await tester.tap(
          find.byKey(const ValueKey<String>('mushaf-action-copy-arabic')),
        );
        await tester.pumpAndSettle();
        expect(copiedClipboard, contains('بِسۡمِ'));

        // 3. Bagikan Ayat menyalin teks siap bagikan (Arab + terjemahan + referensi).
        await tapVerse1();
        await tester.tap(
          find.byKey(const ValueKey<String>('mushaf-action-share')),
        );
        await tester.pumpAndSettle();
        expect(copiedClipboard, contains('QS. Al-Fatihah : 1'));
      },
    );

    testWidgets(
      'bottom sheet aksi ayat mendukung bahasa Inggris dan bebas overflow di 320px @200%',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final QuranCorpusRepository repo = QuranCorpusRepository(
          db: null,
          loadAssetJson: loadAssetFromDisk,
          loadFullCorpusFromAsset: true,
        );
        await tester.runAsync(repo.initialize);

        await tester.pumpWidget(
          MaterialApp(
            theme: QFlowTheme.dark,
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(2.0),
              ),
              child: QFlowL10nScope(
                languageCode: 'en',
                child: QuranMushafPage(
                  db: null,
                  corpus: repo,
                  settings: const SettingsModel(languageCode: 'en'),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)),
        );
        await tester.pump();

        final Finder verseFinder = find.byKey(
          const ValueKey<String>('mushaf-verse-1:1'),
        );
        await tester.scrollUntilVisible(
          verseFinder,
          180,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tapAt(tester.getTopLeft(verseFinder) + const Offset(8, 8));
        await tester.pumpAndSettle();

        expect(find.text('Play Verse'), findsOneWidget);
        expect(find.text('Copy Verse'), findsOneWidget);
        expect(find.text('Copy Translation'), findsOneWidget);
        expect(find.text('Share Verse'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
