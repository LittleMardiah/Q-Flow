import 'package:flutter/material.dart';

/// Sumber string terpusat Q-Flow untuk Bahasa Indonesia (`id`) dan Bahasa
/// Inggris (`en`). Mengikuti `SettingsModel.languageCode` secara reaktif
/// melalui [QFlowL10nScope] tanpa ketergantungan paket eksternal.
class QFlowL10n {
  final String languageCode;

  const QFlowL10n(this.languageCode);

  bool get isEnglish => languageCode == 'en';

  static QFlowL10n of(BuildContext context) {
    final QFlowL10nScope? scope = context
        .dependOnInheritedWidgetOfExactType<QFlowL10nScope>();
    return scope?.l10n ?? const QFlowL10n('id');
  }

  /// Helper ringkas memilih teks sesuai bahasa aktif.
  String t(String id, String en) => isEnglish ? en : id;

  // ─── Navigasi Utama & Header ─────────────────────────────────────────
  String get navHome => 'Home';
  String get navQuran => 'Quran';
  String get navPractice => t('Latihan', 'Practice');
  String get navVocabulary => t('Kosakata', 'Vocabulary');
  String get navReview => 'Review';
  String get navStats => t('Statistik', 'Statistics');
  String get navSettings => t('Setelan', 'Settings');

  String get titleHome => 'Home';
  String get titleQuran => t('Baca Quran', 'Read Quran');
  String get titlePractice => t('Ruang Latihan', 'Practice Hub');
  String get titleVocabulary => t('Leksikon Quran', 'Quran Lexicon');
  String get titleReview => 'FSRS Review';
  String get titleStats => t('Statistik', 'Statistics');
  String get titleSettings => t('Setelan', 'Settings');

  String get comfortEyesTooltip => t(
    'Mode Nyaman Mata — perbesar teks Arab',
    'Eye Comfort Mode — enlarge Arabic text',
  );

  // ─── Home ────────────────────────────────────────────────────────────
  String get lastReadBadge => t('● Terakhir Dibaca', '● Last Read');
  String istiqamahBadge(int days) => days == 0
      ? t('Istiqamah · mulai hari ini', 'Streak · start today')
      : t('Istiqamah · $days hari', 'Streak · $days days');
  String qariHeroSummary(String qariName) => t(
    'Qari: $qariName · Pewarnaan Tajwid presisi per huruf pemicu.',
    'Qari: $qariName · Precision trigger-letter Tajwid coloring.',
  );
  String get continueMushaf =>
      t('Lanjutkan Baca Mushaf', 'Continue Reading Mushaf');
  String get metricMemorized => t('Ayat Hafal', 'Memorized');
  String get metricFsrsQueue => t('Antrean FSRS', 'FSRS Queue');
  String get metricTajwidLaws => t('Hukum Tajwid', 'Tajwid Laws');
  String get mainSpaces => t('RUANG UTAMA', 'MAIN SPACES');
  String get navRowQuranTitle =>
      t('Baca Quran Full Surah', 'Read Full Surah Quran');
  String get navRowQuranDesc => t(
    'Mushaf Mengalir atau Fokus Ayat dengan sorotan huruf Tajwid & audio Qari.',
    'Flowing Mushaf or Ayah Focus with Tajwid letter highlights & Qari audio.',
  );
  String get navRowStudyTitle =>
      t('Latihan Hafalan & Mode Tes Tajwid', 'Memorization & Tajwid Test Mode');
  String get navRowStudyDesc => t(
    'Masking ayat interaktif & uji identifikasi hukum tanpa bocoran warna.',
    'Interactive ayah masking & leak-free Tajwid law identification.',
  );
  String get navRowVocabTitle =>
      t('Kosakata & Konteks Ayat', 'Vocabulary & Ayah Context');
  String get navRowVocabDesc => t(
    'Pahami akar kata Al-Quran beserta potongan ayat aslinya.',
    'Understand Quranic word roots alongside their original verses.',
  );
  String get createNewDeck => t('Create New Deck', 'Create New Deck');

