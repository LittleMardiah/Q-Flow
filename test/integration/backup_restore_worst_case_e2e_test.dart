import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/backup_repository_impl.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../widget/db_test_utils.dart';

/// E2E: payload rusak/sebagian tidak valid ditolak sebelum transaksi, dan
/// riwayat sesi yang sedang aktif tetap dapat dibaca setelah penolakan.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late BackupRepositoryImpl backup;
  late StudyRepositoryImpl repo;

  setUp(() async {
    db = await openTestDatabase();
    backup = BackupRepositoryImpl(db);
    repo = StudyRepositoryImpl(db);
    await insertDeck(db, id: 'deck-live', name: 'Live', totalCards: 0);
    await repo.recordSession(
      kind: 'quran',
      contentKey: '1:1',
      title: 'Al-Fatihah : 1',
      score: 3,
    );
    await repo.recordSession(
      kind: 'tajwid',
      contentKey: 'tajwid:1:1',
      title: 'Al-Fatihah : 1 · Ghunnah',
      score: 1,
    );
  });

  tearDown(() async {
    await db.close();
  });

  String payloadWith(void Function(Map<String, dynamic> data) mutate) {
    final Map<String, dynamic> data = <String, dynamic>{
      'users': <dynamic>[],
      'settings': <dynamic>[],
      'decks': <dynamic>[],
      'cards': <dynamic>[],
      'reviews': <dynamic>[],
    };
    mutate(data);
    return jsonEncode(<String, dynamic>{
      'app': 'Q-Flow',
      'format': BackupRepositoryImpl.formatName,
      'version': BackupRepositoryImpl.formatVersion,
      'data': data,
    });
  }

  Future<void> expectHistoryStillHealthy() async {
    final List<Map<String, Object?>> decks = await db.query('decks');
    expect(decks.single['id'], 'deck-live');
    final List<StudySessionEntry> history = await repo.getSessionHistory(
      limit: 10,
    );
    expect(history, hasLength(2));
    final StudyProgressStats stats = await repo.getStats(
      recentLimit: 3,
      includeWeakItems: true,
    );
    expect(stats.totalSessions, 2);
    expect(stats.recentSessions, hasLength(2));
  }

  test(
    'empty and truncated payloads are rejected without touching data',
    () async {
      for (final String json in <String>['', '   ', '{"app":"Q-Flow"']) {
        await expectLater(
          backup.restoreFromJson(json),
          throwsA(isA<BackupValidationException>()),
        );
      }
      await expectHistoryStillHealthy();
    },
  );

  test(
    'partially invalid session row is rejected before replacement',
    () async {
      final String json = await backup.exportBackupJson();
      final Map<String, dynamic> payload =
          jsonDecode(json) as Map<String, dynamic>;
      final Map<String, dynamic> data = payload['data'] as Map<String, dynamic>;
      final List<dynamic> sessions = data['study_sessions'] as List<dynamic>;
      final Map<String, dynamic> first = Map<String, dynamic>.from(
        sessions.first as Map<String, dynamic>,
      );
      first['created_at'] = 'tidak-valid';
      data['study_sessions'] = <dynamic>[first, ...sessions.skip(1)];

      await expectLater(
        backup.restoreFromJson(jsonEncode(payload)),
        throwsA(isA<BackupValidationException>()),
      );
      await expectHistoryStillHealthy();
    },
  );

  test('structurally invalid optional table is rejected atomically', () async {
    final String json = payloadWith((Map<String, dynamic> data) {
      data['study_sessions'] = <dynamic>[
        <String, dynamic>{'id': 'rusak'},
      ];
    });

    await expectLater(
      backup.restoreFromJson(json),
      throwsA(isA<BackupValidationException>()),
    );
    await expectHistoryStillHealthy();
  });
}
