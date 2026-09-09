import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:q_flow/data/datasources/local/audio_storage.dart';
import 'package:q_flow/data/repositories/audio_repository_impl.dart';
import 'package:q_flow/presentation/pages/review_screen.dart';
import 'package:q_flow/presentation/widgets/qari_playback_widget.dart';
import 'package:q_flow/presentation/widgets/recording_widget.dart';
import 'package:q_flow/presentation/widgets/waveform_visualizer_widget.dart';
import 'package:record/record.dart';
import 'package:record_platform_interface/record_platform_interface.dart';
import 'package:sqflite/sqflite.dart';

import 'db_test_utils.dart';

/// Widget tests untuk ReviewScreen dengan database nyata (sqflite_common_ffi).
///
/// POLA (proven) di db_test_utils.dart: SELURUH operasi DB + pumpWidget wajib
/// di dalam `tester.runAsync`, lalu `pump()`/`pump(duration)` untuk render.
/// Tanpa pumpAndSettle.
void main() {
  const String deckId = 'deck-review';
  const String deckName = 'Quran Review';

  Future<void> pumpReview(WidgetTester tester, Database db) async {
    await pumpRealAsync(
      tester,
      MaterialApp(
        home: ReviewScreen(db: db, deckId: deckId, deckName: deckName),
      ),
    );
  }

  Future<void> tapAsync(
    WidgetTester tester,
    Finder finder, {
    Duration dwell = const Duration(milliseconds: 300),
    Duration settle = const Duration(milliseconds: 400),
  }) async {
    await tester.tap(finder);
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(dwell),
    );
    await tester.pump(settle);
  }

  /// TAP + pump + delay SELURUHNYA di dalam runAsync untuk operasi yang
  /// melibatkan dart:io (dir.create) di dalam handler widget.
  Future<void> tapInRunAsync(
    WidgetTester tester,
    Finder finder, {
    Duration dwell = const Duration(milliseconds: 300),
  }) async {
    await tester.runAsync(() async {
      await tester.tap(finder);
      await tester.pump();
      await Future<void>.delayed(dwell);
      await tester.pump();
    });
  }

  /// Drain rantai async widget yang dimulai di fake-async zone (method
  /// channel mock, dart:io, sqflite ffi). Setiap await yang bergantung pada
  /// event loop nyata butuh satu siklus "real loop berputar -> pump flush"
  /// untuk mencapai hop berikutnya. Satu realAsync+pump saja tidak cukup.
  Future<void> settleRealAsync(
    WidgetTester tester, {
    int rounds = 8,
    Duration dwell = const Duration(milliseconds: 150),
  }) async {
    for (int i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(dwell),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  final int overdue =
      DateTime.now().millisecondsSinceEpoch ~/ 1000 - 86400;
  final int future =
      DateTime.now().millisecondsSinceEpoch ~/ 1000 + 86400 * 5;

  testWidgets('shows due card front text and Reveal button', (tester) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      await insertDeck(db, id: deckId, name: deckName, totalCards: 1);
      await insertCard(
        db,
        id: 'rv-001',
        deckId: deckId,
        frontText: 'الرحمن',
        backText: 'The Most Merciful',
        nextReviewUnix: overdue,
      );
    });

    await pumpReview(tester, db);

    expect(find.text('الرحمن'), findsOneWidget);
    expect(find.text('Reveal Answer'), findsOneWidget);
    expect(find.text('The Most Merciful'), findsNothing);

    await realAsync(tester, db.close);
  });

  testWidgets('Reveal Answer shows back text and score buttons',
      (tester) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      await insertDeck(db, id: deckId, name: deckName, totalCards: 1);
      await insertCard(
        db,
        id: 'rv-002',
        deckId: deckId,
        frontText: 'مفتاح',
        backText: 'key',
        nextReviewUnix: overdue,
      );
    });

    await pumpReview(tester, db);

    await tester.tap(find.text('Reveal Answer'));
    await tester.pump();

    expect(find.text('Answer'), findsOneWidget);
    expect(find.text('key'), findsOneWidget);
    expect(find.text('How did you do?'), findsOneWidget);
    for (int i = 0; i < 6; i++) {
      expect(find.text('$i'), findsOneWidget);
    }

    await realAsync(tester, db.close);
  });

  testWidgets('submitting a score saves review and loads next state',
      (tester) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      await insertDeck(db, id: deckId, name: deckName, totalCards: 1);
      await insertCard(
        db,
        id: 'rv-003',
        deckId: deckId,
        frontText: 'بركة',
        backText: 'blessing',
        nextReviewUnix: overdue,
      );
    });

    await pumpReview(tester, db);

    await tester.tap(find.text('Reveal Answer'));
    await tester.pump();
    await tapAsync(tester, find.text('3'));

    expect(find.textContaining('Next review in '), findsOneWidget);
    expect(find.text('No cards are due right now. Great job!'), findsOneWidget);

    await realAsync(tester, db.close);
  });

  testWidgets('shows empty state when no cards are due', (tester) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      await insertDeck(db, id: deckId, name: deckName, totalCards: 0);
    });

    await pumpReview(tester, db);

    expect(find.text('No cards are due right now. Great job!'), findsOneWidget);

    await realAsync(tester, db.close);
  });

  testWidgets('frozen card shows Force Review and can be force-reviewed',
      (tester) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      await insertDeck(db, id: deckId, name: deckName, totalCards: 1);
      await insertCard(
        db,
        id: 'rv-005',
        deckId: deckId,
        frontText: 'نور',
        backText: 'light',
        nextReviewUnix: future,
        frozenUntilUnix: future,
      );
    });

    await pumpReview(tester, db);

    expect(
      find.text('1 card(s) are frozen until the backlog interval expires.'),
      findsOneWidget,
    );
    expect(find.text('Force Review'), findsOneWidget);

    await tapAsync(tester, find.text('Force Review'));

    expect(find.text('نور'), findsOneWidget);
    expect(
      find.textContaining('Force review — this card is frozen until'),
      findsOneWidget,
    );

    await realAsync(tester, db.close);
  });

  group('QariPlaybackWidget (mock audio repository)', () {
    testWidgets('shows loading then error when audio missing',
        (tester) async {
      final _FakeAudioRepository repo = _FakeAudioRepository();
      addTearDown(_closeRepoStreams);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: QariPlaybackWidget(
              audioRepository: repo,
              cardId: 'card-001',
              qariId: 'qari-001',
              surah: 'Al-Fatiha',
              ayah: 1,
            ),
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.pump();
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Audio not available'), findsOneWidget);
    });

    testWidgets('shows play button when audio loaded', (tester) async {
      final _FakeAudioRepository repo = _FakeAudioRepository()
        ..audioPathResult = '/tmp/qari.aac';
      addTearDown(_closeRepoStreams);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: QariPlaybackWidget(
              audioRepository: repo,
              cardId: 'card-001',
              qariId: 'qari-001',
              surah: 'Al-Fatiha',
              ayah: 1,
            ),
          ),
        ),
      );

      repo.durationController.add(const Duration(seconds: 30));
      repo.positionController.add(const Duration(seconds: 5));
      repo.stateController.add(_playing(false));

      await tester.pump();
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byIcon(Icons.play_circle_filled), findsOneWidget);
      expect(find.text('0:05'), findsOneWidget);
      expect(find.text('0:30'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.play_circle_filled));
      await tester.pump();
      repo.stateController.add(_playing(true));
      await tester.pump();

      expect(find.byIcon(Icons.pause_circle_filled), findsOneWidget);
    });
  });

  group('ReviewScreen qari + recording integration', () {
    testWidgets('Qari selector: selecting qari persists and opens recording UI',
        (tester) async {
      final Directory tmp = await createTempAsync(tester);
      addTearDown(() async {
        await tester.runAsync(() async {
          if (Directory(tmp.path).existsSync()) {
            await Directory(tmp.path).delete(recursive: true);
          }
        });
      });
      _mockPathProvider(tester, tmp.path);

      final Database db = await openTestDbAsync(tester);
      await realAsync(tester, () async {
        await insertDeck(db, id: deckId, name: deckName, totalCards: 1);
        await insertCard(
          db,
          id: 'rv-qari-001',
          deckId: deckId,
          frontText: 'نور',
          backText: 'light',
          nextReviewUnix: overdue,
        );
        await insertQari(
          db,
          id: 'qari-001',
          name: 'Mishari Al-Ajamy',
          country: 'Kuwait',
        );
      });

      await pumpReview(tester, db);

      await tester.tap(find.byTooltip('Select Qari'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Select Qari'), findsOneWidget);
      expect(find.text('Mishari Al-Ajamy'), findsOneWidget);

      await tester.tap(
        find.widgetWithText(RadioListTile<String>, 'Mishari Al-Ajamy'),
        warnIfMissed: false,
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Qari selected.'), findsOneWidget);
      expect(find.byType(RecordingWidget), findsOneWidget);
      expect(find.text('Tap to start'), findsOneWidget);

      final String? storedQari = await realAsync<String?>(
        tester,
        () async {
          final List<Map<String, Object?>> rows = await db.query(
            'cards',
            columns: <String>['qari_id'],
            where: 'id = ?',
            whereArgs: <Object?>['rv-qari-001'],
            limit: 1,
          );
          return rows.first['qari_id'] as String?;
        },
      );
      expect(storedQari, 'qari-001');

      await realAsync(tester, db.close);
    });

    testWidgets('QariPlaybackWidget renders after qari is set on card',
        (tester) async {
      final Directory tmp = await createTempAsync(tester);
      addTearDown(() async {
        await tester.runAsync(() async {
          if (Directory(tmp.path).existsSync()) {
            await Directory(tmp.path).delete(recursive: true);
          }
        });
      });
      _mockPathProvider(tester, tmp.path);

      final Database db = await openTestDbAsync(tester);
      await realAsync(tester, () async {
        await insertDeck(db, id: deckId, name: deckName, totalCards: 1);
        await insertCard(
          db,
          id: 'rv-qari-002',
          deckId: deckId,
          frontText: 'الرحمن',
          backText: 'The Most Merciful',
          nextReviewUnix: overdue,
          qariId: 'qari-001',
          surah: 'Al-Fatiha',
          ayahStart: 1,
        );
        await insertQari(
          db,
          id: 'qari-001',
          name: 'Mishari Al-Ajamy',
          country: 'Kuwait',
        );
      });

      await pumpReview(tester, db);

      expect(find.byType(QariPlaybackWidget), findsOneWidget);
      expect(find.byType(RecordingWidget), findsOneWidget);

      await settleRealAsync(tester);

      expect(find.text('Audio not available'), findsOneWidget);

      await realAsync(tester, db.close);
    });

    testWidgets('recording shows Play Recording and waveform after stop',
        (tester) async {
      final Directory tmp = await createTempAsync(tester);
      addTearDown(() async {
        await tester.runAsync(() async {
          if (Directory(tmp.path).existsSync()) {
            await Directory(tmp.path).delete(recursive: true);
          }
        });
      });
      _mockPathProvider(tester, tmp.path);

      final String recPath = p.join(tmp.path, 'recording.aac');
      File(recPath).writeAsBytesSync(<int>[1, 2, 3]);
      RecordPlatform.instance = _FakeRecordPlatform(stopPath: recPath);

      final Database db = await openTestDbAsync(tester);
      await realAsync(tester, () async {
        await insertDeck(db, id: deckId, name: deckName, totalCards: 1);
        await insertCard(
          db,
          id: 'rv-rec-001',
          deckId: deckId,
          frontText: 'بركة',
          backText: 'blessing',
          nextReviewUnix: overdue,
          qariId: 'qari-001',
          surah: 'Al-Fatiha',
          ayahStart: 1,
        );
        await insertQari(
          db,
          id: 'qari-001',
          name: 'Mishari Al-Ajamy',
          country: 'Kuwait',
        );
      });

      await pumpReview(tester, db);

      await tapInRunAsync(tester, find.byTooltip('Start Recording'));

      expect(find.text('Recording…'), findsOneWidget);

      await tapInRunAsync(tester, find.byTooltip('Stop Recording'));

      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)),
      );
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Play Recording'), findsOneWidget);

      await settleRealAsync(tester);

      expect(find.text('Your Recording Waveform'), findsOneWidget);
      expect(find.byType(WaveformVisualizerWidget), findsOneWidget);

      await realAsync(tester, db.close);
    });
  });
}

