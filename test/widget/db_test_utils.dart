import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/datasources/local/database_init.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Shared helpers for widget tests that need a real (ffi) SQLite database.
///
/// Widget tests run in the Flutter test binding's fake-async zone, while
/// sqflite_common_ffi completes its futures on the real event loop. The
/// [pumpAsync] helper gives those futures real time to resolve, then lets
/// [WidgetTester.pumpAndSettle] render the updated tree.
bool _ffiReady = false;

Future<void> ensureFfi() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  if (!_ffiReady) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    _ffiReady = true;
  }
}

/// Membuka database SQLite in-memory ber-schema V001 + default user/settings.
Future<Database> openTestDatabase({String deviceTier = 'T1'}) async {
  await ensureFfi();
  final Database db = await databaseFactory.openDatabase(
    inMemoryDatabasePath,
    options: OpenDatabaseOptions(singleInstance: false),
  );
  final String schema = await rootBundle.loadString(
    'migrations/V001_initial_schema.sql',
  );
  await db.execute(schema);
  await db.execute('PRAGMA foreign_keys = ON');
  await DatabaseInit.createDefaultUser(db, deviceTier);
  await DatabaseInit.createDefaultSettings(db);
  return db;
}

/// Me-render [widget] dan memberi waktu async (DB/ffi/plugin) untuk selesai.
Future<void> pumpAsync(
  WidgetTester tester,
  Widget widget, {
  Duration dwell = const Duration(milliseconds: 400),
}) async {
  await tester.pumpWidget(widget);
  await tester.pump();
  await tester.runAsync(() => Future<void>.delayed(dwell));
  await tester.pumpAndSettle();
}

/// Setelah tap, beri waktu async (DB/ffi) lalu render ulang.
Future<void> settleAsync(
  WidgetTester tester, {
  Duration dwell = const Duration(milliseconds: 400),
}) async {
  await tester.pump();
  await tester.runAsync(() => Future<void>.delayed(dwell));
  await tester.pumpAndSettle();
}

int _defaultTimestamp() => DateTime.now().millisecondsSinceEpoch ~/ 1000;
String _defaultIso() => DateTime.now().toIso8601String();

/// Insert deck row (denormalized counters diisi manual sesuai kebutuhan test).
Future<String> insertDeck(
  Database db, {
  required String id,
  required String name,
  int totalCards = 0,
  int dueCards = 0,
  int newCards = 0,
  String colorHex = '#3498DB',
  String iconEmoji = '📚',
}) async {
  await db.insert('decks', <String, Object?>{
    'id': id,
    'user_id': 'default-user',
    'name': name,
    'description': '$name (test)',
    'category': 'general',
    'color_hex': colorHex,
    'icon_emoji': iconEmoji,
    'total_cards': totalCards,
    'due_cards': dueCards,
    'new_cards': newCards,
    'cards_reviewed_today': 0,
    'daily_limit_cards': 20,
    'fsrs_request_retention': 0.9,
    'fsrs_max_increase': 1.5,
    'deck_version': 1,
    'source_format': 'json',
    'id_sync_status': 'local',
    'created_at': _defaultIso(),
    'updated_at': _defaultIso(),
    'created_at_unix': _defaultTimestamp(),
    'updated_at_unix': _defaultTimestamp(),
    'is_deleted': 0,
  });
  return id;
}

/// Insert card row. Not-null columns diisi; sisanya memakai nilai default.
Future<String> insertCard(
  Database db, {
  required String id,
  required String deckId,
  required String frontText,
  required String backText,
  String? qariId,
  String? surah,
  int? ayahStart,
  String? qariAudioUrl,
  int? nextReviewUnix,
  int? frozenUntilUnix,
  bool isNew = false,
}) async {
  final int now = _defaultTimestamp();
  await db.insert('cards', <String, Object?>{
    'id': id,
    'deck_id': deckId,
    'user_id': 'default-user',
    'front_text': frontText,
    'back_text': backText,
    'front_notes': null,
    'back_notes': null,
    'qari_id': qariId,
    'surah': surah,
    'ayah_start': ayahStart,
    'ayah_end': ayahStart,
    'harakat_preserved': 1,
    'cloze_text': null,
    'cloze_answer_list': null,
    'fsrs_stability_days': 1.0,
    'fsrs_difficulty': 0.5,
    'fsrs_retention_prob': 0.95,
    'fsrs_reps': isNew ? 0 : 1,
    'fsrs_lapses': 0,
    'next_review_at': nextReviewUnix != null
        ? DateTime.fromMillisecondsSinceEpoch(nextReviewUnix * 1000)
              .toIso8601String()
        : null,
    'next_review_at_unix': nextReviewUnix,
    'last_review_at': null,
    'last_review_at_unix': null,
    'frozen_until': frozenUntilUnix != null
        ? DateTime.fromMillisecondsSinceEpoch(frozenUntilUnix * 1000)
              .toIso8601String()
        : null,
    'frozen_until_unix': frozenUntilUnix,
    'frozen_reason': frozenUntilUnix != null ? 'backlog_amortisation' : null,
    'is_new': isNew ? 1 : 0,
    'is_suspended': 0,
    'is_buried': 0,
    'qari_audio_url': qariAudioUrl,
    'user_recording_url': null,
    'audio_last_played_at': null,
    'id_sync_status': 'local',
    'created_at': _defaultIso(),
    'updated_at': _defaultIso(),
    'created_at_unix': now,
    'updated_at_unix': now,
    'is_deleted': 0,
  });
  return id;
}

