import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

/// Seed data dan loader untuk test fixtures Phase 1 (Roadmap Hari 9).
///
/// Data kanonik (decks, cards, qaris) berada di lib/ agar aplikasi dan test
/// berbagi satu sumber kebenaran (test/ tidak boleh di-import dari lib/).
///
/// Ekspektasi roadmap: 3 decks, 225 cards, 5 qaris.
class SeedDatabase {
  SeedDatabase._();

  static const String defaultUserId = 'default-user';

  static const String deckQuranId = 'deck-quranic';
  static const String deckEnglishId = 'deck-english';
  static const String deckScienceId = 'deck-science';

  static const int quranDeckCards = 50;
  static const int englishDeckCards = 100;
  static const int scienceDeckCards = 75;

  /// Total cards = 50 + 100 + 75 = 225.
  static const int sampleCardCount =
      quranDeckCards + englishDeckCards + scienceDeckCards;

  static const String qarianHusaryId = 'qari-004';
  static const String qarianShatriId = 'qari-005';

  /// Fixture decks (3). Berisi statistik denormalized yang dihitung dari cards.
  static final List<Map<String, Object?>> sampleDecks = _buildSampleDecks(
    sampleCards,
  );

  /// Fixture cards (225) dengan variasi FSRS: new, learning (S 1-7), mature
  /// (S > 30) dan difficulty spread (0.1 / 0.5 / 0.9).
  static final List<Map<String, Object?>> sampleCards = _buildSampleCards();

  /// Fixture qaris (5): 3 sudah di-seed migration + 2 tambahan,
  /// sehingga hasil akhir untuk seed ulang tetap 5.
  static final List<Map<String, Object?>> sampleQaris = _buildSampleQaris();