/// Mock path_provider sehingga plugin tidak diakses pada host test.
void _mockPathProvider(WidgetTester tester, String docsPath) {
  const MethodChannel channel =
      MethodChannel('plugins.flutter.io/path_provider');
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    channel,
    (MethodCall call) async => docsPath,
  );
}

/// Buat temp dir dalam real-async zone (dart:io tidak selesai di FakeAsync).
Future<Directory> createTempAsync(WidgetTester tester) async {
  late Directory tmp;
  await tester.runAsync(() async {
    tmp = await Directory.systemTemp.createTemp('qf_test_');
  });
  return tmp;
}

/// Fake RecordPlatform agar RecordingWidget tidak menembus plugin native.
class _FakeRecordPlatform extends RecordPlatform {
  _FakeRecordPlatform({this.stopPath});

  final String? stopPath;

  @override
  Future<void> create(String recorderId) async {}

  @override
  Future<void> start(
    String recorderId,
    RecordConfig config, {
    required String path,
  }) async {}

  @override
  Future<void> pause(String recorderId) async {}

  @override
  Future<String?> stop(String recorderId) async => stopPath;

  @override
  Future<void> resume(String recorderId) async {}

  @override
  Future<void> cancel(String recorderId) async {}

  @override
  Future<bool> isRecording(String recorderId) async => false;

