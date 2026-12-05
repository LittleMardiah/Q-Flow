import 'package:flutter/material.dart';

/// Sumber string terpusat Q-Flow untuk Bahasa Indonesia (`id`), Bahasa Inggris
/// (`en`), dan Bahasa Arab (`ar`). Mengikuti `SettingsModel.languageCode` secara
/// reaktif melalui [QFlowL10nScope] tanpa ketergantungan paket eksternal.
class QFlowL10n {
  final String languageCode;

  const QFlowL10n(this.languageCode);

  bool get isEnglish => languageCode == 'en';
  bool get isArabic => languageCode == 'ar';

  static QFlowL10n of(BuildContext context) {
    final QFlowL10nScope? scope = context
        .dependOnInheritedWidgetOfExactType<QFlowL10nScope>();
    return scope?.l10n ?? const QFlowL10n('id');
  }

  /// Helper ringkas memilih teks sesuai bahasa aktif (`id`, `en`, atau `ar`).
  String t(String id, String en, [String? ar]) {
    if (isArabic) return ar ?? en;
    if (isEnglish) return en;
    return id;
  }

  // ─── Navigasi Utama & Header ─────────────────────────────────────────
  String get navHome => t('Home', 'Home', 'الرئيسية');
  String get navQuran => t('Quran', 'Quran', 'القرآن');
  String get navPractice => t('Latihan', 'Practice', 'التدريب');
  String get navVocabulary => t('Kosakata', 'Vocabulary', 'المفردات');
  String get navReview => t('Review', 'Review', 'المراجعة');
  String get navStats => t('Statistik', 'Statistics', 'الإحصائيات');
  String get navSettings => t('Setelan', 'Settings', 'الإعدادات');

  String get titleHome => t('Home', 'Home', 'الرئيسية');
  String get titleQuran => t('Baca Quran', 'Read Quran', 'قراءة القرآن');
  String get titlePractice =>
      t('Ruang Latihan', 'Practice Hub', 'ساحة التدريب');
  String get titleVocabulary =>
      t('Leksikon Quran', 'Quran Lexicon', 'معجم القرآن');
  String get titleReview => t('FSRS Review', 'FSRS Review', 'مراجعة FSRS');
  String get titleStats => t('Statistik', 'Statistics', 'الإحصائيات');
  String get titleSettings => t('Setelan', 'Settings', 'الإعدادات');

  String get comfortEyesTooltip => t(
    'Mode Nyaman Mata — perbesar teks Arab',
    'Eye Comfort Mode — enlarge Arabic text',
    'وضع راحة العين — تكبير الخط العربي',
  );
  String get shrinkArabicTooltip =>
      t('Perkecil teks Arab', 'Decrease Arabic text size', 'تصغير الخط العربي');

