import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

class DeckRepositoryImpl {
  final Database _db;

  const DeckRepositoryImpl(this._db);

  static const String defaultUserId = 'default-user';

  /// Karakter format tak terlihat (zero-width) tidak dihitung sebagai isi
  /// nama dan dibuang saat menilai keterbacaan.
  static final RegExp _invisibleCharacters = RegExp(r'[\u200B-\u200D\uFEFF]');

  /// Membuat deck kosong yang langsung tampil di Home.
  ///
  /// Panjang nama dihitung per rune, bukan per code unit UTF-16, sehingga satu
  /// emoji tidak dianggap dua karakter dan batas 80 konsisten untuk teks
  /// non-ASCII. Nama yang hanya berisi whitespace/karakter tak terlihat tetap
  /// ditolak karena akan tampil kosong di daftar deck.
  Future<String> createDeck({
    required String name,
    required String category,
  }) async {
    final String cleanName = name.trim();
    final int nameLength = cleanName.runes.length;
    final String visibleName = cleanName
        .replaceAll(_invisibleCharacters, '')
        .trim();
    if (nameLength < 2 || nameLength > 80 || visibleName.runes.length < 2) {
      throw ArgumentError(
        'Deck name must contain 2..80 visible characters after trimming.',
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