/// Insert review history row (untuk test StatsScreen).
Future<String> insertReview(
  Database db, {
  required String id,
  required String cardId,
  required String deckId,
  required int score,
  required String reviewDate,
  int? reviewDatetimeUnix,
}) async {
  final int now = reviewDatetimeUnix ?? _defaultTimestamp();
  await db.insert('reviews', <String, Object?>{
    'id': id,
    'card_id': cardId,
    'deck_id': deckId,
    'user_id': 'default-user',
    'review_date': reviewDate,
    'review_datetime': DateTime.fromMillisecondsSinceEpoch(now * 1000)
        .toIso8601String(),
    'review_datetime_unix': now,
    'score': score,
    'score_label': 'test',
    'time_taken_ms': 1000,
    'review_type': 'normal',
    'user_recording_duration_ms': null,
    'qari_audio_duration_ms': null,
    'audio_sync_drift_ms': null,
    'audio_quality_rating': null,
    'text_input': null,
    'text_expected': null,
    'levenshtein_distance': null,
    'levenshtein_ratio': null,
    'harakat_stripped_match': 0,
    'fsrs_stability_before': 1.0,
    'fsrs_difficulty_before': 0.5,
    'fsrs_stability_after': 2.0,
    'fsrs_difficulty_after': 0.4,
    'fsrs_next_interval_days': 3.0,
    'id_sync_status': 'local',
    'created_at': _defaultIso(),
    'updated_at': _defaultIso(),
    'created_at_unix': now,
    'updated_at_unix': now,
    'is_deleted': 0,
  });
  return id;
}

/// Buka database file (bukan in-memory) untuk mensimulasikan "restart app":
/// DB ditutup lalu dibuka ulang dari path yang sama.
Future<Database> openFileTestDatabase(String path) async {
  await ensureFfi();
  final Database db = await databaseFactory.openDatabase(
    path,
    options: OpenDatabaseOptions(singleInstance: false),
  );
  final String schema = await rootBundle.loadString(
    'migrations/V001_initial_schema.sql',
  );
  await db.execute(schema);
  await db.execute('PRAGMA foreign_keys = ON');
  await DatabaseInit.createDefaultUser(db, 'T1');
  await DatabaseInit.createDefaultSettings(db);
  return db;
}

/// ─── POLA YANG SUDAH BERHASIL (Hardening Phase) ───────────────────────────
/// Seluruh operasi sqflite_common_ffi (open, insert, query, close) DAN
/// pumpWidget WAJIB berada di dalam `tester.runAsync`. FakeAsync memblokir
/// event loop sehingga future dari isolate ffi tidak pernah selesai ->
/// deadlock. `pumpRealAsync` memberi waktu nyata untuk load lalu `pump()`
/// terakhir merender hasilnya (TANPA pumpAndSettle).
///
/// Contoh dari home_screen_test.dart (5/5 PASS):
///   await tester.runAsync(() async {
///     `<operasi DB ffi>`;
///     await tester.pumpWidget(...);
///     await `Future<void>`.delayed(Duration(milliseconds: 300));
///   });
///   await tester.pump();

/// Jalankan operasi DB (open/insert/close) dalam real-async zone.
Future<T> realAsync<T>(WidgetTester tester, Future<T> Function() action) async {
  late T result;
  await tester.runAsync(() async {
    result = await action();
  });
  return result;
}

/// Buka database in-memory penuh-schema dalam real-async zone.
Future<Database> openTestDbAsync(WidgetTester tester) {
  return realAsync<Database>(tester, openTestDatabase);
}

/// Render [widget] + beri real-time kepada async load (DB ffi), lalu pump
/// sekali untuk merender state pasca-load. Tanpa pumpAndSettle.
Future<void> pumpRealAsync(
  WidgetTester tester,
  Widget widget, {
  Duration dwell = const Duration(milliseconds: 300),
}) async {
  await realAsync<void>(tester, () async {
    await tester.pumpWidget(widget);
    await Future<void>.delayed(dwell);
  });
  await tester.pump();
}

/// Tap elemen (mis. tab) lalu beri beberapa siklus pump + real-async.
///
/// Berguna untuk perpindahan tab (PageView) yang memuat halaman baru dengan
/// DB ffi: frame pertama membangun halaman, runAsync memberi waktu nyata
/// kepada query DB halaman itu, pump terakhir merender hasilnya.
Future<void> switchTabAsync(
  WidgetTester tester,
  Finder tab, {
  Duration dwell = const Duration(milliseconds: 300),
  Duration settle = const Duration(milliseconds: 350),
}) async {
  await tester.tap(tab);
  await tester.pump();
  await tester.pump(settle);
  await tester.runAsync(() => Future<void>.delayed(dwell));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

/// Gulir daftar Home sampai [finder] terbangun.
///
/// Model 6 menempatkan hero, strip tiga metrik, dan tiga baris navigasi di
/// atas daftar deck/riwayat, sehingga konten lama kini berada di bawah lipatan
/// dan baru dibangun ketika digulir. Cakupan asersi tidak berubah.
Future<void> revealOnHome(WidgetTester tester, Finder finder) async {
  await tester.dragUntilVisible(
    finder,
    find.byType(Scrollable).first,
    const Offset(0, -180),
    maxIteration: 40,
  );
  await tester.pump();
}