  // ─── Home ────────────────────────────────────────────────────────────
  String get lastReadBadge =>
      t('● Terakhir Dibaca', '● Last Read', '● آخر قراءة');
  String istiqamahBadge(int days) => days == 0
      ? t(
          'Istiqamah · mulai hari ini',
          'Streak · start today',
          'المواظبة · ابدأ اليوم',
        )
      : t(
          'Istiqamah · $days hari',
          'Streak · $days days',
          'المواظبة · $days يوم',
        );
  String qariHeroSummary(String qariName) => t(
    'Qari: $qariName · Pewarnaan Tajwid presisi per huruf pemicu.',
    'Qari: $qariName · Precision trigger-letter Tajwid coloring.',
    'القارئ: $qariName · تلوين دقيق لأحكام التجويد.',
  );
  String get continueMushaf => t(
    'Lanjutkan Baca Mushaf',
    'Continue Reading Mushaf',
    'متابعة قراءة المصحف',
  );
  String get metricMemorized => t('Ayat Hafal', 'Memorized', 'آيات محفوظة');
  String get metricFsrsQueue => t('Antrean FSRS', 'FSRS Queue', 'قائمة FSRS');
  String get metricTajwidLaws =>
      t('Hukum Tajwid', 'Tajwid Laws', 'أحكام التجويد');
  String get mainSpaces => t('RUANG UTAMA', 'MAIN SPACES', 'المساحات الرئيسية');
  String get navRowQuranTitle =>
      t('Baca Quran Full Surah', 'Read Full Surah Quran', 'قراءة سورة كاملة');
  String get navRowQuranDesc => t(
    'Mushaf Mengalir atau Fokus Ayat dengan sorotan huruf Tajwid & audio Qari.',
    'Flowing Mushaf or Ayah Focus with Tajwid letter highlights & Qari audio.',
    'مصحف متدفق أو وضع التركيز مع إبراز أحكام التجويد وصوت القارئ.',
  );
  String get navRowStudyTitle => t(
    'Latihan Hafalan & Mode Tes Tajwid',
    'Memorization & Tajwid Test Mode',
    'تدريب الحفظ واختبار التجويد',
  );
  String get navRowStudyDesc => t(
    'Masking ayat interaktif & uji identifikasi hukum tanpa bocoran warna.',
    'Interactive ayah masking & leak-free Tajwid law identification.',
    'إخفاء تفاعلي للآيات واختبار أحكام التجويد دون تلميح لوني.',
  );
  String get navRowVocabTitle => t(
    'Kosakata & Konteks Ayat',
    'Vocabulary & Ayah Context',
    'المفردات وسياق الآيات',
  );
  String get navRowVocabDesc => t(
    'Pahami akar kata Al-Quran beserta potongan ayat aslinya.',
    'Understand Quranic word roots alongside their original verses.',
    'تعرّف على جذور كلمات القرآن مع سياقها الأصلي في الآيات.',
  );
  String get createNewDeck =>
      t('Create New Deck', 'Create New Deck', 'إنشاء رزمة جديدة');

  // ─── Mushaf (Baca Quran) ─────────────────────────────────────────────
  String get mushafKicker => t('BACA QURAN', 'READ QURAN', 'قراءة القرآن');
  String get mushafHeading =>
      t('Mushaf Bertajwid', 'Tajwid Mushaf', 'مصحف التجويد');
  String get modeFlow => t('Lembaran', 'Page', 'صفحة');
  String get modeFocus => t('Fokus', 'Focus', 'تركيز');
  String get toggleTranslation => t('Terjemah', 'Translation', 'الترجمة');
  String get toggleZen => t('Zen', 'Zen', 'تركيز كامل');
  String get exitZen =>
      t('Keluar Mode Zen', 'Exit Zen Mode', 'إنهاء وضع التركيز');
  String get quickJump => t('Lompat', 'Jump', 'انتقال');
  String reviewJumpLabel(int count) =>
      t('Ulang ($count)', 'Review ($count)', 'مراجعة ($count)');
  String get prevAyah => t('‹ Sebelumnya', '‹ Previous', '‹ السابقة');
  String get nextAyah => t('Berikutnya ›', 'Next ›', 'التالية ›');
  String get stopAudio => t('Henti', 'Stop', 'إيقاف');
  String get playQari => t('▶ Putar Qari', '▶ Play Qari', '▶ تشغيل القارئ');
  String get pauseAudio =>
      t('❚❚ Jeda Audio', '❚❚ Pause Audio', '❚❚ إيقاف مؤقت');
  String get quickJumpHint => t(
    'Cari surah atau ketik 67:3...',
    'Search surah or type 67:3...',
    'ابحث عن سورة أو اكتب 67:3...',
  );
  String get verseActionsTooltip =>
      t('Aksi ayat', 'Verse actions', 'خيارات الآية');
  String get verseActionPlay => t('Putar Ayat', 'Play Verse', 'تشغيل الآية');
  String get verseActionCopyArabic =>
      t('Salin Ayat', 'Copy Verse', 'نسخ الآية');
  String get verseActionCopyTranslation =>
      t('Salin Terjemahan', 'Copy Translation', 'نسخ الترجمة');
  String get verseActionShare =>
      t('Bagikan Ayat', 'Share Verse', 'مشاركة الآية');
  String get copiedArabicMsg => t(
    'Ayat Arab disalin ke clipboard.',
    'Arabic verse copied to clipboard.',
    'تم نسخ النص العربي إلى الحافظة.',
  );
  String get copiedTranslationMsg => t(
    'Terjemahan disalin ke clipboard.',
    'Translation copied to clipboard.',
    'تم نسخ الترجمة إلى الحافظة.',
  );
  String get sharedVerseMsg => t(
    'Teks ayat siap dibagikan (disalin ke clipboard).',
    'Verse ready to share (copied to clipboard).',
    'نص الآية جاهز للمشاركة (تم النسخ إلى الحافظة).',
  );
  String get mushafLegendDisabled => t(
    'Pewarnaan Tajwid dinonaktifkan (atur di Setelan).',
    'Tajwid coloring is disabled (configure in Settings).',
    'تلوين التجويد متوقف (اضبطه من الإعدادات).',
  );
  String spotlightStatus(String lawLabel, int matchCount, int total) {
    if (matchCount > 0) {
      return t(
        'Mode Sorot: $lawLabel ($matchCount/$total ayat)',
        'Spotlight: $lawLabel ($matchCount/$total verses)',
        'وضع التمييز: $lawLabel ($matchCount/$total آية)',
      );
    }
    return t(
      'Mode Sorot: $lawLabel (tidak ada di surah ini)',
      'Spotlight: $lawLabel (none in this surah)',
      'وضع التمييز: $lawLabel (غير موجود في هذه السورة)',
    );
  }

