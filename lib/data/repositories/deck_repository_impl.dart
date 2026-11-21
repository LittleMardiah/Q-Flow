import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

class DeckRepositoryImpl {
  final Database _db;

  const DeckRepositoryImpl(this._db);

  static const String defaultUserId = 'default-user';

  /// Membuat deck kosong yang langsung tampil di Home.
  Future<String> createDeck({
    required String name,
    required String category,
  }) async {
    final String cleanName = name.trim();
    if (cleanName.length < 2 || cleanName.length > 80) {
      throw ArgumentError(
        'Deck name must contain 2..80 characters after trimming.',
      );
    }
    if (!const <String>{
      'quran',
      'vocabulary',
      'tajwid',
      'general',
    }.contains(category)) {
      throw ArgumentError.value(category, 'category', 'Unknown category.');
    }

    final DateTime now = DateTime.now();
    final String nowIso = now.toIso8601String();
    final int nowUnix = now.millisecondsSinceEpoch ~/ 1000;
    final Map<String, String> visuals = switch (category) {
      'quran' => <String, String>{'color': '#047857', 'icon': '📖'},
      'vocabulary' => <String, String>{'color': '#0369A1', 'icon': '🗣️'},
      'tajwid' => <String, String>{'color': '#7E22CE', 'icon': '🎨'},
      _ => <String, String>{'color': '#B45309', 'icon': '🔍'},
    };
    final String id = const Uuid().v4();

    await _db.insert('decks', <String, Object?>{
      'id': id,
      'user_id': defaultUserId,
      'name': cleanName,
      'description': 'Deck dibuat dari Home',
      'category': category,
      'color_hex': visuals['color'],
      'icon_emoji': visuals['icon'],
      'total_cards': 0,
      'due_cards': 0,
      'new_cards': 0,
      'cards_reviewed_today': 0,
      'daily_limit_cards': 20,
      'fsrs_request_retention': 0.9,
      'fsrs_max_increase': 1.5,
      'deck_version': 1,
      'source_format': 'manual',
      'id_sync_status': 'local',
      'created_at': nowIso,
      'updated_at': nowIso,
      'created_at_unix': nowUnix,
      'updated_at_unix': nowUnix,
      'is_deleted': 0,
    });
    return id;
  }
}
