import 'dart:convert';

import '../../data/repositories/import_export_repository_impl.dart';

/// Pratinjau sebuah file/deck JSON sebelum di-import.
class ImportPreview {
  final String deckName;
  final int cardCount;

  const ImportPreview({required this.deckName, required this.cardCount});

  static ImportPreview fromJsonString(String jsonString) {
    final Object? decoded;
    try {
      decoded = jsonDecode(jsonString);
    } on FormatException {
      throw const FormatException('Invalid JSON.');
    }

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('JSON root must be an object.');
    }

    final Object? cardsValue = decoded['cards'];
    final int cardCount = cardsValue is List ? cardsValue.length : 0;

    return ImportPreview(
      deckName: decoded['deck_name'] as String? ?? 'Unnamed Deck',
      cardCount: cardCount,
    );
  }
}

class ImportExportUsecase {
  final ImportExportRepositoryImpl _repository;

  const ImportExportUsecase(this._repository);

  /// Serialisasi deck [deckId] menjadi JSON string yang siap dibagikan.
  Future<String> exportDeckToJson(String deckId) {
    return _repository.exportDeckToJson(deckId);
  }

  /// Serialisasi deck [deckId] menjadi CSV string (TD-QF-015).
  Future<String> exportDeckToCsv(String deckId) {
    return _repository.exportDeckToCsv(deckId);
  }

  /// Import deck dari [jsonString] dengan nama [deckName].
  ///
  /// Internally memanggil [ImportExportRepositoryImpl.importDeckFromJson]
  /// (menghasilkan UUID baru untuk deck & cards; strategi konflik
  /// merge/skip/overwrite adalah placeholder menuju V1.1).
  Future<void> importDeckFromJson(String jsonString, String deckName) async {
    await _repository.importDeckFromJson(jsonString, deckName);
  }
}