  String get spotlightReset => t('Tampilkan Semua', 'Show All', 'عرض الكل');
  String get retryLabel => t('Coba lagi', 'Try again', 'إعادة المحاولة');
  String get audioUnavailableFallback => t(
    'Audio Qari belum tersedia.',
    'Qari audio is not available yet.',
    'تلاوة القارئ غير متاحة حاليًا.',
  );
  String get surahUnavailable => t(
    'Surah belum tersedia pada korpus.',
    'Surah is not available in the corpus.',
    'السورة غير متاحة في المصحف.',
  );
  String get verseUnavailable =>
      t('Ayat belum tersedia.', 'Verse is not available.', 'الآية غير متاحة.');
  String get surahNotFound => t(
    'Surah tidak ditemukan.',
    'Surah not found.',
    'لم يتم العثور على السورة.',
  );
  String jumpToSurahAyah(int surah, int ayah) => t(
    'Lompat ke Surah $surah : Ayat $ayah',
    'Jump to Surah $surah : Ayah $ayah',
    'الانتقال إلى السورة $surah : الآية $ayah',
  );

  // ─── Kosakata, Latihan & Review ──────────────────────────────────────
  String get studyHubEyebrow =>
      t('RUANG BELAJAR UTAMA', 'MAIN PRACTICE HUB', 'مساحة التعلم الرئيسية');
  String get studyHubHeading => t(
    'Mau latihan apa sekarang?',
    'What would you like to practice?',
    'ماذا تريد أن تتدرب عليه الآن؟',
  );
  String get studyHubSubtitle => t(
    'Pilih kategori. Semua progres tersimpan offline.',
    'Choose a category. All progress is saved offline.',
    'اختر فئة. يُحفظ كل تقدمك دون اتصال بالإنترنت.',
  );
  String get vocabHeader =>
      t('KOSAKATA QURAN', 'QURAN VOCABULARY', 'مفردات القرآن');
  String get generalSearchEyebrow =>
      t('GENERAL · PENCARIAN', 'GENERAL · SEARCH', 'عام · البحث');
  String get generalSearchTitle => t(
    'Cari Kata Kunci Al-Qur’an',
    'Search Quran Keywords',
    'البحث في آيات القرآن',
  );
  String get generalSearchHint => t(
    'Cari kata kunci (mis. Allah, Surga, Heaven, جنة)…',
    'Search keywords (e.g. Allah, Heaven, Surga, جنة)…',
    'ابحث بكلمة (مثل: الله، جنة، Heaven، Surga)…',
  );
  String get generalSearchSampleWarning => t(
    'Korpus penuh belum termuat; pencarian memakai sampel Juz 1 dan Juz 30.',
    'Full corpus not loaded; searching Juz 1 and Juz 30 sample.',
    'لم يُحمَّل المصحف الكامل؛ البحث يعتمد على عينة الجزء 1 و30.',
  );

