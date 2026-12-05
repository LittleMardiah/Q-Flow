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
  String get titleReview =>
      t('Review Hafalan', 'Memory Review', 'مراجعة الحفظ');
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
  String get metricFsrsQueue =>
      t('Jadwal Ulang', 'Review Due', 'جدول المراجعة');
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
      t('Buat Dek Baru', 'Create New Deck', 'إنشاء رزمة جديدة');

  // ─── Home: daftar dek, status kosong & banner ────────────────────────
  String homeDecksHeader(int count) =>
      t('DEK ($count)', 'DECKS ($count)', 'الرزم ($count)');
  String homeTotalDue(int count) =>
      t('$count jatuh tempo', '$count total due', '$count مستحقة');
  String get homeEmptyDecks => t(
    'Belum ada dek. Ketuk "Buat Dek Baru" untuk memulai.',
    'No decks yet. Tap "Create New Deck" to begin.',
    'لا توجد رزم بعد. اضغط "إنشاء رزمة جديدة" للبدء.',
  );
  String homeFrozenBanner(int count, String date) => t(
    '$count kartu dibekukan hingga $date — aktif otomatis saat interval '
        'berakhir.',
    '$count cards frozen until $date — auto-unfrozen when the interval '
        'expires.',
    '$count بطاقة مجمّدة حتى $date — تُفعّل تلقائيًا عند انتهاء الفاصل.',
  );
  String get homeFrozenLater => t('nanti', 'later', 'لاحقًا');
  String homeDeckCards(int count) =>
      t('$count kartu', '$count cards', '$count بطاقة');
  String homeDeckDue(int count) =>
      t('$count jatuh tempo', '$count due', '$count مستحقة');
  String get homeAllCaughtUp =>
      t('Semua tuntas', 'All caught up', 'تم إنجاز الكل');
  String get homeDatabaseUnavailable => t(
    'Database tidak tersedia.',
    'Database is not available.',
    'قاعدة البيانات غير متاحة.',
  );
  String get homeDeckNameLabel => t('Nama dek', 'Deck name', 'اسم الرزمة');
  String get homeCategoryLabel => t('Kategori', 'Category', 'الفئة');
  String get homeCancel => t('Batal', 'Cancel', 'إلغاء');
  String get homeCreate => t('Buat', 'Create', 'إنشاء');
  String get homeCategoryQuran => t('Quran', 'Quran', 'القرآن');
  String get homeCategoryVocabulary => t('Kosakata', 'Vocabulary', 'المفردات');
  String get homeCategoryTajwid => t('Tajwid', 'Tajwid', 'التجويد');
  String get homeCategoryGeneral => t('Umum', 'General', 'عام');

  // ─── Tutorial (first run) ────────────────────────────────────────────
  String get tutorialSkip => t('Lewati', 'Skip', 'تخطّي');
  String get tutorialNext => t('Lanjut', 'Next', 'التالي');
  String get tutorialGetStarted =>
      t('Mulai Sekarang', 'Get Started', 'ابدأ الآن');
  String get tutorialSlide1Title =>
      t('Atur Ruang Belajar', 'Organize Your Study', 'نظّم مساحة دراستك');
  String get tutorialSlide1Body => t(
    'Buat dek untuk apa pun yang ingin dihafal — Quran, kosakata, dan '
        'lainnya. Setiap dek mengelompokkan kartu berdasarkan topik.',
    'Create decks for anything you want to memorize — Quran, vocabulary, '
        'and more. Each deck groups cards by topic.',
    'أنشئ رزمًا لكل ما تريد حفظه — القرآن والمفردات وغيرها. كل رزمة تجمع '
        'البطاقات حسب الموضوع.',
  );
  String get tutorialSlide1Feature =>
      t('Pembuatan dek', 'Deck creation', 'إنشاء الرزم');
  String get tutorialSlide2Title =>
      t('Jadwal Ulang Cerdas', 'Smart Review Scheduling', 'جدولة مراجعة ذكية');
  String get tutorialSlide2Body => t(
    'Q-Flow menjadwalkan ulasan secara adaptif agar setiap sesi tetap '
        'ringan. Penjadwalan masih bersifat heuristik (TD-QF-023), belum '
        'implementasi penuh.',
    'Q-Flow schedules reviews adaptively so each session stays light. '
        'Scheduling is currently heuristic (TD-QF-023), not a full '
        'implementation.',
    'يجدول Q-Flow المراجعات بشكل تكيفي لتبقى كل جلسة خفيفة. الجدولة '
        'حاليًا تقديرية (TD-QF-023) وليست تنفيذًا كاملًا.',
  );
  String get tutorialSlide2Feature => t(
    'Penjadwalan adaptif · heuristik',
    'Adaptive scheduling · heuristic',
    'جدولة تكيفية · تقديرية',
  );
  String get tutorialSlide3Title =>
      t('Audio Murojaah', 'Audio Murojaah', 'صوت المراجعة');
  String get tutorialSlide3Body => t(
    'Dengarkan bacaan Qari dan rekam suara Anda sendiri. Q-Flow '
        'menyelaraskan audio dengan teks secara otomatis.',
    'Listen to Qari recitations and record your own voice. Q-Flow syncs '
        'your audio with the text automatically.',
    'استمع إلى تلاوة القارئ وسجّل صوتك. يزامن Q-Flow الصوت مع النص تلقائيًا.',
  );
  String get tutorialSlide3Feature =>
      t('Pemutaran + perekaman', 'Playback + recording', 'تشغيل + تسجيل');

  // ─── Review Hub ──────────────────────────────────────────────────────
  String get reviewHubEyebrow =>
      t('REVIEW HAFALAN', 'MEMORY REVIEW', 'مراجعة الحفظ');
  String get reviewQueueLoadFailed => t(
    'Antrean review belum dapat dimuat.',
    'The review queue could not be loaded.',
    'تعذّر تحميل قائمة المراجعة.',
  );
  String get reviewQueueTryAgain =>
      t('Coba lagi', 'Try again', 'إعادة المحاولة');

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
    t('Ringkasan', 'Overview', 'نظرة عامة'),
    t('Belajar', 'Study', 'الدراسة'),
    t('Retensi', 'Retention', 'الاستبقاء'),
    t('Faktor Kemudahan', 'Ease Factor', 'معامل السهولة'),
    t('Rentetan', 'Streak', 'السلسلة'),
  ];
  String get statsErrorMessage => t(
    'Gagal memuat statistik. Silakan coba lagi.',
    'Failed to load statistics. Please try again.',
    'تعذّر تحميل الإحصائيات. يرجى المحاولة مرة أخرى.',
  );
  String get statsEmptyMessage => t(
    'Belum ada data ulasan. Mulai belajar untuk melihat progres Anda.',
    'No review data yet. Start studying to see your progress.',
    'لا توجد بيانات مراجعة بعد. ابدأ الدراسة لمتابعة تقدمك.',
  );
  String get statsTryAgain => t('Coba lagi', 'Try again', 'إعادة المحاولة');
  String get statsRetentionTitle => t(
    'Tingkat Retensi (30 hari)',
    'Retention Rate (30 days)',
    'معدل الاستبقاء (30 يومًا)',
  );
  String get statsForecastTitle => t(
    'Perkiraan Kartu Jatuh Tempo',
    'Due Cards Forecast',
    'توقعات البطاقات المستحقة',
  );
  String get statsCurrentStreak =>
      t('Rentetan Saat Ini', 'Current Streak', 'السلسلة الحالية');
  String get statsLongestStreak =>
      t('Rentetan Terpanjang', 'Longest Streak', 'أطول سلسلة');
  String get statsDailyRetentionTitle => t(
    'Retensi Harian (30 hari terakhir)',
    'Daily Retention (last 30 days)',
    'الاستبقاء اليومي (آخر 30 يومًا)',
  );
  String get statsDailyRetentionDesc => t(
    'Persentase ulasan dengan skor >= 3 per hari.',
    'Percentage of reviews with score >= 3 per day.',
    'نسبة المراجعات بدرجة 3 فأكثر يوميًا.',
  );
  String get statsEaseDistTitle => t(
    'Sebaran Faktor Kemudahan',
    'Ease Factor Distribution',
    'توزيع معامل السهولة',
  );
  String get statsEaseDistDesc => t(
    'Skor ulasan dikelompokkan ke mudah / normal / sulit.',
    'Review scores bucketed into easy / normal / hard.',
    'توزيع درجات المراجعة إلى سهل / متوسط / صعب.',
  );
  String get statsStudyRetentionTitle => t(
    'Retensi Sesi Belajar',
    'Study Session Retention',
    'استبقاء جلسات الدراسة',
  );
  String get statsStudyEmpty => t(
    'Belum ada sesi belajar. Mulai dari tab Latihan untuk melihat sebaran evaluasi 3 tingkat.',
    'No study sessions yet. Start from Practice to see your 3-level evaluation breakdown.',
    'لا توجد جلسات دراسة بعد. ابدأ من التدريب لعرض توزيع التقييم.',
  );
  String statsReviewsPassed(int successful, int total) => t(
    '$successful/$total ulasan lulus',
    '$successful/$total reviews passed',
    '$successful/$total مراجعة ناجحة',
  );
  String get statsForecastToday => t('Hari ini', 'Today', 'اليوم');
  String statsForecastDays(int days) =>
      t('$days hari', '$days days', '$days يوم');
  String statsCards(int count) =>
      t('$count kartu', '$count cards', '$count بطاقة');
  String statsStreakUnit(int days) => days == 1
      ? t('hari beruntun', 'day streak', 'يوم متتالٍ')
      : t('hari beruntun', 'days streak', '$days أيام متتالية');
  String statsBestStreak(int days) => t(
    'Terbaik: $days hari',
    'Best: $days day${days == 1 ? '' : 's'}',
    'الأفضل: $days يوم',
  );
  String get statsLongestAllTime => t(
    'Rentetan terpanjang sepanjang waktu',
    'Longest streak all-time',
    'أطول سلسلة على الإطلاق',
  );
  String get statsEaseEasy => t('Mudah', 'Easy', 'سهل');
  String get statsEaseNormal => t('Normal', 'Normal', 'متوسط');
  String get statsEaseHard => t('Sulit', 'Hard', 'صعب');
  String get statsDistributionTitle => t(
    'Sebaran Evaluasi 3 Tingkat',
    '3-Level Evaluation Breakdown',
    'توزيع التقييم ثلاثي المستويات',
  );
  String statsDistributionLabel(int score) {
    switch (score) {
      case 3:
        return t('3 · Sangat Ingat', '3 · Strong recall', '3 · حفظ قوي');
      case 2:
        return t('2 · Cukup Ingat', '2 · Fair recall', '2 · حفظ متوسط');
      default:
        return t('1 · Masih Tidak Ingat', '1 · Not recalled', '1 · لم يُتذكر');
    }
  }

  String statsSessionSummary(int sessions, int days, int weak) => t(
    '$sessions sesi · $days hari aktif · $weak item perlu diulang.',
    '$sessions sessions · $days active days · $weak items to revisit.',
    '$sessions جلسة · $days يوم نشط · $weak عنصر يحتاج مراجعة.',
  );
  String get statsSessionFrequencyTitle => t(
    'Frekuensi Sesi · 7 Hari',
    'Session Frequency · 7 Days',
    'تكرار الجلسات · 7 أيام',
  );
  String statsSessionsShown(int shown, int total) => t(
    'Menampilkan $shown sesi terbaru dari $total sesi. Total dan retensi '
        'tetap dihitung dari seluruh riwayat.',
    'Showing the latest $shown of $total sessions. Totals and retention '
        'still use the full history.',
    'عرض أحدث $shown من $total جلسة. الإجماليات والاستبقاء محسوبان من كل السجل.',
  );
  String statsAllSessions(int total) =>
      t('Semua $total sesi.', 'All $total sessions.', 'جميع الجلسات ($total).');
  String get statsWeakTitle =>
      t('Perlu Diulang', 'Needs Review', 'يحتاج مراجعة');
  String get statsWeakDesc => t(
    'Item dengan evaluasi terakhir “Masih Tidak Ingat”.',
    'Items whose last evaluation was “Not recalled”.',
    'عناصر كان آخر تقييم لها “لم يُتذكر”.',
  );
  String get statsNoWeakItems => t(
    'Tidak ada item yang tertinggal. Pertahankan istiqamah.',
    'Nothing is lagging behind. Keep your consistency.',
    'لا توجد عناصر متأخرة. واظب على الاستمرار.',
  );
  String get statsWeakRetry => t(
    'Evaluasi terakhir perlu diulang',
    'Last evaluation needs a retry',
    'التقييم الأخير يحتاج إعادة',
  );

  // ─── Setelan ─────────────────────────────────────────────────────────
  String get settingsAppearanceHeader =>
      t('APPEARANCE', 'APPEARANCE', 'المظهر');
  String get settingsLanguageTitle => t('Language', 'Language', 'اللغة');
  String get settingsThemeTitle => t('Theme', 'Theme', 'السمة');
  String get settingsStudyHeader =>
      t('STUDY SETTINGS', 'STUDY SETTINGS', 'إعدادات الدراسة');
  String get settingsFsrsTitle =>
      t('Jadwal Ulang', 'Review Schedule', 'جدول المراجعة');
  String get settingsFsrsDialogBody => t(
    'Pengaturan jadwal ulang lanjutan hadir di v1.1. Nilai bawaan sudah '
        'cocok untuk sebagian besar pengguna.',
    'Advanced review schedule settings arrive in v1.1. Defaults are tuned '
        'for most users.',
    'إعدادات جدول المراجعة المتقدمة ستأتي في v1.1. القيم الافتراضية مناسبة '
        'لمعظم المستخدمين.',
  );
  String get settingsCurrentReadonly => t(
    'Pengaturan saat ini (hanya baca)',
    'Current settings (read-only)',
    'الإعدادات الحالية (للقراءة فقط)',
  );
  String get settingsTargetRetention =>
      t('Target Retensi', 'Target Retention', 'الاستبقاء المستهدف');
  String get settingsMaxStability =>
      t('Stabilitas Maksimum', 'Max Stability', 'الاستقرار الأقصى');
  String settingsDays(int days) => t('$days hari', '$days days', '$days يوم');
  String settingsScheduleSubtitle(int retentionPercent, int days) => t(
    '$retentionPercent% retensi · $days hari',
    '$retentionPercent% retention · $days days',
    '$retentionPercent% استبقاء · $days يوم',
  );
  String get settingsOk => t('OK', 'OK', 'حسنًا');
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
