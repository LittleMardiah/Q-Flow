import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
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
import 'package:q_flow/presentation/pages/settings_screen.dart';
import 'package:q_flow/presentation/pages/stats_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/main_scaffold.dart';

/// Mensimulasikan perilaku `path_provider` di Flutter Web yang melempar
/// error saat `getApplicationDocumentsDirectory()` dipanggil.
class _ThrowingWebLocalStore implements QariLocalAudioStore {
  @override
  Future<String?> findExisting({
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) async {
    throw UnsupportedError('MissingPluginException: path_provider on Web');
  }

  @override
  Future<String?> cacheAsset(
    dynamic asset, {
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) async {
    throw UnsupportedError('MissingPluginException: path_provider on Web');
  }
}

class _SelectiveFailPlayer implements QariAudioPlayer {
  _SelectiveFailPlayer({required this.shouldFail, required this.attempted});

  final bool Function(String path) shouldFail;
  final List<String> attempted;
  bool played = false;
  final StreamController<void> _completed = StreamController<void>.broadcast();
  final StreamController<Object> _errors = StreamController<Object>.broadcast();

  @override
  Stream<void> get completed => _completed.stream;

  @override
  Stream<Object> get errors => _errors.stream;

  @override
  Future<void> setFilePath(String path) async {
    attempted.add(path);
    if (shouldFail(path)) {
      throw Exception('Simulated network/CORS error for $path');
    }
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

/// Regresi Putaran 78:
/// 1. Pemutaran audio Qari tetap berlanjut ke streaming ketika storage lokal
///    gagal (kondisi Web/path_provider), otomatis berpindah ke URL cadangan
///    `verses.quran.com` bila URL utama gagal, dan memberi pesan jaringan yang
///    jelas saat semua host gagal.
/// 2. Tombol menu aksi ayat (`mushaf-verse-menu-<id>` & `mushaf-focus-menu-<id>`)
///    selalu membuka bottom sheet secara responsif di Lembaran & Fokus Ayat.
/// 3. Sinkronisasi bahasa penuh untuk `id`, `en`, dan `ar` (Arab) pada
///    `MainScaffold`, `StatsScreen`, `SettingsScreen`, dan `QuranMushafPage`.
/// 4. Kontrol ukuran huruf Arab tambah/kurang (`ع-` / `ع+` di header & `-`/`+`
///    di Setelan) aman dan bebas overflow pada 320px @200%.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<String> loadAssetFromDisk() {
    return File(QuranCorpusRepository.assetPath).readAsString();
  }

  const QuranVerse fatihah1 = QuranVerse(
    id: '1:1',
    juz: 1,
    surah: 'Al-Fatihah',
    surahNumber: 1,
    ayah: 1,
    arabic: 'بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ',
    translation: 'Dengan nama Allah Yang Maha Pengasih, Maha Penyayang.',
  );

  group('Putaran 78 — audio Web/mobile fallback & multi-CDN', () {
    test(
      'streamUrlsFor menyediakan host utama EveryAyah & cadangan Quran.com',
      () {
        expect(
          QariProfiles.streamUrlsFor(
            qariId: 'qari-alafasy',
            surahNumber: 1,
            ayah: 1,
          ),
          <String>[
            'https://everyayah.com/data/Alafasy_128kbps/001001.mp3',
            'https://verses.quran.com/Alafasy/mp3/001001.mp3',
          ],
        );
        expect(
          QariProfiles.streamUrlsFor(
            qariId: 'qari-maher',
            surahNumber: 2,
            ayah: 255,
          ),
          <String>[
            'https://everyayah.com/data/MaherAlMuaiqly128kbps/002255.mp3',
            'https://verses.quran.com/MaherAlMuaiqly/mp3/002255.mp3',
          ],
        );
      },
    );

    test('tetap memutar via cadangan CDN walau localStore melempar error Web & host utama gagal', () async {
      final List<String> attempted = <String>[];
      final QariAudioService service = QariAudioService(
        resolveAsset: ({
          required String qariId,
          required String verseKey,
        }) async => null,
        resolveStreamUrls:
            ({required String qariId, required QuranVerse verse}) =>
                QariProfiles.streamUrlsFor(
                  qariId: qariId,
                  surahNumber: verse.surahNumber ?? 1,
                  ayah: verse.ayah,
                ),
        localStore: _ThrowingWebLocalStore(),
        playerFactory: () => _SelectiveFailPlayer(
          attempted: attempted,
          shouldFail: (String url) => url.contains('everyayah.com'),
        ),
      );
      addTearDown(service.dispose);

      final QariAudioResult res = await service.toggle(
        verse: fatihah1,
        qariId: 'qari-alafasy',
        qariName: 'Mishary Rashid Alafasy',
      );
      expect(res.status, QariAudioStatus.playing);
      expect(attempted, <String>[
        'https://everyayah.com/data/Alafasy_128kbps/001001.mp3',
        'https://verses.quran.com/Alafasy/mp3/001001.mp3',
      ]);
    });

    test(
      'memberi pesan error jaringan/stream yang jelas bila seluruh host gagal',
      () async {
        final List<String> attempted = <String>[];
        final QariAudioService service = QariAudioService(
          resolveAsset: ({
            required String qariId,
            required String verseKey,
          }) async => null,
          resolveStreamUrls:
              ({required String qariId, required QuranVerse verse}) =>
                  QariProfiles.streamUrlsFor(
                    qariId: qariId,
                    surahNumber: verse.surahNumber ?? 1,
                    ayah: verse.ayah,
                  ),
          localStore: _ThrowingWebLocalStore(),
          playerFactory: () => _SelectiveFailPlayer(
            attempted: attempted,
            shouldFail: (_) => true,
          ),
        );
        addTearDown(service.dispose);

        final QariAudioResult res = await service.toggle(
          verse: fatihah1,
          qariId: 'qari-maher',
          qariName: 'Maher Al Muaiqly',
        );
        expect(res.status, QariAudioStatus.error);
        expect(res.message, contains('koneksi internet'));
        expect(attempted, hasLength(2));
      },
    );
  });

  group('Putaran 78 — tombol menu aksi ayat di Lembaran & Fokus Ayat', () {
    testWidgets(
      'ikon aksi ayat membuka bottom sheet di mode Lembaran maupun Fokus Ayat',
      (WidgetTester tester) async {
        final QuranCorpusRepository repo = QuranCorpusRepository(
          db: null,
          loadAssetJson: loadAssetFromDisk,
          loadFullCorpusFromAsset: true,
        );
        await tester.runAsync(repo.initialize);

        await tester.pumpWidget(
          MaterialApp(
            theme: QFlowTheme.light,
            home: QFlowL10nScope(
              languageCode: 'id',
              child: QuranMushafPage(
                db: null,
                corpus: repo,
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

        // Mode Lembaran: ketuk ikon aksi ayat 1:1.
        await tester.tap(
          find.byKey(const ValueKey<String>('mushaf-verse-menu-1:1')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('mushaf-verse-action-sheet')),
          findsOneWidget,
        );
        expect(find.text('Putar Ayat'), findsOneWidget);

        // Tutup bottom sheet lalu pindah ke mode Fokus Ayat.
        Navigator.of(tester.element(find.byType(QuranMushafPage))).pop();
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey<String>('mushaf-mode-focus')),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey<String>('mushaf-focus-menu-1:1')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('mushaf-verse-action-sheet')),
          findsOneWidget,
        );
        expect(find.text('Bagikan Ayat'), findsOneWidget);
      },
    );
  });

  group('Putaran 78 — sinkronisasi bahasa penuh (id, en, ar)', () {
    testWidgets(
      'StatsScreen dan SettingsScreen tersinkron penuh dalam bahasa Arab (ar)',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: QFlowTheme.light,
            home: QFlowL10nScope(
              languageCode: 'ar',
              child: const StatsScreen(db: null, allowEmptyWhenNoDb: true),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('نظرة عامة'), findsOneWidget);
        expect(find.text('الدراسة'), findsOneWidget);
        expect(find.text('الاستبقاء'), findsOneWidget);
        expect(find.text('معامل السهولة'), findsOneWidget);
        expect(find.text('السلسلة'), findsOneWidget);
        expect(
          find.textContaining('لا توجد بيانات مراجعة بعد'),
          findsOneWidget,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: QFlowTheme.light,
            home: QFlowL10nScope(
              languageCode: 'ar',
              child: const SettingsScreen(db: null),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('المظهر'), findsOneWidget);
        expect(find.text('اللغة'), findsOneWidget);
        expect(find.text('السمة'), findsOneWidget);
      },
    );

    testWidgets(
      'memilih bahasa Arab (ar) di SettingsScreen langsung memperbarui MainScaffold',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: QFlowTheme.light,
            home: const MainScaffold(db: null),
          ),
        );
        await tester.pump();

        // Buka tab Setelan.
        await tester.tap(
          find.byKey(const ValueKey<String>('main-settings-shortcut')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        // Buka dialog Language lalu pilih العربية (ar) dan simpan.
        await tester.tap(find.text('Language'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('العربية'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();

        // Seluruh chrome MainScaffold langsung beralih ke bahasa Arab.
        expect(find.text('الرئيسية'), findsOneWidget);
        expect(find.text('القرآن'), findsOneWidget);
        expect(find.text('التدريب'), findsOneWidget);
        expect(find.text('المراجعة'), findsOneWidget);
        expect(find.text('المظهر'), findsOneWidget);
      },
    );
  });

  group('Putaran 78 — kontrol ukuran huruf Arab tambah & kurang (-/+)', () {
    testWidgets(
      'tombol header ع- dan ع+ menaikkan lalu menurunkan ukuran huruf Arab secara konsisten dan aman di 320px @200%',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        SettingsModel? latest;
        await tester.pumpWidget(
          MaterialApp(
            theme: QFlowTheme.light,
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(2.0),
              ),
              child: MainScaffold(
                db: null,
                onSettingsChanged: (SettingsModel s) => latest = s,
              ),
            ),
          ),
        );
        await tester.pump();

        // Pada 320px @200% kontrol ukuran huruf dipadatkan ke satu menu agar
        // tombol `⚙ Setelan` tetap mendapat area ketuk pertamanya.
        Future<void> adjust(String label) async {
          await tester.tap(find.byKey(const ValueKey<String>('main-ayn-menu')));
          await tester.pumpAndSettle();
          await tester.tap(find.text(label).last);
          await tester.pumpAndSettle();
        }

        // Default 28 -> tambah (+) -> 30 -> tambah (+) -> 32.
        await adjust('Mode Nyaman Mata — perbesar teks Arab');
        expect(latest?.arabicFontSize, 30.0);

        await adjust('Mode Nyaman Mata — perbesar teks Arab');
        expect(latest?.arabicFontSize, 32.0);

        // Kurang (-) -> 30 -> kurang (-) -> 28 -> kurang (-) -> 26.
        await adjust('Perkecil teks Arab');
        expect(latest?.arabicFontSize, 30.0);

        await adjust('Perkecil teks Arab');
        expect(latest?.arabicFontSize, 28.0);

        await adjust('Perkecil teks Arab');
        expect(latest?.arabicFontSize, 26.0);

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'tombol - dan + di SettingsScreen mengubah ukuran huruf Arab langsung',
      (WidgetTester tester) async {
        SettingsModel? latest;
        await tester.pumpWidget(
          MaterialApp(
            theme: QFlowTheme.light,
            home: SettingsScreen(
              db: null,
              onSettingsChanged: (SettingsModel s) => latest = s,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final Finder minusBtn = find.byKey(
          const ValueKey<String>('settings-arabic-font-minus'),
        );
        final Finder plusBtn = find.byKey(
          const ValueKey<String>('settings-arabic-font-plus'),
        );
        await tester.scrollUntilVisible(
          plusBtn,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(plusBtn);
        await tester.pumpAndSettle();

        await tester.tap(plusBtn);
        await tester.pumpAndSettle();
        expect(latest?.arabicFontSize, 30.0);

        await tester.ensureVisible(minusBtn);
        await tester.pumpAndSettle();
        await tester.tap(minusBtn);
        await tester.pumpAndSettle();
        expect(latest?.arabicFontSize, 28.0);
      },
    );
  });
}