  /// Info singkat tanda waqaf (pengayaan mikro hemat memori).
  String? waqfDescription(String symbol) {
    switch (symbol) {
      case 'ۖ':
        return t(
          'ۖ Al-Waslu Aula (lebih utama lanjut, boleh berhenti)',
          'ۖ Al-Waslu Aula (continuing is preferred, pause allowed)',
          'ۖ الوصل أولى مع جواز الوقف',
        );
      case 'ۗ':
        return t(
          'ۗ Al-Waqfu Aula (lebih utama berhenti)',
          'ۗ Al-Waqfu Aula (pausing is preferred)',
          'ۗ الوقف أولى مع جواز الوصل',
        );
      case 'ۘ':
        return t(
          'ۘ Waqaf Lazim (harus berhenti)',
          'ۘ Waqaf Lazim (mandatory pause)',
          'ۘ وقف لازم',
        );
      case 'ۙ':
        return t(
          'ۙ Laa Waqfa (sebaiknya tidak berhenti)',
          'ۙ Laa Waqfa (do not pause here)',
          'ۙ لا وقف (يُفضّل عدم الوقف)',
        );
      case 'ۚ':
        return t(
          'ۚ Waqaf Jaiz (boleh berhenti atau lanjut)',
          'ۚ Waqaf Jaiz (pause or continue equally)',
          'ۚ وقف جائز',
        );
      case 'ۛ':
        return t(
          'ۛ Mu’anaqah (berhenti di salah satu titik tiga)',
          'ۛ Mu’anaqah (pause at one of the two pairs)',
          'ۛ وقف المعانقة (الوقف على أحد الموضعين)',
        );
      default:
        return null;
    }
  }

  String get reviewQueueTitle =>
      t('Antrean Review', 'Review Queue', 'قائمة المراجعة');
  String get reviewQueueEmpty => t(
    'Tidak ada kartu jatuh tempo. Antrean bersih.',
    'No cards due. Queue is clear.',
    'لا توجد بطاقات مستحقة الآن. القائمة فارغة.',
  );
  String reviewQueueDue(int count) => t(
    '$count kartu jatuh tempo siap diulang.',
    '$count due cards ready to review.',
    'لديك $count بطاقة مستحقة جاهزة للمراجعة.',
  );
  String dueBadge(int count) =>
      t('$count jatuh tempo', '$count due', '$count مستحقة');

