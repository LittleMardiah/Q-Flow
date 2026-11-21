import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/datasources/local/database_init.dart';
import 'package:q_flow/data/repositories/audio_repository_impl.dart';
import 'package:q_flow/seeds/seed_database.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// E2E Integration Test Hardening Phase — Audio Flow.
///
/// Menjalankan alur audio (qari assignment + integritas referensial) terhadap
/// fixture kanonik [SeedDatabase] (3 decks, 225 cards, 5 qaris). Semua
/// operasi DB dipakai pada level repository, tanpa path_provider/plugin
/// audio riil (host): fetchQariAudio sengaja TIDAK dipanggil karena
/// AudioStorage.create() bergantung path_provider (platform channel).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Database db;
  late AudioRepositoryImpl repo;

  setUp(() async {
    db = await _openSeededDatabase();
    repo = AudioRepositoryImpl(db: db);
  });

  tearDown(() async {
    await db.close();
  });

  group('Qari audio assignment E2E', () {
    test(
      'updateCardQari mempersist qari_id baru dan menggeser updated_at_unix',
      () async {
        final List<Map<String, Object?>> before = await db.query(
          'cards',
          columns: const <String>['updated_at_unix'],
          where: 'id = ?',
          whereArgs: const <Object?>['card-001'],
          limit: 1,
        );
        final int beforeUnix = before.first['updated_at_unix']! as int;

        final int qariCount = Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM qaris WHERE id = ?',
            <Object?>[SeedDatabase.qarianShatriId],
          ),
        )!;
        expect(
          qariCount,
          1,
          reason:
              'qari target (${SeedDatabase.qarianShatriId}) harus ada '
              'dari seed',
        );

        await repo.updateCardQari(
          cardId: 'card-001',
          qariId: SeedDatabase.qarianShatriId,
        );

        final List<Map<String, Object?>> rows = await db.query(
          'cards',
          where: 'id = ?',
          whereArgs: const <Object?>['card-001'],
        );
        expect(rows, hasLength(1));
        expect(rows.first['qari_id'], SeedDatabase.qarianShatriId);
        expect(
          rows.first['updated_at_unix']! as int,
          greaterThanOrEqualTo(beforeUnix),
          reason: 'updated_at_unix harus bergeser saat qari di-assign',
        );

        final int recordings = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM audio_files'),
        )!;
        expect(
          recordings,
          0,
          reason: 'assign qari tidak boleh menciptakan recording baru',
        );
      },
    );

    test(
      'updateCardQari menolak qari_id tidak dikenal (FK integrity)',
      () async {
        await expectLater(
          repo.updateCardQari(cardId: 'card-001', qariId: 'qari-999'),
          throwsA(isA<DatabaseException>()),
          reason:
              'cards.qari_id memiliki FOREIGN KEY ke qaris(id); qari-999 '
              'tidak ada di seed',
        );

        final List<Map<String, Object?>> rows = await db.query(
          'cards',
          where: 'id = ?',
          whereArgs: const <Object?>['card-001'],
        );
        expect(
          rows.first['qari_id'],
          isNot('qari-999'),
          reason: 'update yang gagal tidak boleh mengubah qari_id',
        );

        final int orphan = Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM cards c '
            'LEFT JOIN qaris q ON q.id = c.qari_id '
            'WHERE c.qari_id IS NOT NULL AND q.id IS NULL AND c.is_deleted = 0',
          ),
        )!;
        expect(
          orphan,
          0,
          reason:
              'tidak boleh ada cards dengan qari_id yatim setelah kegagalan',
        );
      },
    );
  });
}

Future<Database> _openSeededDatabase() async {
  final Database db = await databaseFactory.openDatabase(
    inMemoryDatabasePath,
    options: OpenDatabaseOptions(singleInstance: false),
  );

  final String schema = await rootBundle.loadString(
    'migrations/V001_initial_schema.sql',
  );
  await db.execute(schema);
  await db.execute('PRAGMA foreign_keys = ON');

  await DatabaseInit.createDefaultUser(db, 'T1');
  await DatabaseInit.createDefaultSettings(db);

  await SeedDatabase.seedTestData(db, reset: true);
  return db;
}
