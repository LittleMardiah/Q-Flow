import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_audio_catalog.dart';
import 'package:q_flow/data/audio/qari_audio_player.dart';
import 'package:q_flow/data/audio/qari_audio_service.dart';
import 'package:q_flow/data/audio/qari_local_audio_store.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/l10n/qflow_l10n.dart';
import 'package:q_flow/presentation/pages/quran_mushaf_page.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import 'db_test_utils.dart';

/// Widget test Putaran 85 — lima penyempurnaan `QuranMushafPage`:
/// jeda otomatis antar-ayat, lompat Juz, pintasan keyboard aman, ringkasan
/// sesi, dan indikator status/fallback audio.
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
      () => Future<void>.delayed(const Duration(milliseconds: 450)),
    );
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<QariAudioService> pumpMushaf(
    WidgetTester tester, {
    required List<_FakePlayer> players,
    QariAudioService? service,
    int surah = 1,
    int ayah = 1,
  }) async {
    tester.view.physicalSize = const Size(430, 950);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final QariAudioService audio =
        service ??
        QariAudioService(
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
    if (service == null) {
      addTearDown(audio.dispose);
    }
    await tester.pumpWidget(
      MaterialApp(
        theme: QFlowTheme.light,
        home: QuranMushafPage(
          key: UniqueKey(),
          db: db,
          corpus: corpus,
          settings: const SettingsModel(showTranslation: false),
          initialSurah: surah,
          initialAyah: ayah,
          audioService: audio,
        ),
      ),
    );
    await settle(tester);
    return audio;
  }

  Future<void> tapKey(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await settle(tester);
  }

  Finder pill(String key) => find.byKey(ValueKey<String>(key));

  testWidgets('jeda otomatis menunda ayat berikutnya lalu dibatalkan Stop', (
    WidgetTester tester,
  ) async {
    final List<_FakePlayer> players = <_FakePlayer>[];
    final QariAudioService service = await pumpMushaf(tester, players: players);

    await tester.tap(pill('mushaf-seal-1'));
    await settle(tester);
    expect(service.state.verseId, '1:1');
    expect(service.state.status, QariAudioStatus.playing);

    // Siklus Off -> 2s -> 4s -> Off, lalu pilih 2s untuk pengujian.
    await tester.tap(pill('mushaf-audio-gap'));
    await tester.pump();
    expect(find.text('Jeda 2s'), findsOneWidget);
    await tester.tap(pill('mushaf-audio-gap'));
    await tester.pump();
    expect(find.text('Jeda 4s'), findsOneWidget);
    await tester.tap(pill('mushaf-audio-gap'));
    await tester.pump();
    expect(find.text('Jeda off'), findsOneWidget);
    await tester.tap(pill('mushaf-audio-gap'));
    await tester.pump();
    expect(find.text('Jeda 2s'), findsOneWidget);

    players.first.completedController.add(null);
    await settle(tester);

    // Ayat belum berpindah: masih menunggu jeda dan statusnya terlihat.
    expect(service.state.verseId, '1:1');
    expect(
      find.byKey(const ValueKey<String>('mushaf-audio-status')),
      findsOneWidget,
    );
    expect(find.textContaining('Jeda'), findsWidgets);

    await tester.pump(const Duration(seconds: 3));
    await settle(tester);
    expect(service.state.verseId, '1:2');
    expect(service.state.status, QariAudioStatus.playing);
    expect(
      find.byKey(const ValueKey<String>('mushaf-audio-status')),
      findsNothing,
    );

    // Stop saat jeda berjalan membatalkan timer tanpa memajukan ayat.
    players.last.completedController.add(null);
    await settle(tester);
    expect(find.textContaining('Jeda'), findsWidgets);
    await tester.tap(pill('mushaf-audio-stop'));
    await settle(tester);
    expect(service.state.status, QariAudioStatus.idle);
    await tester.pump(const Duration(seconds: 4));
    await settle(tester);
    expect(service.state.status, QariAudioStatus.idle);
    expect(service.state.verseId, isNot('1:3'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('pintasan keyboard aman: Space, panah, dan fokus mengetik', (
    WidgetTester tester,
  ) async {
    final List<_FakePlayer> players = <_FakePlayer>[];
    final QariAudioService service = await pumpMushaf(tester, players: players);

    await tapKey(tester, LogicalKeyboardKey.space);
    expect(service.state.status, QariAudioStatus.playing);
    expect(service.state.verseId, '1:1');

    await tapKey(tester, LogicalKeyboardKey.space);
    expect(service.state.status, QariAudioStatus.paused);

    await tapKey(tester, LogicalKeyboardKey.arrowRight);
    expect(service.state.verseId, '1:2');
    expect(service.state.status, QariAudioStatus.playing);
    expect(
      find.byKey(const ValueKey<String>('mushaf-now-playing-1:2')),
      findsOneWidget,
    );

    await tapKey(tester, LogicalKeyboardKey.arrowLeft);
    expect(service.state.verseId, '1:1');

    // Ctrl + panah = pindah surah (memuat surah baru tanpa memutar otomatis).
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tapKey(tester, LogicalKeyboardKey.arrowRight);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(service.state.status, QariAudioStatus.idle);
    expect(
      find.byKey(const ValueKey<String>('mushaf-verse-surface-2:1')),
      findsOneWidget,
    );

    // Fokus di kolom teks: Space harus mengetik, bukan men-toggle audio.
    await tester.tap(pill('mushaf-quick-jump'));
    await settle(tester);
    final Finder input = pill('mushaf-quick-jump-input');
    expect(input, findsOneWidget);
    await tester.tap(input);
    await tester.pump();
    final QariAudioStatus before = service.state.status;
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    // Space tidak men-toggle Play/Pause selama fokus di kolom teks.
    expect(service.state.status, before);
    expect(tester.takeException(), isNull);

    // Tutup sheet agar timer/focus tidak tertinggal.
    await tester.tapAt(const Offset(8, 8));
    await settle(tester);
  });

  testWidgets('lompat Juz memakai data korpus (Juz 1 -> 1:1)', (
    WidgetTester tester,
  ) async {
    final List<_FakePlayer> players = <_FakePlayer>[];
    final QariAudioService service = await pumpMushaf(
      tester,
      players: players,
      surah: 112,
    );
    expect(
      find.byKey(const ValueKey<String>('mushaf-verse-surface-112:1')),
      findsOneWidget,
    );

    await tester.tap(pill('mushaf-quick-jump'));
    await settle(tester);
    final Finder juzDropdown = pill('mushaf-jump-juz');
    expect(juzDropdown, findsOneWidget);

    await tester.tap(juzDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Juz 1').last);
    await settle(tester);
    await settle(tester);

    expect(service.state.status, QariAudioStatus.idle);
    expect(
      find.byKey(const ValueKey<String>('mushaf-verse-surface-1:1')),
      findsOneWidget,
    );
    expect(find.textContaining('Al-Fatihah'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ringkasan sesi menghitung ayat/surah dan aksi lanjut/ulang', (
    WidgetTester tester,
  ) async {
    final List<_FakePlayer> players = <_FakePlayer>[];
    final QariAudioService service = await pumpMushaf(tester, players: players);

    // Kunjungi 1:1 -> 1:2 -> 2:1 agar sesi mencakup dua surah.
    await tapKey(tester, LogicalKeyboardKey.arrowRight);
    expect(service.state.verseId, '1:2');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tapKey(tester, LogicalKeyboardKey.arrowRight);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(
      find.byKey(const ValueKey<String>('mushaf-verse-surface-2:1')),
      findsOneWidget,
    );

    final Finder summaryPill = pill('mushaf-session-summary');
    await tester.ensureVisible(summaryPill);
    await tester.pump();
    await tester.tap(summaryPill);
    await settle(tester);

    expect(pill('mushaf-session-summary-sheet'), findsOneWidget);
    final Text versesText = tester.widget<Text>(pill('mushaf-session-verses'));
    expect(versesText.data, contains('3'));
    final Text surahsText = tester.widget<Text>(pill('mushaf-session-surahs'));
    expect(surahsText.data, contains('2'));
    expect(
      tester.widget<Text>(pill('mushaf-session-current')).data,
      contains('Al-Baqarah : 1'),
    );

    // Lanjut ke target berikutnya: ayat 2 surah yang sama diputar.
    await tester.tap(pill('mushaf-session-next'));
    await settle(tester);
    expect(service.state.verseId, '2:2');
    expect(service.state.status, QariAudioStatus.playing);

    // Ulangi surah: sesi direset lalu hanya ayat pertama surah tercatat.
    await tester.ensureVisible(summaryPill);
    await tester.pump();
    await tester.tap(summaryPill);
    await settle(tester);
    await tester.tap(pill('mushaf-session-repeat'));
    await settle(tester);
    expect(service.state.status, QariAudioStatus.idle);

    await tester.ensureVisible(summaryPill);
    await tester.pump();
    await tester.tap(summaryPill);
    await settle(tester);
    expect(
      tester.widget<Text>(pill('mushaf-session-verses')).data,
      contains('1'),
    );
    expect(
      tester.widget<Text>(pill('mushaf-session-surahs')).data,
      contains('1'),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('indikator status menampilkan fallback CDN dan jaringan lambat', (
    WidgetTester tester,
  ) async {
    final List<_FakePlayer> players = <_FakePlayer>[];
    final QariAudioService service = QariAudioService(
      localStore: _EmptyStore(),
      resolveAsset: ({
        required String qariId,
        required String verseKey,
      }) async => null,
      resolveStreamUrls:
          ({required String qariId, required QuranVerse verse}) => <String>[
            'https://cdn-a.example/${verse.ayah}.mp3',
            'https://cdn-b.example/${verse.ayah}.mp3',
          ],
      playerFactory: () {
        final _FakePlayer player = _FakePlayer(failFirstCdn: true);
        players.add(player);
        return player;
      },
    );
    addTearDown(service.dispose);
    // Ayat terakhir surah: tidak ada prefetch otomatis berikutnya, sehingga
    // indikator fallback terlihat tanpa tertimpa status prefetch.
    await pumpMushaf(
      tester,
      players: players,
      surah: 1,
      ayah: 7,
      service: service,
    );

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey<String>('mushaf-seal-7')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    await tester.tap(pill('mushaf-seal-7'));
    await settle(tester);

    expect(service.state.status, QariAudioStatus.playing);
    expect(service.usingFallbackSource, isTrue);
    final Finder status = pill('mushaf-audio-status');
    expect(status, findsOneWidget);
    expect(
      tester.widget<Text>(status).data,
      const QFlowL10n('id').playerStatusFallback,
    );

    // Prefetch gagal -> indikator jaringan lambat, tanpa menghentikan ayat
    // yang sedang diputar.
    await tester.runAsync(
      () => service.prefetch(
        verse: const QuranVerse(
          id: '1:7',
          juz: 1,
          surah: 'Al-Fatihah',
          surahNumber: 1,
          ayah: 7,
          arabic: 'صِرَاطَ الَّذِينَ',
          translation: 'Jalan orang-orang yang.',
        ),
        qariId: 'qari-test',
      ),
    );
    await settle(tester);
    expect(service.prefetchFailed, isTrue);
    expect(service.state.status, QariAudioStatus.playing);
    expect(
      tester.widget<Text>(pill('mushaf-audio-status')).data,
      const QFlowL10n('id').playerStatusSlowNetwork,
    );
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

class _EmptyStore implements QariLocalAudioStore {
  @override
  Future<String?> findExisting({
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) async {
    return null;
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
  _FakePlayer({this.failFirstCdn = false});

  final bool failFirstCdn;
  final StreamController<void> completedController =
      StreamController<void>.broadcast();
  final StreamController<Object> errorController =
      StreamController<Object>.broadcast();
  final List<String> loadedPaths = <String>[];
  bool disposed = false;

  @override
  Stream<void> get completed => completedController.stream;

  @override
  Stream<Object> get errors => errorController.stream;

  @override
  Future<void> setFilePath(String path) async {
    if (failFirstCdn && path.contains('cdn-a')) {
      throw StateError('cdn-a unreachable');
    }
    loadedPaths.add(path);
  }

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