  // ─── Statistik ───────────────────────────────────────────────────────
  List<String> get statsTabs => <String>[
    t('Overview', 'Overview', 'نظرة عامة'),
    t('Study', 'Study', 'الدراسة'),
    t('Retention', 'Retention', 'الاستبقاء'),
    t('Ease Factor', 'Ease Factor', 'معامل السهولة'),
    t('Streak', 'Streak', 'السلسلة'),
  ];
  String get statsErrorMessage => t(
    'Failed to load statistics. Please try again.',
    'Failed to load statistics. Please try again.',
    'تعذّر تحميل الإحصائيات. يرجى المحاولة مرة أخرى.',
  );
  String get statsEmptyMessage => t(
    'No review data yet. Start studying to see your progress.',
    'No review data yet. Start studying to see your progress.',
    'لا توجد بيانات مراجعة بعد. ابدأ الدراسة لمتابعة تقدمك.',
  );
  String get statsTryAgain => t('Try again', 'Try again', 'إعادة المحاولة');
  String get statsRetentionTitle => t(
    'Retention Rate (30 days)',
    'Retention Rate (30 days)',
    'معدل الاستبقاء (30 يومًا)',
  );
  String get statsForecastTitle =>
      t('Due Cards Forecast', 'Due Cards Forecast', 'توقعات البطاقات المستحقة');
  String get statsCurrentStreak =>
      t('Current Streak', 'Current Streak', 'السلسلة الحالية');
  String get statsLongestStreak =>
      t('Longest Streak', 'Longest Streak', 'أطول سلسلة');
  String get statsDailyRetentionTitle => t(
    'Daily Retention (last 30 days)',
    'Daily Retention (last 30 days)',
    'الاستبقاء اليومي (آخر 30 يومًا)',
  );
  String get statsDailyRetentionDesc => t(
    'Persentase ulasan dengan skor >= 3 per hari.',
    'Percentage of reviews with score >= 3 per day.',
    'نسبة المراجعات بدرجة 3 فأكثر يوميًا.',
  );
  String get statsEaseDistTitle => t(
    'Ease Factor Distribution',
    'Ease Factor Distribution',
    'توزيع معامل السهولة',
  );
  String get statsEaseDistDesc => t(
    'Skor ulasan dikelompokkan ke mudah / normal / sulit.',
    'Review scores bucketed into easy / normal / hard.',
    'توزيع درجات المراجعة إلى سهل / متوسط / صعب.',
  );
  String get statsStudyRetentionTitle => t(
    'Retensi Sesi Study',
    'Study Session Retention',
    'استبقاء جلسات الدراسة',
  );
  String get statsStudyEmpty => t(
    'Belum ada sesi Study. Mulai dari tab Latihan untuk melihat sebaran evaluasi 3 tingkat.',
    'No study sessions yet. Start from Practice to see your 3-level evaluation breakdown.',
    'لا توجد جلسات دراسة بعد. ابدأ من التدريب لعرض توزيع التقييم.',
  );