  // ─── Mushaf (Baca Quran) ─────────────────────────────────────────────
  String get mushafKicker => t('BACA QURAN', 'READ QURAN');
  String get mushafHeading => t('Mushaf Bertajwid', 'Tajwid Mushaf');
  String get modeFlow => t('Lembaran', 'Page');
  String get modeFocus => t('Fokus', 'Focus');
  String get toggleTranslation => t('Terjemah', 'Translation');
  String get toggleZen => 'Zen';
  String get exitZen => t('Keluar Mode Zen', 'Exit Zen Mode');
  String get quickJump => t('Lompat', 'Jump');
  String reviewJumpLabel(int count) => t('Ulang ($count)', 'Review ($count)');
  String get prevAyah => t('‹ Sebelumnya', '‹ Previous');
  String get nextAyah => t('Berikutnya ›', 'Next ›');
  String get stopAudio => t('Henti', 'Stop');
  String get playQari => t('▶ Putar Qari', '▶ Play Qari');
  String get pauseAudio => t('❚❚ Jeda Audio', '❚❚ Pause Audio');
  String get quickJumpHint =>
      t('Cari surah atau ketik 67:3...', 'Search surah or type 67:3...');
  String get verseActionPlay => t('Putar Ayat', 'Play Verse');
  String get verseActionCopyArabic => t('Salin Ayat', 'Copy Verse');
  String get verseActionCopyTranslation =>
      t('Salin Terjemahan', 'Copy Translation');
  String get verseActionShare => t('Bagikan Ayat', 'Share Verse');
  String get copiedArabicMsg =>
      t('Ayat Arab disalin ke clipboard.', 'Arabic verse copied to clipboard.');
  String get copiedTranslationMsg =>
      t('Terjemahan disalin ke clipboard.', 'Translation copied to clipboard.');
  String get sharedVerseMsg => t(
    'Teks ayat siap dibagikan (disalin ke clipboard).',
    'Verse ready to share (copied to clipboard).',
  );

  // ─── Kosakata, Latihan & Review ──────────────────────────────────────
  String get studyHubEyebrow => t('RUANG BELAJAR UTAMA', 'MAIN PRACTICE HUB');
  String get studyHubHeading =>
      t('Mau latihan apa sekarang?', 'What would you like to practice?');
  String get studyHubSubtitle => t(
    'Pilih kategori. Semua progres tersimpan offline.',
    'Choose a category. All progress is saved offline.',
  );
  String get vocabHeader => t('KOSAKATA QURAN', 'QURAN VOCABULARY');
  String get reviewQueueTitle => t('Antrean Review', 'Review Queue');
  String get reviewQueueEmpty => t(
    'Tidak ada kartu jatuh tempo. Antrean bersih.',
    'No cards due. Queue is clear.',
  );
  String reviewQueueDue(int count) => t(
    '$count kartu jatuh tempo siap diulang.',
    '$count due cards ready to review.',
  );
  String dueBadge(int count) => t('$count jatuh tempo', '$count due');

  // ─── Setelan ─────────────────────────────────────────────────────────
  String get qariSectionTitle => t('Pemilih Qari Utama', 'Primary Qari');
  String get qariSectionDesc => t(
    'Bacaan murottal yang dipakai pemutar audio di halaman Quran.',
    'Recitation voice used by the audio player on the Quran page.',
  );
  String get showTranslationTitle =>
      t('Tampilkan Terjemahan', 'Show Translation');
  String get showTranslationDesc => t(
    'Sertakan arti bahasa Indonesia di bawah ayat.',
    'Display verse translation below the Arabic text.',
  );
  String get tajwidLawsTitle =>
      t('Pengaturan 10 Hukum Tajwid', '10 Tajwid Laws Settings');
  String lawsActiveBadge(int active) =>
      t('$active / 10 Aktif', '$active / 10 Active');
  String get masterTajwidTitle =>
      t('Aktifkan Pewarnaan Tajwid', 'Enable Tajwid Coloring');
  String get masterTajwidDesc => t(
    'Sakelar utama seluruh 10 hukum di Mushaf & Latihan.',
    'Master switch for all 10 laws in Mushaf & Practice.',
  );
  String get enableAllLaws => t('✓ Nyalakan Semua (10)', '✓ Enable All (10)');
  String get disableAllLaws => t('✕ Matikan Semua', '✕ Disable All');
  String get canvasThemeTitle => t('Suasana Kanvas', 'Canvas Theme');
}

/// Scope `InheritedWidget` yang menyebarkan [QFlowL10n] aktif ke seluruh pohon
/// widget secara instan saat pengguna mengganti bahasa di Setelan.
class QFlowL10nScope extends InheritedWidget {
  final QFlowL10n l10n;

  QFlowL10nScope({
    super.key,
    required String languageCode,
    required super.child,
  }) : l10n = QFlowL10n(languageCode);

  @override
  bool updateShouldNotify(QFlowL10nScope oldWidget) =>
      oldWidget.l10n.languageCode != l10n.languageCode;
}
