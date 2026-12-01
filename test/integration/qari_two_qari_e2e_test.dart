import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_audio_catalog.dart';
import 'package:q_flow/data/audio/qari_audio_player.dart';
import 'package:q_flow/data/audio/qari_audio_service.dart';
import 'package:q_flow/data/audio/qari_local_audio_store.dart';
import 'package:q_flow/data/audio/qari_profiles.dart';
import 'package:q_flow/data/datasources/local/database_init.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/quran_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/qari_selector_widget.dart';
import 'package:q_flow/presentation/widgets/quran_study_widgets.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../widget/db_test_utils.dart';

/// E2E Putaran 68: integrasi dua Qari resmi (Alafasy & Maher).
///
/// - Pemilih Qari mengenali kedua id dari database dan meneruskan pilihan.
/// - Mengganti Qari pada ayat yang sama memulai player baru, bukan resume.
/// - Audio berhenti saat tab nonaktif (`TickerMode`) dan saat pindah ayat.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late String fixturePath;

  setUpAll(() {
    fixturePath = File('test/fixtures/audio/silence_0.2s.wav').absolute.path;
  });

  setUp(() async {
    db = await openTestDatabase();
    await DatabaseInit.ensureCanonicalQaris(db);
  });

  tearDown(() async {
    await db.close();
  });

  QariAudioService buildService(List<_Player> players, _Store store) {
    return QariAudioService(
      localStore: store,
      resolveAsset: ({
        required String qariId,
        required String verseKey,
      }) async => null,
      playerFactory: () {
        final _Player player = _Player();
        players.add(player);
        return player;
      },
    );
  }

  Future<void> waitFor(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final DateTime deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      await tester.pump();
      if (finder.evaluate().isNotEmpty) {
        return;
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();
    }
    throw TestFailure('Timed out waiting for $finder');
  }

  Future<void> settle(WidgetTester tester, [int ms = 300]) async {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(Duration(milliseconds: ms)),
    );
    await tester.pump();
  }

  testWidgets('selector switches the active qari of the audio button', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final List<_Player> players = <_Player>[];
    final _Store store = _Store()..existingPath = fixturePath;
    final QariAudioService service = buildService(players, store);
    addTearDown(service.dispose);
    const QuranVerse verse = QuranVerse(
      id: 'fatihah-1',
      juz: 1,
      surah: 'Al-Fatihah',
      surahNumber: 1,
      ayah: 1,
      arabic: 'بِسْمِ اللَّهِ',
      translation: 'Dengan nama Allah.',
    );

    String qariId = QariProfiles.alafasy.id;
    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              return ListView(
                children: <Widget>[
                  SizedBox(
                    height: 420,
                    child: QariSelectorWidget(
                      db: db,
                      currentQariId: qariId,
                      onQariSelected: (String id) {
                        setState(() => qariId = id);
                      },
                    ),
                  ),
                  QuranAudioButton(
                    db: db,
                    verse: verse,
                    qariId: qariId,
                    qariName: QariProfiles.displayName(qariId),
                    audioService: service,
                  ),
                ],
              );
            },
          ),
        ),
      ),
      dwell: const Duration(milliseconds: 700),
    );

    await waitFor(tester, find.text('Mishary Rashid Alafasy'));
    await tester.tap(find.text('Dengar Qari'));
    await settle(tester, 500);
    expect(find.text('Hentikan'), findsOneWidget);
    expect(service.state.qariId, 'qari-alafasy');
    expect(players, hasLength(1));

    await tester.tap(find.text('Maher Al Muaiqly'));
    await settle(tester, 500);

    // Setelah Qari dipilih, tombol yang sama harus memutar Maher — bukan
    // menjeda/melanjutkan audio Alafasy yang masih aktif.
    expect(find.text('Hentikan'), findsOneWidget);
    await tester.tap(find.text('Hentikan'));
    await settle(tester, 600);
    expect(service.state.qariId, 'qari-maher');
    expect(service.state.status, QariAudioStatus.playing);
    expect(players, hasLength(2));
    expect(players.first.disposed, isTrue);
    expect(players.last.playCalls, 1);
  });

  testWidgets('audio stops on tab deactivation and when jumping verses', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final QuranCorpusRepository corpus = QuranCorpusRepository(db: db);
    await realAsync(tester, () async {
      await corpus.initialize();
      await QuranMemorizationStore(db)
          .setStatus('1:2', QuranMemoryStatus.needsReview);
    });

    final List<_Player> players = <_Player>[];
    final _Store store = _Store()..existingPath = fixturePath;
    final QariAudioService service = buildService(players, store);
    addTearDown(service.dispose);
    final ValueNotifier<bool> active = ValueNotifier<bool>(true);
    addTearDown(active.dispose);

    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: ValueListenableBuilder<bool>(
            valueListenable: active,
            builder: (BuildContext context, bool value, Widget? child) {
              return TickerMode(
                enabled: value,
                child: QuranStudyFlow(
                  db: db,
                  settings: const SettingsModel(),
                  corpus: corpus,
                  repository: StudyRepositoryImpl(db),
                  studyDecks: const <StudyDeckEntry>[],
                  audioService: service,
                  onBack: () {},
                  onProgressChanged: () {},
                ),
              );
            },
          ),
        ),
      ),
      dwell: const Duration(milliseconds: 1600),
    );

    final Finder start = find.text('Mulai Sesi Hafalan');
    await waitFor(tester, start);
    await tester.ensureVisible(start);
    await tester.tap(start);
    await waitFor(tester, find.text('Dengar Qari'));

    await tester.ensureVisible(find.text('Dengar Qari'));
    await tester.tap(find.text('Dengar Qari'));
    await waitFor(tester, find.text('Hentikan'));
    expect(service.state.status, QariAudioStatus.playing);

    active.value = false;
    await settle(tester, 500);
    expect(service.state.status, QariAudioStatus.idle);
    expect(find.text('Dengar Qari'), findsOneWidget);

    active.value = true;
    await settle(tester, 400);
    expect(
      service.state.status,
      QariAudioStatus.idle,
      reason: 'audio tidak boleh auto-resume saat tab kembali aktif',
    );

    await tester.ensureVisible(find.text('Dengar Qari'));
    await tester.tap(find.text('Dengar Qari'));
    await waitFor(tester, find.text('Hentikan'));

    final Finder jump = find.byKey(
      const ValueKey<String>('quran-jump-priority'),
    );
    await tester.scrollUntilVisible(
      jump,
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(jump);
    await waitFor(tester, find.text('Al-Fatihah : 2'));
    expect(service.state.status, QariAudioStatus.idle);
    expect(
      players.last.playCalls,
      1,
      reason: 'audio ayat sebelumnya berhenti sebelum pindah ayat',
    );
  });
}

class _Store implements QariLocalAudioStore {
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

class _Player implements QariAudioPlayer {
  final StreamController<void> _completed = StreamController<void>.broadcast();
  final StreamController<Object> _errors = StreamController<Object>.broadcast();

  String? path;
  bool disposed = false;
  int playCalls = 0;
  int pauseCalls = 0;
  int stopCalls = 0;

  @override
  Stream<void> get completed => _completed.stream;

  @override
  Stream<Object> get errors => _errors.stream;

  @override
  Future<void> setFilePath(String path) async {
    this.path = path;
  }

  @override
  Future<void> play() async {
    playCalls++;
  }

  @override
  Future<void> pause() async {
    pauseCalls++;
  }

  @override
  Future<void> stop() async {
    stopCalls++;
  }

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