  /// Menyuntikkan fixture test data ke [db].
  ///
  /// Saat [reset] true (default), tabel fixtures (reviews, audio_files,
  /// waveforms, statistics, cards, sync_queue, decks, qaris) dibersihkan
  /// terlebih dahulu. Seluruh operasi dibungkus transaksi dan memakai
  /// ConflictAlgorithm.ignore sehingga idempotent.
  static Future<SeedResult> seedTestData(
    Database db, {
    bool reset = true,
  }) async {
    await db.transaction((Transaction txn) async {
      if (reset) {
        await txn.delete('reviews');
        await txn.delete('audio_files');
        await txn.delete('waveforms');
        await txn.delete('statistics');
        await txn.delete('cards');
        await txn.delete('sync_queue');
        await txn.delete('decks');
        await txn.delete('qaris');
      }

      final Batch batch = txn.batch();
      for (final Map<String, Object?> qari in sampleQaris) {
        batch.insert(
          'qaris',
          qari,
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      for (final Map<String, Object?> deck in sampleDecks) {
        batch.insert(
          'decks',
          deck,
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      for (final Map<String, Object?> card in sampleCards) {
        batch.insert(
          'cards',
          card,
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      await batch.commit(noResult: true);
    });

    final int deckCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM decks'),
    )!;
    final int cardCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM cards'),
    )!;
    final int qariCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM qaris'),
    )!;

    debugPrint(
      'SeedDatabase: $deckCount decks, $cardCount cards, $qariCount qaris loaded.',
    );

    return SeedResult(
      decksInserted: deckCount,
      cardsInserted: cardCount,
      qarisInserted: qariCount,
      decksTotal: deckCount,
      cardsTotal: cardCount,
      qarisTotal: qariCount,
    );
  }

  // ---------------------------------------------------------------------------
  // QARIS
  // ---------------------------------------------------------------------------

  static List<Map<String, Object?>> _buildSampleQaris() {
    final String nowIso = DateTime.now().toIso8601String();
    final int nowUnix = DateTime.now().millisecondsSinceEpoch ~/ 1000;

    return <Map<String, Object?>>[
      <String, Object?>{
        'id': 'qari-001',
        'name': 'Mishari Al-Ajamy',
        'name_ar': 'مشاري العفاسي',
        'recitation_style': 'tajweed',
        'country': 'Kuwait',
        'language': 'ar',
        'audio_format': 'AAC',
        'sample_rate_hz': 44100,
        'bitrate_kbps': 128,
        'is_active': 1,
        'is_default': 1,
        'rating': 4.9,
        'id_sync_status': 'local',
        'created_at': nowIso,
        'updated_at': nowIso,
        'created_at_unix': nowUnix,
        'updated_at_unix': nowUnix,
        'is_deleted': 0,
      },
      <String, Object?>{
        'id': 'qari-002',
        'name': 'Abdul Basit',
        'name_ar': 'عبد الباسط',
        'recitation_style': 'tarteel',
        'country': 'Egypt',
        'language': 'ar',
        'audio_format': 'AAC',
        'sample_rate_hz': 44100,
        'bitrate_kbps': 128,
        'is_active': 1,
        'is_default': 0,
        'rating': 4.8,
        'id_sync_status': 'local',
        'created_at': nowIso,
        'updated_at': nowIso,
        'created_at_unix': nowUnix,
        'updated_at_unix': nowUnix,
        'is_deleted': 0,
      },
      <String, Object?>{
        'id': 'qari-003',
        'name': 'Muhammad Ayyoub',
        'name_ar': 'محمد أيوب',
        'recitation_style': 'memorization',
        'country': 'Saudi Arabia',
        'language': 'ar',
        'audio_format': 'AAC',
        'sample_rate_hz': 44100,
        'bitrate_kbps': 128,
        'is_active': 1,
        'is_default': 0,
        'rating': 4.7,
        'id_sync_status': 'local',
        'created_at': nowIso,
        'updated_at': nowIso,
        'created_at_unix': nowUnix,
        'updated_at_unix': nowUnix,
        'is_deleted': 0,
      },
      <String, Object?>{
        'id': qarianHusaryId,
        'name': 'Al-Husary',
        'name_ar': 'الحصري',
        'recitation_style': 'memorization',
        'country': 'Egypt',
        'language': 'ar',
        'audio_format': 'AAC',
        'sample_rate_hz': 44100,
        'bitrate_kbps': 128,
        'is_active': 1,
        'is_default': 0,
        'rating': 4.9,
        'id_sync_status': 'local',
        'created_at': nowIso,
        'updated_at': nowIso,
        'created_at_unix': nowUnix,
        'updated_at_unix': nowUnix,
        'is_deleted': 0,
      },
      <String, Object?>{
        'id': qarianShatriId,
        'name': 'Abu Bakr Al-Shatri',
        'name_ar': 'أبو بكر الشاطري',
        'recitation_style': 'tajweed',
        'country': 'Saudi Arabia',
        'language': 'ar',
        'audio_format': 'AAC',
        'sample_rate_hz': 44100,
        'bitrate_kbps': 128,
        'is_active': 1,
        'is_default': 0,
        'rating': 4.8,
        'id_sync_status': 'local',
        'created_at': nowIso,
        'updated_at': nowIso,
        'created_at_unix': nowUnix,
        'updated_at_unix': nowUnix,
        'is_deleted': 0,
      },
    ];
  }

  // ---------------------------------------------------------------------------
  // DECKS
  // ---------------------------------------------------------------------------

  static List<Map<String, Object?>> _buildSampleDecks(
    List<Map<String, Object?>> cards,
  ) {
    final String nowIso = DateTime.now().toIso8601String();
    final int nowUnix = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final int dueCutoff = DateTime.now().millisecondsSinceEpoch ~/ 1000;

    final Map<String, _DeckStats> stats = _countDeckStats(cards, dueCutoff);

    return <Map<String, Object?>>[
      _deckRow(
        deckQuranId,
        'Quranic Verses (Mutasyabihat)',
        'quran',
        stats[deckQuranId]!,
        nowIso,
        nowUnix,
      ),
      _deckRow(
        deckEnglishId,
        'English Vocabulary',
        'vocabulary',
        stats[deckEnglishId]!,
        nowIso,
        nowUnix,
      ),
      _deckRow(
        deckScienceId,
        'Islamic Science',
        'science',
        stats[deckScienceId]!,
        nowIso,
        nowUnix,
      ),
    ];
  }

  static Map<String, _DeckStats> _countDeckStats(
    List<Map<String, Object?>> cards,
    int dueCutoff,
  ) {
    final Map<String, _DeckStats> result = <String, _DeckStats>{
      deckQuranId: _DeckStats.zero(),
      deckEnglishId: _DeckStats.zero(),
      deckScienceId: _DeckStats.zero(),
    };

    for (final Map<String, Object?> card in cards) {
      final String deckId = card['deck_id']! as String;
      final _DeckStats s = result[deckId]!;
      s.totalCards++;
      if (card['is_new'] == 1) {
        s.newCards++;
      }
      final int? nextReviewUnix = card['next_review_at_unix'] as int?;
      if (card['is_new'] == 0 &&
          nextReviewUnix != null &&
          nextReviewUnix <= dueCutoff) {
        s.dueCards++;
      }
    }
    return result;
  }

  static Map<String, Object?> _deckRow(
    String id,
    String name,
    String category,
    _DeckStats stats,
    String nowIso,
    int nowUnix,
  ) {
    return <String, Object?>{
      'id': id,
      'user_id': defaultUserId,
      'name': name,
      'description': 'Sample $category deck (Phase 1 fixtures)',
      'category': category,
      'total_cards': stats.totalCards,
      'due_cards': stats.dueCards,
      'new_cards': stats.newCards,
      'cards_reviewed_today': 0,
      'daily_limit_cards': 20,
      'fsrs_request_retention': 0.9,
      'fsrs_max_increase': 1.5,
      'deck_version': 1,
      'source_format': 'json',
      'id_sync_status': 'local',
      'created_at': nowIso,
      'updated_at': nowIso,
      'created_at_unix': nowUnix,
      'updated_at_unix': nowUnix,
      'is_deleted': 0,
    };
  }

  // ---------------------------------------------------------------------------
  // CARDS
  // ---------------------------------------------------------------------------

  static List<Map<String, Object?>> _buildSampleCards() {
    final DateTime now = DateTime.now();
    final String nowIso = now.toIso8601String();
    final int nowUnix = now.millisecondsSinceEpoch ~/ 1000;

    final List<Map<String, Object?>> cards = <Map<String, Object?>>[];
    int seq = 0;

    cards.addAll(
      _buildCardsForDeck(
        deckQuranId,
        quranDeckCards,
        seq,
        now,
        nowIso,
        nowUnix,
      ),
    );
    seq += quranDeckCards;
    cards.addAll(
      _buildCardsForDeck(
        deckEnglishId,
        englishDeckCards,
        seq,
        now,
        nowIso,
        nowUnix,
      ),
    );
    seq += englishDeckCards;
    cards.addAll(
      _buildCardsForDeck(
        deckScienceId,
        scienceDeckCards,
        seq,
        now,
        nowIso,
        nowUnix,
      ),
    );

    return cards;
  }

  static List<Map<String, Object?>> _buildCardsForDeck(
    String deckId,
    int count,
    int startSeq,
    DateTime now,
    String nowIso,
    int nowUnix,
  ) {
    final List<Map<String, Object?>> cards = <Map<String, Object?>>[];
    for (int i = 0; i < count; i++) {
      final int seq = startSeq + i + 1;
      cards.add(_buildSampleCard(seq, deckId, i, now, nowIso, nowUnix));
    }
    return cards;
  }

  static Map<String, Object?> _buildSampleCard(
    int seq,
    String deckId,
    int indexInDeck,
    DateTime now,
    String nowIso,
    int nowUnix,
  ) {
    // Pola state FSRS berulang: 4 new, 4 learning (S 1-7), 4 mature (S > 30).
    final int cycle = indexInDeck % 12;
    final bool isNew = cycle < 4;
    final bool isMature = cycle >= 8;

    const List<double> difficulties = <double>[0.1, 0.5, 0.9];
    final double difficulty = difficulties[indexInDeck % difficulties.length];

    final double stability;
    final double retention;
    final int reps;
    final int lapses;
    final int? nextReviewUnix;
    final String? nextReviewIso;
    final int? lastReviewUnix;
    final String? lastReviewIso;

    if (isNew) {
      stability = 1.0;
      retention = 0.95;
      reps = 0;
      lapses = 0;
      nextReviewUnix = null;
      nextReviewIso = null;
      lastReviewUnix = null;
      lastReviewIso = null;
    } else {
      if (isMature) {
        const List<double> matureStabilities = <double>[
          40.0,
          60.0,
          90.0,
          120.0,
        ];
        final int m = cycle - 8;
        stability = matureStabilities[m];
        retention = 0.9 - m * 0.04;
        reps = 12 + m * 3;
        lapses = m;
      } else {
        const List<double> learningStabilities = <double>[2.0, 3.0, 5.0, 7.0];
        final int l = cycle - 4;
        stability = learningStabilities[l];
        retention = 0.9 - l * 0.03;
        reps = 1 + l;
        lapses = 0;
      }

      final bool isDue = indexInDeck % 3 == 0;
      if (isDue) {
        // Sudah lewat jadwal (overdue) agar query due cards punya hasil.
        final int overdueSeconds = (stability / 2).round() * 86400;
        nextReviewUnix = nowUnix - overdueSeconds;
        nextReviewIso = DateTime.fromMillisecondsSinceEpoch(
          nextReviewUnix * 1000,
        ).toIso8601String();
      } else {
        final int inDays = (stability / 4).ceil().clamp(1, 30);
        nextReviewUnix = nowUnix + inDays * 86400;
        nextReviewIso = DateTime.fromMillisecondsSinceEpoch(
          nextReviewUnix * 1000,
        ).toIso8601String();
      }

      lastReviewUnix = nowUnix - (reps + 2) * 86400;
      lastReviewIso = DateTime.fromMillisecondsSinceEpoch(lastReviewUnix * 1000)
          .toIso8601String();
    }

    final _CardContent content = _contentFor(deckId, indexInDeck);

    return <String, Object?>{
      'id': 'card-${seq.toString().padLeft(3, '0')}',
      'deck_id': deckId,
      'user_id': defaultUserId,
      'front_text': content.front,
      'back_text': content.back,
      'front_notes': content.notes,
      'qari_id': content.qariId,
      'surah': content.surah,
      'ayah_start': content.ayahStart,
      'ayah_end': content.ayahEnd,
      'harakat_preserved': content.harakatPreserved,
      'fsrs_stability_days': stability,
      'fsrs_difficulty': difficulty,
      'fsrs_retention_prob': retention,
      'fsrs_reps': reps,
      'fsrs_lapses': lapses,
      'next_review_at': nextReviewIso,
      'next_review_at_unix': nextReviewUnix,
      'last_review_at': lastReviewIso,
      'last_review_at_unix': lastReviewUnix,
      'is_new': isNew ? 1 : 0,
      'is_suspended': 0,
      'is_buried': 0,
      'id_sync_status': 'local',
      'created_at': nowIso,
      'updated_at': nowIso,
      'created_at_unix': nowUnix,
      'updated_at_unix': nowUnix,
      'is_deleted': 0,
    };
  }

  // ---------------------------------------------------------------------------
  // CONTENT
  // ---------------------------------------------------------------------------

  /// Kumpulan ayat dengan harakat (berpola) untuk deck Quran.
  static const List<String> _quranHarakatFronts = <String>[
    'ذَٰلِكَ الْكِتَٰبُ لَا رَيْبَ فِيهِ',
    'هُدًى لِّلْمُتَّقِينَ',
    'الَّذِينَ يُؤْمِنُونَ بِالْغَيْبِ',
    'وَيُقِيمُونَ الصَّلَوٰةَ',
    'أُو۟لَٰٓئِكَ عَلَىٰ هُدًى',
    'خَتَمَ اللَّهُ عَلَىٰ قُلُوبِهِمْ',
  ];

  /// Kumpulan ayat tanpa harakat untuk uji match harakat-stripped (F005).
  static const List<String> _quranPlainFronts = <String>[
    'الم',
    'ايات',
    'قال تعالى',
    'ان الذين كفروا',
    'والله ما نحن بمهدنين',
    'اولئك هم المفلحون',
  ];

  static _CardContent _contentFor(String deckId, int indexInDeck) {
    final bool harakat = indexInDeck % 2 == 0;
    if (deckId == deckQuranId) {
      final String front = harakat
          ? _quranHarakatFronts[indexInDeck % _quranHarakatFronts.length]
          : _quranPlainFronts[indexInDeck % _quranPlainFronts.length];
      final int ayah = indexInDeck + 1;
      return _CardContent(
        front: front,
        back: 'Terjemahan ayat ke-$ayah dari Surah Al-Baqarah.',
        notes: 'Surah Al-Baqarah, ayat $ayah',
        qariId: 'qari-001',
        surah: 'Al-Baqarah',
        ayahStart: ayah,
        ayahEnd: ayah,
        harakatPreserved: harakat ? 1 : 0,
      );
    }

    if (deckId == deckEnglishId) {
      final int idx = indexInDeck % _vocabulary.length;
      final _WordPair pair = _vocabulary[idx];
      return _CardContent(
        front: pair.front,
        back: pair.back,
        notes: 'Vocabulary item ${indexInDeck + 1}',
        harakatPreserved: 0,
      );
    }

    final int idx = indexInDeck % _science.length;
    final _ScienceFact fact = _science[idx];
    return _CardContent(
      front: fact.front,
      back: fact.back,
      notes: 'Islamic science flashcard ${indexInDeck + 1}',
      harakatPreserved: 0,
    );
  }

  static const List<_WordPair> _vocabulary = <_WordPair>[
    _WordPair('hafalan', 'memorization'),
    _WordPair('murojaah', 'review / repetition'),
    _WordPair('tadabbur', 'contemplation'),
    _WordPair('tajwid', 'rules of Quranic recitation'),
    _WordPair('ikhlas', 'sincerity'),
    _WordPair('sabab', 'cause / reason'),
    _WordPair('hikmah', 'wisdom'),
    _WordPair('niat', 'intention'),
    _WordPair('istiqamah', 'steadfastness'),
    _WordPair('tabiat', 'nature / habit'),
    _WordPair('ilmu', 'knowledge'),
    _WordPair('amal', 'deed / action'),
  ];

  static const List<_ScienceFact> _science = <_ScienceFact>[
    _ScienceFact(
      'Siapa tokoh astronom Muslim terkenal?',
      'Al-Battani (858-929 M), penyempurna perhitungan gerak matahari.',
    ),
    _ScienceFact(
      'Apa kontribusi Al-Khawarizmi dalam matematika?',
      'Bapak aljabar, penulis "Al-Jabr wa al-Muqabala".',
    ),
    _ScienceFact(
      'Sebutkan tokoh kedokteran dari dunia Islam.',
      'Ibnu Sina (Avicenna), penulis "Al-Qanun fi al-Tibb".',
    ),
    _ScienceFact(
      'Apa itu observatorium di era Islam?',
      'Fasilitas riset astronomi, contohnya Observatorium Maragha.',
    ),
    _ScienceFact(
      'Sebutkan salah satu penemu optik dari dunia Islam.',
      'Ibnu al-Haytham (Alhazen), pelopor metode ilmiah dalam optik.',
    ),
    _ScienceFact(
      'Apa kontribusi Al-Zahrawi dalam bedah?',
      'Bapak bedah modern, penulis "Al-Tasrif".',
    ),
    _ScienceFact(
      'Sebutkan kontribusi dunia Islam dalam kimia.',
      'Jabir ibn Hayyan, pelopor kimia eksperimental.',
    ),
    _ScienceFact(
      'Apa sistem angka yang disebarkan dunia Islam ke Eropa?',
      'Sistem angka Arab/Hindu dengan konsep nol.',
    ),
    _ScienceFact(
      'Sebutkan penemu kincir angin dalam tradisi Islam.',
      'Kincir angin Persia (sekitar abad ke-9 M).',
    ),
    _ScienceFact(
      'Apa karya utama Al-Biruni?',
      '"Kitab al-Tafhim" dan kajian geodesi/trigonometri.',
    ),
  ];
}

/// Statistik denormalized sebuah deck yang dihitung dari card fixtures.
class _DeckStats {
  int totalCards;
  int newCards;
  int dueCards;

  _DeckStats({
    required this.totalCards,
    required this.newCards,
    required this.dueCards,
  });

  static _DeckStats zero() =>
      _DeckStats(totalCards: 0, newCards: 0, dueCards: 0);
}

/// Hasil proses seed: jumlah baris per tabel.
class SeedResult {
  final int decksInserted;
  final int cardsInserted;
  final int qarisInserted;
  final int decksTotal;
  final int cardsTotal;
  final int qarisTotal;

  const SeedResult({
    required this.decksInserted,
    required this.cardsInserted,
    required this.qarisInserted,
    required this.decksTotal,
    required this.cardsTotal,
    required this.qarisTotal,
  });

  @override
  String toString() {
    return 'SeedResult(decks=$decksTotal, cards=$cardsTotal, qaris=$qarisTotal)';
  }
}

/// Konten sebuah card fixture.
class _CardContent {
  final String front;
  final String back;
  final String? notes;
  final String? qariId;
  final String? surah;
  final int? ayahStart;
  final int? ayahEnd;
  final int? harakatPreserved;

  const _CardContent({
    required this.front,
    required this.back,
    this.notes,
    this.qariId,
    this.surah,
    this.ayahStart,
    this.ayahEnd,
    this.harakatPreserved,
  });
}

/// Pasangan kosakata Inggris (front) -> terjemahan (back).
class _WordPair {
  final String front;
  final String back;

  const _WordPair(this.front, this.back);
}

/// Fakta sains Islam (front soal, back jawaban).
class _ScienceFact {
  final String front;
  final String back;

  const _ScienceFact(this.front, this.back);
}