  @override
  Future<bool> hasPermission(String recorderId) async => true;

  @override
  Future<bool> isPaused(String recorderId) async => false;

  @override
  Future<bool> isEncoderSupported(
    String recorderId,
    AudioEncoder encoder,
  ) async =>
      true;

  @override
  Future<Amplitude> getAmplitude(String recorderId) async =>
      Amplitude(current: 0, max: 0);

  @override
  Future<void> dispose(String recorderId) async {}

  @override
  Future<Stream<void>> getRecordStream() async => const Stream<void>.empty();

  @override
  Stream<RecordState> onStateChanged(String recorderId) =>
      const Stream<RecordState>.empty();

  @override
  Future<List<InputDevice>> listInputDevices(String recorderId) async =>
      <InputDevice>[];
}

/// Schema (V001_initial_schema.sql) sudah melakukan seed 3 qari default,
/// termasuk 'qari-001' / 'Mishari Al-Ajamy'. Fungsi ini hanya digunakan untuk
/// memastikan qari yang dipakai suatu card tersedia. Kembalikan id tanpa
/// insert tambahan bila qari sudah ada (menghindari UNIQUE qaris.name).
Future<String> insertQari(
  Database db, {
  required String id,
  required String name,
  required String country,
}) async {
  final List<Map<String, Object?>> existing = await db.query(
    'qaris',
    columns: <String>['id'],
    where: 'id = ?',
    whereArgs: <Object?>[id],
    limit: 1,
  );
  if (existing.isNotEmpty) {
    return id;
  }

  final DateTime now = DateTime.now();
  final String iso = now.toIso8601String();
  final int unix = now.millisecondsSinceEpoch ~/ 1000;
  await db.insert('qaris', <String, Object?>{
    'id': id,
    'name': name,
    'name_ar': name,
    'recitation_style': 'tajweed',
    'country': country,
    'language': 'ar',
    'audio_format': 'AAC',
    'sample_rate_hz': 44100,
    'bitrate_kbps': 128,
    'is_active': 1,
    'is_default': 0,
    'id_sync_status': 'local',
    'created_at': iso,
    'updated_at': iso,
    'created_at_unix': unix,
    'updated_at_unix': unix,
    'is_deleted': 0,
  });
  return id;
}

