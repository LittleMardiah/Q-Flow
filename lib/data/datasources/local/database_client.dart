import 'package:sqflite/sqflite.dart';

class DatabaseClient {
  final Database _db;

  DatabaseClient(this._db);

  Future<void> applyPragma(String deviceTier) async {
    await _db.execute('PRAGMA journal_mode = WAL');
    await _db.execute('PRAGMA synchronous = NORMAL');
    await _db.execute('PRAGMA cache_size = -32000');
    await _db.execute('PRAGMA foreign_keys = ON');
    await _db.execute('PRAGMA temp_store = MEMORY');
    await _db.execute('PRAGMA locking_mode = NORMAL');
    await _db.execute('PRAGMA busy_timeout = 5000');

    switch (deviceTier) {
      case 'T1':
        await _db.execute('PRAGMA wal_autocheckpoint = 1000');
        await _db.execute('PRAGMA mmap_size = 268435456');
        break;
      case 'T2':
        await _db.execute('PRAGMA wal_autocheckpoint = 500');
        await _db.execute('PRAGMA mmap_size = 134217728');
        break;
      case 'T3':
      default:
        await _db.execute('PRAGMA wal_autocheckpoint = 100');
        await _db.execute('PRAGMA optimize');
        await _db.execute('PRAGMA analysis_limit = 1000');
        break;
    }
  }

  Future<void> createIndexes() async {
    const List<String> statements = [
      '''
      CREATE INDEX IF NOT EXISTS idx_cards_next_review ON cards(next_review_at_unix ASC)
        WHERE is_deleted = 0 AND is_new = 0 AND is_suspended = 0
      ''',
      '''
      CREATE INDEX IF NOT EXISTS idx_cards_frozen_until ON cards(frozen_until_unix)
        WHERE frozen_until_unix IS NOT NULL AND is_deleted = 0
      ''',
      'CREATE INDEX IF NOT EXISTS idx_cards_deck_id ON cards(deck_id)',
      'CREATE INDEX IF NOT EXISTS idx_reviews_card_id ON reviews(card_id)',
      'CREATE INDEX IF NOT EXISTS idx_reviews_user_id ON reviews(user_id)',
      'CREATE INDEX IF NOT EXISTS idx_decks_user_id ON decks(user_id)',
      '''
      CREATE INDEX IF NOT EXISTS idx_statistics_user_id
        ON statistics(user_id, stats_date_unix DESC)
      ''',
      '''
      CREATE INDEX IF NOT EXISTS idx_sync_queue_status
        ON sync_queue(sync_status) WHERE sync_status != 'synced'
      ''',
      '''
      CREATE INDEX IF NOT EXISTS idx_users_updated_at
        ON users(updated_at_unix DESC)
      ''',
    ];

    final List<String> failures = <String>[];

    for (final String statement in statements) {
      try {
        await _db.execute(statement);
      } catch (_) {
        final int match = statement.indexOf('CREATE INDEX IF NOT EXISTS');
        final String rest = statement
            .substring(match + 'CREATE INDEX IF NOT EXISTS'.length)
            .trim();
        final String name = rest.substring(0, rest.indexOf(' '));
        failures.add(name);
      }
    }

    if (failures.isNotEmpty) {
      throw StateError('Failed to create indexes: ${failures.join(', ')}');
    }
  }
}