  // ─── Setelan ─────────────────────────────────────────────────────────
  String get settingsAppearanceHeader =>
      t('APPEARANCE', 'APPEARANCE', 'المظهر');
  String get settingsLanguageTitle => t('Language', 'Language', 'اللغة');
  String get settingsThemeTitle => t('Theme', 'Theme', 'السمة');
  String get settingsStudyHeader =>
      t('STUDY SETTINGS', 'STUDY SETTINGS', 'إعدادات الدراسة');
  String get settingsFsrsTitle =>
      t('FSRS Settings', 'FSRS Settings', 'إعدادات FSRS');
  String get settingsAudioHeader =>
      t('AUDIO SETTINGS', 'AUDIO SETTINGS', 'إعدادات الصوت');
  String get settingsAudioTitle =>
      t('Audio Settings', 'Audio Settings', 'إعدادات الصوت');
  String get settingsStudyDisplayHeader =>
      t('STUDY DISPLAY', 'STUDY DISPLAY', 'عرض الدراسة');
  String get settingsShowTranslationShort =>
      t('Show Translation', 'Show Translation', 'إظهار الترجمة');
  String get settingsShowLabel => t('Tampil', 'Show', 'إظهار');
  String get settingsHideLabel => t('Sembunyi', 'Hide', 'إخفاء');
  String get settingsShowTranslationHint => t(
    'Matikan untuk fokus membaca teks Arab saja.',
    'Turn off to focus on Arabic text only.',
    'أوقفه للتركيز على قراءة النص العربي فقط.',
  );
  String get settingsArabicFontSize =>
      t('Arabic font size', 'Arabic font size', 'حجم الخط العربي');
  String get settingsTranslationFontSize =>
      t('Translation font size', 'Translation font size', 'حجم خط الترجمة');
  String get settingsModel6Header => t(
    'BACA QURAN · MODEL 6',
    'READ QURAN · MODEL 6',
    'قراءة القرآن · النموذج 6',
  );
  String get settingsDeviceInfoHeader =>
      t('DEVICE INFO', 'DEVICE INFO', 'معلومات الجهاز');
  String get settingsDeviceTierTitle =>
      t('Device Tier', 'Device Tier', 'فئة الجهاز');
  String get settingsActionsHeader => t('ACTIONS', 'ACTIONS', 'الإجراءات');
  String get settingsExportDeck =>
      t('Export Deck', 'Export Deck', 'تصدير الرزمة');
  String get settingsImportDeck =>
      t('Import Deck', 'Import Deck', 'استيراد الرزمة');
  String get settingsStatsTitle => t('Statistik', 'Statistics', 'الإحصائيات');
  String get settingsStatsSubtitle => t(
    'Retensi, ease factor, streak, dan ringkasan sesi',
    'Retention, ease factor, streak, and session summary',
    'الاستبقاء، معامل السهولة، السلسلة، وملخص الجلسات',
  );
  String get settingsAboutTitle =>
      t('About Q-Flow', 'About Q-Flow', 'حول Q-Flow');
  String get settingsBackupTitle =>
      t('Backup & Restore', 'Backup & Restore', 'النسخ الاحتياطي والاستعادة');
  String get settingsBackupSubtitle => t(
    'Progres, deck, dan riwayat dalam satu JSON',
    'Progress, decks, and history in one JSON file',
    'التقدم والرزم والسجل في ملف JSON واحد',
  );
  String get qariSectionTitle =>
      t('Pemilih Qari Utama', 'Primary Qari', 'اختيار القارئ الرئيسي');
  String get qariSectionDesc => t(
    'Bacaan murottal yang dipakai pemutar audio di halaman Quran.',
    'Recitation voice used by the audio player on the Quran page.',
    'صوت القارئ المستخدم في مشغّل التلاوة بصفحة القرآن.',
  );
  String get showTranslationTitle =>
      t('Tampilkan Terjemahan', 'Show Translation', 'عرض الترجمة');
  String get showTranslationDesc => t(
    'Sertakan arti bahasa Indonesia di bawah ayat.',
    'Display verse translation below the Arabic text.',
    'عرض ترجمة المعاني أسفل النص العربي للآية.',
  );
  String get tajwidLawsTitle => t(
    'Pengaturan 10 Hukum Tajwid',
    '10 Tajwid Laws Settings',
    'إعدادات أحكام التجويد العشرة',
  );
  String lawsActiveBadge(int active) =>
      t('$active / 10 Aktif', '$active / 10 Active', '$active / 10 مفعّل');
  String get masterTajwidTitle => t(
    'Aktifkan Pewarnaan Tajwid',
    'Enable Tajwid Coloring',
    'تفعيل تلوين التجويد',
  );
  String get masterTajwidDesc => t(
    'Sakelar utama seluruh 10 hukum di Mushaf & Latihan.',
    'Master switch for all 10 laws in Mushaf & Practice.',
    'المفتاح الرئيسي لجميع أحكام التجويد في المصحف والتدريب.',
  );
  String get enableAllLaws =>
      t('✓ Nyalakan Semua (10)', '✓ Enable All (10)', '✓ تفعيل الكل (10)');
  String get disableAllLaws =>
      t('✕ Matikan Semua', '✕ Disable All', '✕ إيقاف الكل');
  String get canvasThemeTitle =>
      t('Suasana Kanvas', 'Canvas Theme', 'سمة المظهر');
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