PlayerState _playing(bool playing) =>
    PlayerState(playing, ProcessingState.ready);

/// Tutup stream controller fake di teardown. Wajib `unawaited`: pasca-pump,
/// test berada di fake-async zone sehingga `await close()` (yang bergantung
/// pada microtask flush dari event loop nyata) menggantung / deadlock.
void _closeRepoStreams() {
  unawaited(_FakeAudioRepository.lastRepo?.positionController.close());
  unawaited(_FakeAudioRepository.lastRepo?.durationController.close());
  unawaited(_FakeAudioRepository.lastRepo?.stateController.close());
}

/// Manual fake dari AudioRepositoryImpl (tanpa mockito) untuk menguji
/// QariPlaybackWidget secara terisolasi dari just_audio native.
class _FakeAudioRepository implements AudioRepositoryImpl {
  static _FakeAudioRepository? lastRepo;

  _FakeAudioRepository() {
    lastRepo = this;
  }

  String? audioPathResult;
  bool throwOnFetch = false;

  final StreamController<Duration> positionController =
      StreamController<Duration>();
  final StreamController<Duration?> durationController =
      StreamController<Duration?>();
  final StreamController<PlayerState> stateController =
      StreamController<PlayerState>();

  @override
  Database get db => throw UnimplementedError();

  @override
  AudioStorage? audioStorage;

  @override
  Future<String?> fetchQariAudio({
    required String cardId,
    required String qariId,
    required String surah,
    required int ayah,
  }) async {
    if (throwOnFetch) {
      throw Exception('mock fetch failure');
    }
    return audioPathResult;
  }

  @override
  Future<void> initializeQariPlayer(String audioPath) async {}

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> seek(Duration position) async {}

  @override
  Stream<Duration> get positionStream => positionController.stream;

  @override
  Stream<Duration?> get durationStream => durationController.stream;

  @override
  Stream<PlayerState> get playerStateStream => stateController.stream;

  @override
  bool get isPlaying => false;

  @override
  Duration get currentPosition => Duration.zero;

  @override
  Duration? get duration => null;

  @override
  AudioPlayer? get player => null;

  @override
  AudioPlayer? get currentPlayer => null;

  @override
  Future<void> disposePlayer() async {}

  @override
  Future<void> updateCardQari({
    required String cardId,
    required String qariId,
  }) async {}

  @override
  Future<void> saveRecording({
    required String filePath,
    required String cardId,
    required int durationMs,
    required int fileSizeBytes,
  }) async {}
}