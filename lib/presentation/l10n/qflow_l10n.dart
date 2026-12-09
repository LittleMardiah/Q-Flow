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
  String get quickJumpJuz =>
      t('Lompat Juz', 'Jump to Juz', 'الانتقال إلى الجزء');
  String juzLabel(int juz) => t('Juz $juz', 'Juz $juz', 'الجزء $juz');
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

  String get generalSearchLowerHeader => t(
    'LANJUTKAN KE DECK LAIN',
    'CONTINUE IN ANOTHER DECK',
    'تابع في رزمة أخرى',
  );
  String get generalSearchLinkedDecks => t(
    'Buka deck Tajwid atau Vocabulary dengan kata kunci ini.',
    'Open the Tajwid or Vocabulary deck with this keyword.',
    'افتح رزمة التجويد أو المفردات بهذه الكلمة.',
  );
  String get generalSearchLinkedDecksHint => t(
    'Kata kunci ini juga terhubung ke deck Tajwid/Vocabulary.',
    'This keyword also links to the Tajwid/Vocabulary decks.',
    'هذه الكلمة مرتبطة أيضًا برزم التجويد والمفردات.',
  );
  String get generalSearchPractiseExampleLaw => t(
    'Latih contoh ayat hukum ini',
    'Practise an example verse for this law',
    'تدرّب على آية مثال لهذا الحكم',
  );
  String get generalSearchOpenTajwid =>
      t('Buka Deck Tajwid', 'Open Tajwid Deck', 'افتح رزمة التجويد');
  String get generalSearchOpenVocabulary =>
      t('Buka Deck Vocabulary', 'Open Vocabulary Deck', 'افتح رزمة المفردات');
  String get generalSearchTypeQuery => t(
    'Ketik kata kunci untuk mencari ayat pada korpus lengkap.',
    'Type a keyword to search verses in the full corpus.',
    'اكتب كلمة للبحث عن الآيات في المصحف الكامل.',
  );
  String get generalSearchNoResults => t(
    'Kata kunci tidak ditemukan pada korpus lengkap.',
    'The keyword was not found in the full corpus.',
    'لم تُوجد الكلمة في المصحف الكامل.',
  );
  String get generalSearchOpenVerse =>
      t('Buka Ayat →', 'Open Verse →', 'افتح الآية ←');
  String get generalSearchReadAndReview => t(
    'Baca & jadikan murojaah',
    'Read & turn into review',
    'اقرأ واجعلها مراجعة',
  );
  String get generalSearchMakeDeck => t(
    'Jadikan Bahan Latihan Quran',
    'Turn into Quran practice material',
    'اجعلها مادة تدريب قرآني',
  );
  String get generalSearchPractiseTajwidVerse => t(
    'Latih Tajwid Ayat Ini',
    'Practise Tajwid on This Verse',
    'تدرّب على تجويد هذه الآية',
  );
  String get generalSearchDatabaseUnavailable => t(
    'Database tidak tersedia.',
    'Database is not available.',
    'قاعدة البيانات غير متاحة.',
  );
  String generalSearchDeckAdded(String name) => t(
    '$name ditambahkan ke Deck Quran.',
    '$name added to the Quran Deck.',
    'تمت إضافة $name إلى رزمة القرآن.',
  );
  String get generalSearchOpenDeck =>
      t('Buka Deck', 'Open Deck', 'افتح الرزمة');
  String generalSearchAddDeckFailed(String error) => t(
    'Gagal menambah deck: $error',
    'Failed to add the deck: $error',
    'تعذّرت إضافة الرزمة: $error',
  );
  String generalSearchFailed(String error) => t(
    'Gagal mencari ayat: $error',
    'Failed to search verses: $error',
    'تعذّر البحث في الآيات: $error',
  );
  String get generalSearchPrevPage => t('Hal Prev', 'Prev Page', 'السابق');
  String get generalSearchNextPage => t('Hal Next', 'Next Page', 'التالي');
  String generalSearchPageLabel(int page, int pages, int total) => t(
    'Hal $page / $pages · $total hasil',
    'Page $page / $pages · $total results',
    'الصفحة $page / $pages · $total نتيجة',
  );
  String get generalSearchCorpusNoteFull => t(
    'Pencarian mencakup teks Arab dan terjemahan pada 114 surah / 6.236 '
        'ayat. Hasil dibatasi per halaman agar tetap ringan.',
    'Search covers Arabic text and translations across 114 surahs / 6,236 '
        'verses. Results are paginated to stay light.',
    'يشمل البحث النص العربي والترجمات في 114 سورة / 6236 آية. النتائج مقسّمة '
        'إلى صفحات لتبقى خفيفة.',
  );
  String get generalSearchCorpusNoteSample => t(
    'Pencarian memakai korpus sampel karena aset korpus penuh belum dapat '
        'dimuat.',
    'Search uses the sample corpus because the full corpus asset cannot be '
        'loaded yet.',
    'يستخدم البحث عينة المصحف لأن ملف المصحف الكامل لا يمكن تحميله بعد.',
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

  // ─── Smooth Center Scroll (Putaran 86) ───────────────────────────────
  String get smoothCenterScrollTitle => t(
    'Gulir Halus ke Ayat Aktif',
    'Smooth Center Scroll',
    'تمرير سلس إلى الآية النشطة',
  );
  String get smoothCenterScrollDesc => t(
    'Ayat aktif bergeser halus ke tengah layar. Matikan untuk lompat '
        'langsung yang lebih hemat di HP low-range.',
    'The active verse glides smoothly to the center. Turn off for an '
        'instant jump that is lighter on low-range phones.',
    'تنتقل الآية النشطة بسلاسة إلى وسط الشاشة. أوقفه للانتقال الفوري '
        'الذي يوفّر موارد الهواتف المحدودة.',
  );
  String get smoothCenterScrollOn =>
      t('Halus aktif', 'Smooth on', 'التمرير السلس مفعّل');
  String get smoothCenterScrollOff =>
      t('Lompat langsung', 'Instant jump', 'انتقال فوري');

  // ─── Progressive Disclosure Mushaf (Putaran 88) ──────────────────────
  String get hideArabicFontControlsTitle => t(
    'Sembunyikan Kontrol Ukuran Teks Arab',
    'Hide Arabic Text Size Controls',
    'إخفاء أدوات حجم النص العربي',
  );
  String get hideArabicFontControlsDesc => t(
    'Tombol A− / A+ disembunyikan dari bar baca. Ukuran tetap dapat diatur '
        'dari Setelan ini.',
    'The A− / A+ buttons are hidden from the reading bar. Size can still be '
        'adjusted here in Settings.',
    'تُخفى أزرار A− / A+ من شريط القراءة. يمكن ضبط الحجم من الإعدادات هنا.',
  );
  String get hideSecondaryShortcutsTitle => t(
    'Sembunyikan Pintasan Sekunder',
    'Hide Secondary Shortcuts',
    'إخفاء الاختصارات الثانوية',
  );
  String get hideSecondaryShortcutsDesc => t(
    'Menyembunyikan tombol Bookmark cepat dan pil Ringkasan Sesi di halaman '
        'Quran agar bar baca lebih lapang.',
    'Hides the quick Bookmark button and Session Summary pill on the Quran '
        'page for a cleaner reading bar.',
    'يخفي زر العلامة السريع وشريحة ملخص الجلسة في صفحة القرآن لشريط قراءة '
        'أكثر اتساعًا.',
  );
  String get calmMushafTitle =>
      t('Mode Tenang Mushaf', 'Calm Mushaf Mode', 'وضع المصحف الهادئ');
  String get calmMushafDesc => t(
    'Preset: sembunyikan kontrol ukuran teks, pintasan sekunder, dan pil '
        'tambahan. Fokus pada ayat dan pemutar.',
    'Preset: hide text-size controls, secondary shortcuts, and extra pills. '
        'Focus on the verse and the player.',
    'إعداد مسبق: أخفِ أدوات حجم النص والاختصارات الثانوية والشرائح الإضافية. '
        'ركّز على الآية والمشغّل.',
  );

  // ─── Unduhan Audio Surah ─────────────────────────────────────────────
  String get audioOfflineHeader =>
      t('AUDIO OFFLINE', 'OFFLINE AUDIO', 'الصوت دون اتصال');
  String get audioOfflineTitle => t(
    'Unduhan Audio per Surah',
    'Surah Audio Downloads',
    'تنزيلات صوت السور',
  );
  String get audioOfflineDesc => t(
    'Surah yang diunduh diputar dari berkas lokal tanpa internet.',
    'Downloaded surahs play from local files without internet.',
    'السور المنزّلة تُشغَّل من ملفات محلية دون إنترنت.',
  );
  String get audioOfflineEmpty => t(
    'Belum ada surah yang diunduh.',
    'No surahs downloaded yet.',
    'لم تُنزَّل أي سورة بعد.',
  );
  String get audioOfflineUnsupported => t(
    'Unduhan berkas tidak tersedia di browser. Pemutaran tetap lewat '
        'streaming.',
    'File downloads are unavailable in the browser. Playback still uses '
        'streaming.',
    'تنزيل الملفات غير متاح في المتصفح. يبقى التشغيل عبر البث.',
  );
  String audioOfflineSummary(int ayahs, String size) =>
      t('$ayahs ayat · $size', '$ayahs verses · $size', '$ayahs آية · $size');
  String get audioOfflineDelete => t('Hapus', 'Delete', 'حذف');
  String get audioOfflineDeleteAll =>
      t('Hapus semua', 'Delete all', 'حذف الكل');
  String get audioOfflineDeleteAllConfirm => t(
    'Hapus seluruh unduhan audio Qari ini?',
    'Delete all audio downloads for this Qari?',
    'هل تريد حذف كل تنزيلات هذا القارئ؟',
  );

  String get downloadSheetTitle => t(
    'Audio surah belum terunduh',
    'Surah audio not downloaded',
    'صوت السورة غير منزّل',
  );
  String downloadSheetBody(String surah, String qari) => t(
    'Unduh $surah dari $qari untuk memutar offline, atau putar online sekali '
        'ini tanpa mengunduh seluruh surah.',
    'Download $surah by $qari for offline playback, or stream it this once '
        'without downloading the whole surah.',
    'نزّل $surah بصوت $qari للتشغيل دون اتصال، أو شغّلها عبر البث هذه المرة '
        'دون تنزيل السورة كاملة.',
  );
  String get downloadSurah =>
      t('Unduh Surah', 'Download Surah', 'تنزيل السورة');
  String get playOnline =>
      t('Putar Online', 'Play Online', 'تشغيل عبر الإنترنت');
  String get downloadCancel => t('Batal', 'Cancel', 'إلغاء');
  String downloadProgressLabel(int done, int total) => t(
    'Mengunduh $done/$total ayat…',
    'Downloading $done/$total verses…',
    'جارٍ تنزيل $done/$total آية…',
  );
  String get downloadCanceled => t(
    'Unduhan dibatalkan. Ayat yang sudah selesai tetap tersimpan.',
    'Download cancelled. Completed verses are kept.',
    'أُلغي التنزيل. الآيات المكتملة محفوظة.',
  );
  String get downloadFailed => t(
    'Unduhan gagal. Periksa koneksi lalu coba lagi.',
    'Download failed. Check your connection and try again.',
    'فشل التنزيل. تحقّق من الاتصال وحاول مجددًا.',
  );
  String get downloadComplete => t(
    'Unduhan selesai. Memutar ayat…',
    'Download complete. Playing the verse…',
    'اكتمل التنزيل. جارٍ تشغيل الآية…',
  );
  String get downloadUnsupported => t(
    'Unduhan tidak tersedia di browser. Gunakan Putar Online.',
    'Downloads are unavailable in the browser. Use Play Online.',
    'التنزيل غير متاح في المتصفح. استخدم التشغيل عبر الإنترنت.',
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

  // ─── Umum ────────────────────────────────────────────────────────────
  String get backTooltip => t('Kembali', 'Back', 'رجوع');
  String get saveAction => t('Simpan', 'Save', 'حفظ');
  String get deleteAction => t('Hapus', 'Delete', 'حذف');
  String get retryAction => t('Coba lagi', 'Try again', 'إعادة المحاولة');

  /// Label jenis sesi belajar (`quran`, `vocabulary`, `tajwid`).
  String studyKindLabel(String kind) {
    switch (kind) {
      case 'vocabulary':
        return t('Vocabulary', 'Vocabulary', 'المفردات');
      case 'tajwid':
        return t('Tajwid', 'Tajwid', 'التجويد');
      default:
        return t('Quran', 'Quran', 'القرآن');
    }
  }

  // ─── Home: hero ringkas, riwayat & dialog dek ────────────────────────
  String get homeHeroStreakStart =>
      t('Mulai istiqamah hari ini', 'Start today', 'ابدأ اليوم');
  String homeHeroActive(int days, int sessions) => t(
    '$days hari aktif · $sessions sesi',
    '$days active days · $sessions sessions',
    '$days يوم نشط · $sessions جلسة',
  );
  String get homeHeroTitle => t(
    'Lanjutkan hafalan & murojaah dengan tenang.',
    'Continue memorizing & reviewing calmly.',
    'واصل الحفظ والمراجعة بهدوء.',
  );
  String get homeHeroDeckActive =>
      t('Deck aktif', 'Active decks', 'الرزم النشطة');
  String get homeHeroCardsDue => t('Kartu due', 'Cards due', 'بطاقات مستحقة');
  String get homeHeroSessionsDone =>
      t('Sesi selesai', 'Sessions done', 'جلسات مكتملة');
  String homeDeckCreated(String name) => t(
    'Deck "$name" dibuat.',
    'Deck "$name" created.',
    'تم إنشاء رزمة "$name".',
  );
  String homeDeckCreateFailed(String error) => t(
    'Gagal membuat deck: $error',
    'Failed to create deck: $error',
    'تعذّر إنشاء الرزمة: $error',
  );
  String get homeDeckNameTooShort => t(
    'Nama deck minimal 2 karakter.',
    'Deck name must be at least 2 characters.',
    'يجب أن يكون اسم الرزمة حرفين على الأقل.',
  );
  String get homeDeckNameTooLong => t(
    'Nama deck maksimal 80 karakter.',
    'Deck name must be at most 80 characters.',
    'يجب ألا يتجاوز اسم الرزمة 80 حرفًا.',
  );
  String homeStudyDecks(int count) => t(
    '$count deck murojaah dari pencarian',
    '$count review decks from search',
    '$count رزمة مراجعة من البحث',
  );
  String get homeStudyDecksSubtitle => t(
    'Buka Deck Quran untuk melatih ayat pilihan.',
    'Open the Quran Deck to practise the chosen verses.',
    'افتح رزمة القرآن لتدريب الآيات المختارة.',
  );
  String get homeRecentHeader =>
      t('RIWAYAT TERAKHIR', 'RECENT HISTORY', 'السجل الأخير');
  String get homeSeeAll => t('Lihat semua', 'See all', 'عرض الكل');
  String get homeHistoryTitle =>
      t('Riwayat Belajar', 'Study History', 'سجل الدراسة');
  String get homeHistorySubtitle => t(
    'Ketuk sesi untuk kembali ke ayat atau kata yang sama.',
    'Tap a session to return to the same verse or word.',
    'اضغط على جلسة للعودة إلى الآية أو الكلمة نفسها.',
  );
  String get homeHistoryAll => t('Semua', 'All', 'الكل');
  String get homeHistoryEmpty => t(
    'Belum ada riwayat belajar.',
    'No study history yet.',
    'لا يوجد سجل دراسة بعد.',
  );
  String homeHistoryEmptyKind(String kind) => t(
    'Belum ada sesi $kind.',
    'No $kind sessions yet.',
    'لا توجد جلسات $kind بعد.',
  );
  String homeHistoryLoadFailed(String error) => t(
    'Gagal memuat riwayat: $error',
    'Failed to load history: $error',
    'تعذّر تحميل السجل: $error',
  );
  String get homeHistoryLoadMore =>
      t('Muat sesi berikutnya', 'Load more sessions', 'تحميل جلسات أخرى');
  String get homeToday => t('Hari ini', 'Today', 'اليوم');
  String get homeYesterday => t('Kemarin', 'Yesterday', 'أمس');
  String get homeLoadFailed => t(
    'Data Home belum dapat dimuat. Data lokal tetap aman di perangkat.',
    'Home data could not be loaded. Your local data is still safe on this '
        'device.',
    'تعذّر تحميل بيانات الرئيسية. بياناتك المحلية آمنة على هذا الجهاز.',
  );

  /// Singkatan bulan untuk riwayat sesi.
  String monthShort(int month) {
    const List<String> id = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    const List<String> en = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    const List<String> ar = <String>[
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر',
    ];
    if (month < 1 || month > 12) return '';
    if (isArabic) return ar[month - 1];
    if (isEnglish) return en[month - 1];
    return id[month - 1];
  }

  // ─── Study hub ───────────────────────────────────────────────────────
  String studyHeroActive(int days, int sessions) => t(
    '$days hari aktif · $sessions sesi',
    '$days active days · $sessions sessions',
    '$days يوم نشط · $sessions جلسة',
  );
  String get studyHeroStartTitle => t(
    'Mulai satu ayat hari ini.',
    'Start with one verse today.',
    'ابدأ بآية واحدة اليوم.',
  );
  String studyHeroRetention(int percent) => t(
    'Retensi semua sesi $percent%',
    'All-session retention $percent%',
    'استبقاء جميع الجلسات $percent%',
  );
  String get studyHeroStartBody => t(
    'Pilih deck di bawah; hasil evaluasi 1–3 akan muncul di Statistik.',
    'Pick a deck below; 1–3 evaluations appear in Statistics.',
    'اختر رزمة أدناه؛ ستظهر تقييمات 1–3 في الإحصائيات.',
  );
  String studyHeroContinueBody(int items) => t(
    '$items item perlu diulang. Lanjutkan dengan tenang.',
    '$items items need review. Continue calmly.',
    '$items عنصر يحتاج مراجعة. واصل بهدوء.',
  );
  String studyFocusTajwid(String law, int count) => t(
    'Fokus Tajwid: $law ($count)',
    'Tajwid focus: $law ($count)',
    'تركيز التجويد: $law ($count)',
  );
  String studyFocusRoot(String root, int count) => t(
    'Fokus Akar: $root ($count)',
    'Root focus: $root ($count)',
    'تركيز الجذر: $root ($count)',
  );
  String studyResume(String title) =>
      t('Lanjutkan $title', 'Resume $title', 'متابعة $title');
  String get deckQuranTitle => t('Deck Quran', 'Quran Deck', 'رزمة القرآن');
  String get deckQuranDesc => t(
    '30 Juz → Surah → rentang ayat, murottal Qari per ayat, warna Tajwid, '
        'dan 3 tingkat ingatan.',
    '30 Juz → Surah → verse range, per-verse Qari recitation, Tajwid colours, '
        'and 3-level recall.',
    '30 جزءًا ← سورة ← نطاق الآيات، تلاوة القارئ لكل آية، ألوان التجويد، '
        'وثلاثة مستويات للحفظ.',
  );
  String get deckQuranCount => t(
    '114 surah · 6.236 ayat',
    '114 surahs · 6,236 verses',
    '114 سورة · 6236 آية',
  );
  String get deckVocabTitle => t('Vocabulary', 'Vocabulary', 'المفردات');
  String get deckVocabDesc => t(
    'Kosakata Arab per topik dengan filter langsung dan contoh kalimat.',
    'Arabic vocabulary by topic with instant filters and example sentences.',
    'مفردات عربية حسب الموضوع مع تصفية فورية وأمثلة جمل.',
  );
  String deckVocabCount(int count) =>
      t('$count kata', '$count words', '$count كلمة');
  String get deckTajwidTitle => t('Tajwid', 'Tajwid', 'التجويد');
  String get deckTajwidDesc => t(
    'Jalur pilih ayat atau pilih hukum, mode belajar/tes, audio Qari, dan '
        'rekam uji. Anotasi bertahap pada ayat terpilih.',
    'Choose a verse or a law, study/test mode, Qari audio, and recorded '
        'practice. Annotations grow gradually on the selected verse.',
    'مسار اختيار الآية أو الحكم، وضع الدراسة/الاختبار، صوت القارئ، والتسجيل. '
        'الملاحظات تُضاف تدريجيًا على الآية المختارة.',
  );
  String deckTajwidCount(int examples, int laws) => t(
    '$examples contoh · $laws hukum',
    '$examples examples · $laws laws',
    '$examples مثالًا · $laws حكمًا',
  );
  String get deckGeneralTitle =>
      t('General · Pencarian', 'General · Search', 'عام · البحث');
  String get deckGeneralDesc => t(
    'Cari kata Indonesia/Arab, buka ayat, lalu jadikan bahan murojaah di '
        'Deck Quran.',
    'Search Indonesian/Arabic words, open a verse, then turn it into review '
        'material in the Quran Deck.',
    'ابحث عن كلمات إندونيسية/عربية، افتح الآية، ثم اجعلها مادة مراجعة في '
        'رزمة القرآن.',
  );
  String deckGeneralCount(int decks) =>
      t('$decks deck murojaah', '$decks review decks', '$decks رزمة مراجعة');
  String get studyNeedsReviewHeader =>
      t('PERLU DIULANG', 'NEEDS REVIEW', 'يحتاج مراجعة');
  String get studyWeakLastNotRecalled => t(
    'Evaluasi terakhir: Masih Tidak Ingat',
    'Last evaluation: Not recalled',
    'التقييم الأخير: لم يُتذكر',
  );
  String studyWeakVerse(String surah, int ayah) => t(
    '$surah : $ayah · perlu diulang',
    '$surah : $ayah · needs review',
    '$surah : $ayah · يحتاج مراجعة',
  );
  String studyLoadFailed(String error) => t(
    'Gagal memuat progres: $error',
    'Failed to load progress: $error',
    'تعذّر تحميل التقدم: $error',
  );

  // ─── Review hub ──────────────────────────────────────────────────────
  String get reviewHubEmptyTitle => t(
    'Belum ada deck untuk direview.',
    'No decks to review yet.',
    'لا توجد رزم للمراجعة بعد.',
  );
  String get reviewHubEmptyBody => t(
    'Buat deck dari Home atau impor backup JSON.',
    'Create a deck from Home or import a JSON backup.',
    'أنشئ رزمة من الرئيسية أو استورد نسخة JSON.',
  );
  String reviewHubDeckMeta(String category, int cards) => t(
    '${category.toUpperCase()} · $cards kartu',
    '${category.toUpperCase()} · $cards cards',
    '${category.toUpperCase()} · $cards بطاقة',
  );

  // ─── Deck Quran: Setup & Sesi Hafalan ────────────────────────────────
  String get quranEyebrow => t('DECK QURAN', 'QURAN DECK', 'رزمة القرآن');
  String get quranSetupTitle => t(
    'Setup & Sesi Hafalan',
    'Setup & Memorization Session',
    'الإعداد وجلسة الحفظ',
  );
  String get quranPreparingCorpus => t(
    'Menyiapkan korpus 114 surah…',
    'Preparing the 114-surah corpus…',
    'جارٍ تحضير المصحف (114 سورة)…',
  );
  String quranSampleCorpusWarning(String warning) => t(
    'Korpus penuh belum termuat; memakai sampel. $warning',
    'Full corpus not loaded; using a sample. $warning',
    'لم يُحمَّل المصحف الكامل؛ يجري استخدام عينة. $warning',
  );
  String get quranDeckNameLabel =>
      t('Nama Deck Hafalan', 'Memorization Deck Name', 'اسم رزمة الحفظ');
  String get quranDeckNameHint => t(
    'Murojaah Al-Fatihah & Juz 1',
    'Al-Fatihah & Juz 1 review',
    'مراجعة الفاتحة والجزء الأول',
  );
  String get quranSelectJuz => t('Pilih Juz', 'Select Juz', 'اختر الجزء');
  String quranJuzChip(int juz) => t('Juz $juz', 'Juz $juz', 'الجزء $juz');
  String get quranSelectSurah =>
      t('Pilih Surah', 'Select Surah', 'اختر السورة');
  String get quranNoVersesForSelection => t(
    'Tidak ada ayat untuk pilihan ini.',
    'No verses for this selection.',
    'لا توجد آيات لهذا الاختيار.',
  );
  String get quranVerseRange => t('Rentang Ayat', 'Verse Range', 'نطاق الآيات');
  String get quranFromLabel => t('Dari', 'From', 'من');
  String get quranToLabel => t('Sampai', 'To', 'إلى');
  String get quranRangeSeparator => t('s.d.', 'to', 'إلى');
  String quranAyahOption(int ayah) =>
      t('Ayat $ayah', 'Verse $ayah', 'الآية $ayah');
  String get quranDisplayOrder =>
      t('Urutan Tampil', 'Display Order', 'ترتيب العرض');
  String get quranOrderSequential =>
      t('Urut Ayat', 'Verse Order', 'ترتيب الآيات');
  String get quranOrderRandom => t('Acak', 'Shuffle', 'عشوائي');
  String get quranRecallToggleTitle =>
      t('Mode Hafalan', 'Recall Mode', 'وضع الحفظ');
  String get quranRecallToggleDesc => t(
    'Sembunyikan teks Arab saat sesi dimulai. Ketuk panel ayat untuk '
        'mengintip jawabannya.',
    'Hide the Arabic text when the session starts. Tap the verse panel to peek '
        'at the answer.',
    'أخفِ النص العربي عند بدء الجلسة. اضغط على لوحة الآية لإظهار الجواب.',
  );
  String get quranActiveRecallTitle =>
      t('Latihan Hafalan Aktif', 'Active Recall Practice', 'تدريب الحفظ النشط');
  String get quranActiveRecallDesc => t(
    'Uji ingatan tanpa membuka seluruh teks. Pilih Sebagian untuk kata '
        'bergantian, atau Sambung untuk kelanjutan ayat.',
    'Test recall without revealing the whole text. Pick Partial for alternate '
        'words, or Continuation for the rest of the verse.',
    'اختبر حفظك دون كشف النص كاملًا. اختر "جزئي" للكلمات المتبادلة أو '
        '"متصل" لبقية الآية.',
  );
  String recallModeLabel(String modeName) {
    switch (modeName) {
      case 'partial':
        return t('Sebagian', 'Partial', 'جزئي');
      case 'continuation':
        return t('Sambung', 'Continuation', 'متصل');
      default:
        return t('Mati', 'Off', 'متوقف');
    }
  }

  String recallSessionLabel(String modeName) {
    switch (modeName) {
      case 'partial':
        return t(
          'Latihan Aktif: Sebagian',
          'Recall: Partial',
          'الحفظ النشط: جزئي',
        );
      case 'continuation':
        return t(
          'Latihan Aktif: Sambung',
          'Recall: Continuation',
          'الحفظ النشط: متصل',
        );
      default:
        return t('Latihan Aktif: OFF', 'Recall: Off', 'الحفظ النشط: متوقف');
    }
  }

  String get quranOnlyReviewTitle => t(
    'Hanya ayat perlu diulang',
    'Only verses needing review',
    'الآيات التي تحتاج مراجعة فقط',
  );
  String get quranOnlyReviewEmpty => t(
    'Belum ada ayat bertanda perlu diulang pada surah ini. Tandai lewat '
        'evaluasi sesi.',
    'No verses are marked as needing review in this surah. Mark them through a '
        'session evaluation.',
    'لا توجد آيات مُعلّمة للمراجعة في هذه السورة. علّمها عبر تقييم الجلسة.',
  );
  String quranOnlyReviewCount(int count) => t(
    '$count ayat pada surah ini bertanda perlu diulang.',
    '$count verses in this surah are marked as needing review.',
    '$count آية في هذه السورة مُعلّمة للمراجعة.',
  );
  String get quranOnlyFocusTitle =>
      t('Hanya ayat penting', 'Only important verses', 'الآيات المهمة فقط');
  String get quranOnlyFocusEmpty => t(
    'Belum ada ayat penting pada surah ini. Tandai lewat ikon penanda di '
        'sesi.',
    'No important verses in this surah yet. Mark them with the bookmark icon '
        'in a session.',
    'لا توجد آيات مهمة في هذه السورة بعد. علّمها بأيقونة العلامة في الجلسة.',
  );
  String quranOnlyFocusCount(int count) => t(
    '$count ayat pada surah ini ditandai penting.',
    '$count verses in this surah are marked important.',
    '$count آية في هذه السورة مُعلّمة كمهمة.',
  );
  String get quranShowTranslationTitle => t(
    'Tampilkan terjemahan saat sesi',
    'Show translation during the session',
    'إظهار الترجمة أثناء الجلسة',
  );
  String get quranShowTranslationDesc => t(
    'Bisa diubah lagi dari sesi; ayat tetap dapat diuji tanpa terjemahan.',
    'Can be changed again inside the session; verses remain testable without '
        'translation.',
    'يمكن تغييرها من الجلسة؛ وتبقى الآيات قابلة للاختبار دون ترجمة.',
  );
  String get quranStartingSession =>
      t('Menyiapkan sesi…', 'Preparing session…', 'جارٍ تحضير الجلسة…');
  String get quranLoadingOptions =>
      t('Memuat pilihan…', 'Loading options…', 'جارٍ تحميل الخيارات…');
  String get quranStartSession =>
      t('Mulai Sesi Hafalan', 'Start Memorization Session', 'ابدأ جلسة الحفظ');
  String get quranSearchDecksHeader => t(
    'DECK MUROJAAH DARI PENCARIAN',
    'REVIEW DECKS FROM SEARCH',
    'رزم المراجعة من البحث',
  );
  String get quranTapToOpenVerse =>
      t('Ketuk untuk membuka ayat', 'Tap to open the verse', 'اضغط لفتح الآية');
  String get quranFullCorpusNote => t(
    'Korpus lengkap: 114 surah · 6.236 ayat · 30 juz. Filter Juz, Surah, dan '
        'rentang ayat berjalan langsung di database lokal.',
    'Full corpus: 114 surahs · 6,236 verses · 30 juz. Juz, Surah, and verse '
        'range filters run directly on the local database.',
    'المصحف الكامل: 114 سورة · 6236 آية · 30 جزءًا. تعمل مرشحات الجزء '
        'والسورة ونطاق الآيات مباشرة على قاعدة البيانات المحلية.',
  );
  String get quranSampleCorpusNote => t(
    'Korpus sampel Juz 1 dan Juz 30 sedang dipakai. Aset korpus penuh tidak '
        'dapat dimuat pada perangkat ini.',
    'The Juz 1 and Juz 30 sample corpus is in use. The full corpus asset '
        'cannot be loaded on this device.',
    'يجري استخدام عينة الجزء 1 و30. لا يمكن تحميل ملف المصحف الكامل على هذا '
        'الجهاز.',
  );
  String get quranCorpusLoadFailed => t(
    'Korpus Quran tidak dapat dimuat.',
    'The Quran corpus could not be loaded.',
    'تعذّر تحميل مصحف القرآن.',
  );
  String quranJuzNoSurah(int juz) => t(
    'Juz $juz tidak memiliki surah pada korpus aktif.',
    'Juz $juz has no surah in the active corpus.',
    'الجزء $juz لا يحتوي على سور في المصحف النشط.',
  );
  String quranSurahLoadFailed(String error) => t(
    'Gagal memuat surah: $error',
    'Failed to load surah: $error',
    'تعذّر تحميل السورة: $error',
  );
  String quranVerseLoadFailed(String error) => t(
    'Gagal memuat ayat: $error',
    'Failed to load verses: $error',
    'تعذّر تحميل الآيات: $error',
  );
  String get quranRangeEmpty => t(
    'Rentang ayat tidak memiliki isi.',
    'The verse range is empty.',
    'نطاق الآيات فارغ.',
  );
  String get quranNoFocusInRange => t(
    'Belum ada ayat penting pada rentang ini. Tandai ayat lewat ikon penanda '
        'di sesi.',
    'No important verses in this range yet. Mark verses with the bookmark icon '
        'in a session.',
    'لا توجد آيات مهمة في هذا النطاق بعد. علّم الآيات بأيقونة العلامة في الجلسة.',
  );
  String get quranNoReviewInRange => t(
    'Belum ada ayat bertanda perlu diulang pada rentang ini.',
    'No verses in this range are marked as needing review.',
    'لا توجد آيات في هذا النطاق مُعلّمة للمراجعة.',
  );
  String get quranDeckVerseNotFound => t(
    'Ayat deck tidak ditemukan di korpus.',
    'The deck verse was not found in the corpus.',
    'لم يتم العثور على آية الرزمة في المصحف.',
  );
  String quranOpenDeckFailed(String error) => t(
    'Gagal membuka deck: $error',
    'Failed to open the deck: $error',
    'تعذّر فتح الرزمة: $error',
  );
  String quranSaveProgressFailed(String error) => t(
    'Gagal menyimpan progres: $error',
    'Failed to save progress: $error',
    'تعذّر حفظ التقدم: $error',
  );
  String quranStatusNotSaved(String error) => t(
    'Status hafalan tidak tersimpan: $error',
    'Memorization status was not saved: $error',
    'لم يُحفظ وضع الحفظ: $error',
  );
  String get quranNoMemorizedInSurah => t(
    'Belum ada ayat terhafal pada surah ini.',
    'No memorized verses in this surah yet.',
    'لا توجد آيات محفوظة في هذه السورة بعد.',
  );
  String get quranNoNotesInSurah => t(
    'Belum ada ayat bercatatan pada surah ini.',
    'No noted verses in this surah yet.',
    'لا توجد آيات عليها ملاحظات في هذه السورة بعد.',
  );
  String get quranNotesLoadFailed => t(
    'Catatan ayat tidak dapat dimuat untuk sesi ini.',
    'Verse notes could not be loaded for this session.',
    'تعذّر تحميل ملاحظات الآيات لهذه الجلسة.',
  );
  String get quranNoNotesOnDevice => t(
    'Belum ada catatan ayat pada perangkat ini.',
    'No verse notes on this device yet.',
    'لا توجد ملاحظات آيات على هذا الجهاز بعد.',
  );
  String get quranNoteVerseNotFound => t(
    'Ayat bercatatan tidak ditemukan di korpus.',
    'The noted verse was not found in the corpus.',
    'لم يتم العثور على الآية ذات الملاحظة في المصحف.',
  );
  String quranNotesCrossMissing(int missing) => t(
    '$missing catatan tidak ditemukan di korpus dan dilewati.',
    '$missing notes were not found in the corpus and were skipped.',
    '$missing ملاحظة لم تُوجد في المصحف وتم تجاوزها.',
  );
  String get quranNoFocusOnDevice => t(
    'Belum ada ayat bertanda penting pada perangkat ini.',
    'No verses are marked important on this device yet.',
    'لا توجد آيات مُعلّمة كمهمة على هذا الجهاز بعد.',
  );
  String get quranFocusVerseNotFound => t(
    'Ayat penting tidak ditemukan di korpus.',
    'The important verse was not found in the corpus.',
    'لم يتم العثور على الآية المهمة في المصحف.',
  );
  String quranFocusCrossSkipped(int missing) => t(
    '$missing ayat penting tidak ditemukan di korpus dan dilewati.',
    '$missing important verses were not found in the corpus and were skipped.',
    '$missing آية مهمة لم تُوجد في المصحف وتم تجاوزها.',
  );
  String get quranNoReviewMarks => t(
    'Belum ada ayat bertanda perlu diulang.',
    'No verses are marked as needing review yet.',
    'لا توجد آيات مُعلّمة للمراجعة بعد.',
  );
  String get quranReviewVerseNotFound => t(
    'Ayat perlu diulang tidak ditemukan di korpus.',
    'The verse needing review was not found in the corpus.',
    'لم يتم العثور على الآية التي تحتاج مراجعة في المصحف.',
  );
  String get quranNoMemorizedOnDevice => t(
    'Belum ada ayat terhafal pada perangkat ini.',
    'No memorized verses on this device yet.',
    'لا توجد آيات محفوظة على هذا الجهاز بعد.',
  );
  String get quranMemorizedVerseNotFound => t(
    'Ayat terhafal tidak ditemukan di korpus.',
    'The memorized verse was not found in the corpus.',
    'لم يتم العثور على الآية المحفوظة في المصحف.',
  );
  String quranMemorizedCrossMissing(int missing) => t(
    '$missing ayat terhafal tidak ditemukan di korpus dan dilewati.',
    '$missing memorized verses were not found in the corpus and were skipped.',
    '$missing آية محفوظة لم تُوجد في المصحف وتم تجاوزها.',
  );
  String get quranFocusMarked => t(
    'Ayat ditandai penting untuk murojaah cepat.',
    'Verse marked important for quick review.',
    'تم تعليم الآية كمهمة للمراجعة السريعة.',
  );
  String get quranFocusUnmarked => t(
    'Penanda ayat penting dihapus.',
    'Important-verse mark removed.',
    'تمت إزالة علامة الآية المهمة.',
  );
  String quranFocusNotSaved(String error) => t(
    'Penanda ayat tidak tersimpan: $error',
    'Verse mark was not saved: $error',
    'لم تُحفظ علامة الآية: $error',
  );
  String get quranNoteDeleted => t(
    'Catatan ayat dihapus dari perangkat.',
    'Verse note deleted from this device.',
    'تم حذف ملاحظة الآية من هذا الجهاز.',
  );
  String get quranNoteStored => t(
    'Catatan tersimpan di perangkat.',
    'Note saved on this device.',
    'تم حفظ الملاحظة على هذا الجهاز.',
  );
  String quranNoteNotSaved(String error) => t(
    'Catatan tidak tersimpan: $error',
    'Note was not saved: $error',
    'لم تُحفظ الملاحظة: $error',
  );
  String get quranNoteStoredForVerse => t(
    'Catatan tersimpan untuk ayat ini',
    'Note saved for this verse',
    'ملاحظة محفوظة لهذه الآية',
  );
  String get quranNoteCardTitle =>
      t('Catatan ayat', 'Verse note', 'ملاحظة الآية');
  String get quranNoteSavedBadge => t('Tersimpan', 'Saved', 'محفوظة');
  String get quranNoteHint => t(
    'Mis. perlu latihan mad saat wasal…',
    'e.g. needs mad practice when continuing…',
    'مثال: يحتاج تدريب المد عند الوصل…',
  );
  String get quranMemoryProgress =>
      t('Progres hafalan', 'Memorization progress', 'تقدم الحفظ');
  String get quranMemoryEmpty => t(
    'Belum ada penanda. Evaluasi sesi akan menyimpan status dan catatan di '
        'perangkat ini.',
    'No marks yet. A session evaluation saves status and notes on this '
        'device.',
    'لا توجد علامات بعد. سيحفظ تقييم الجلسة الحالة والملاحظات على هذا الجهاز.',
  );
  String quranMemorySummary(
    int memorized,
    int needsReview,
    int notes,
    int focused,
  ) => t(
    '$memorized hafal · $needsReview perlu diulang · $notes catatan'
        '${focused > 0 ? ' · $focused ayat penting' : ''}.',
    '$memorized memorized · $needsReview to review · $notes notes'
        '${focused > 0 ? ' · $focused important verses' : ''}.',
    '$memorized محفوظة · $needsReview للمراجعة · $notes ملاحظة'
        '${focused > 0 ? ' · $focused آية مهمة' : ''}.',
  );
  String get quranGlobalFocus =>
      t('Fokus global', 'Global focus', 'تركيز شامل');
  String quranFocusVersesCount(int count) =>
      t('$count ayat penting', '$count important verses', '$count آية مهمة');
  String quranLastStatus(String reference, String status) => t(
    'Terakhir: $reference · $status',
    'Last: $reference · $status',
    'الأخير: $reference · $status',
  );
  String quranLastReadChip(String reference) => t(
    'Terakhir dibaca: $reference',
    'Last read: $reference',
    'آخر قراءة: $reference',
  );
  String get quranContinue => t('Lanjutkan', 'Resume', 'متابعة');
  String quranReviewAcross(int count) => t(
    'Murojaah $count ayat lintas surah',
    'Review $count verses across surahs',
    'مراجعة $count آية عبر السور',
  );
  String quranMemorizedAcross(int count) => t(
    'Murojaah $count ayat terhafal lintas surah',
    'Review $count memorized verses across surahs',
    'مراجعة $count آية محفوظة عبر السور',
  );
  String quranNotesAcross(int count) => t(
    'Murojaah $count ayat bercatatan lintas surah',
    'Review $count noted verses across surahs',
    'مراجعة $count آية عليها ملاحظات عبر السور',
  );
  String quranFocusAcross(int count) => t(
    'Murojaah $count ayat penting lintas surah',
    'Review $count important verses across surahs',
    'مراجعة $count آية مهمة عبر السور',
  );
  String quranRepeatOnSurah(int count) => t(
    'Ulangi $count ayat pada surah ini',
    'Repeat $count verses in this surah',
    'أعد $count آية في هذه السورة',
  );
  String quranFocusOnSurah(int count) => t(
    'Murojaah $count ayat penting pada surah ini',
    'Review $count important verses in this surah',
    'مراجعة $count آية مهمة في هذه السورة',
  );
  String get quranMarksLocalNote => t(
    'Penanda & catatan tersimpan lokal dan ikut serta dalam Backup.',
    'Marks and notes are stored locally and included in backups.',
    'العلامات والملاحظات محفوظة محليًا وتُضمّن في النسخ الاحتياطي.',
  );
  String get quranSurahSummaryTitle =>
      t('Ringkasan surah aktif', 'Active surah summary', 'ملخص السورة النشطة');
  String get quranStatMemorized => t('Terhafal', 'Memorized', 'محفوظة');
  String get quranStatNeedsReview =>
      t('Perlu diulang', 'Needs review', 'تحتاج مراجعة');
  String get quranStatusUnrated =>
      t('Belum dinilai', 'Not rated', 'لم يُقيّم بعد');
  String quranStatusBadge(String label) =>
      t('Status: $label', 'Status: $label', 'الحالة: $label');
  String get quranNoteStoredBadge =>
      t('Catatan tersimpan', 'Note saved', 'ملاحظة محفوظة');
  String get quranPriorityReviewFocus => t(
    'Perlu diulang + fokus',
    'Needs review + focus',
    'تحتاج مراجعة + تركيز',
  );
  String get quranStatFocus => t('Fokus', 'Focus', 'تركيز');
  String quranMemorizedQuick(int count) => t(
    'Murojaah $count ayat terhafal',
    'Review $count memorized verses',
    'مراجعة $count آية محفوظة',
  );
  String quranNotesQuick(int count) => t(
    'Murojaah $count ayat bercatatan',
    'Review $count noted verses',
    'مراجعة $count آية عليها ملاحظات',
  );
  String quranDeckNameMemorized(int count, String surah) => t(
    'Murojaah $count ayat terhafal · $surah',
    'Review $count memorized verses · $surah',
    'مراجعة $count آية محفوظة · $surah',
  );
  String quranDeckNameNotes(int count) => t(
    'Murojaah $count ayat bercatatan',
    'Review $count noted verses',
    'مراجعة $count آية عليها ملاحظات',
  );
  String quranDeckNameNotesCross(int count) => t(
    'Murojaah $count ayat bercatatan lintas surah',
    'Review $count noted verses across surahs',
    'مراجعة $count آية عليها ملاحظات عبر السور',
  );
  String quranDeckNameFocusCross(int count) => t(
    'Murojaah $count ayat penting lintas surah',
    'Review $count important verses across surahs',
    'مراجعة $count آية مهمة عبر السور',
  );
  String quranDeckNameReviewCross(int count) => t(
    'Murojaah $count ayat perlu diulang',
    'Review $count verses to repeat',
    'مراجعة $count آية تحتاج إعادة',
  );
  String quranDeckNameMemorizedCross(int count) => t(
    'Murojaah $count ayat terhafal lintas surah',
    'Review $count memorized verses across surahs',
    'مراجعة $count آية محفوظة عبر السور',
  );
  String get quranSessionFallbackTitle =>
      t('Sesi Hafalan', 'Memorization Session', 'جلسة الحفظ');
  String quranSessionPosition(int current, int total) => t(
    'Ayat $current / $total',
    'Verse $current / $total',
    'الآية $current / $total',
  );
  String quranSessionFocused(int count) =>
      t('$count ayat fokus', '$count focused verses', '$count آية تركيز');
  String quranSessionMemorized(int count) =>
      t('$count terhafal', '$count memorized', '$count محفوظة');
  String quranSessionReview(int count) =>
      t('$count perlu diulang', '$count to review', '$count للمراجعة');
  String quranSessionFocusedDetail(int focused, int total) => t(
    '$focused dari $total ayat pada sesi ini bertanda fokus.',
    '$focused of $total verses in this session are marked focused.',
    '$focused من $total آية في هذه الجلسة مُعلّمة للتركيز.',
  );
  String get quranSessionFocusedEmpty => t(
    'Belum ada ayat bertanda fokus pada sesi ini.',
    'No verses are marked focused in this session.',
    'لا توجد آيات مُعلّمة للتركيز في هذه الجلسة.',
  );
  String quranSessionMemorizedDetail(int memorized, int total) => t(
    '$memorized dari $total ayat pada sesi ini sudah terhafal.',
    '$memorized of $total verses in this session are memorized.',
    '$memorized من $total آية في هذه الجلسة محفوظة.',
  );
  String get quranSessionMemorizedEmpty => t(
    'Belum ada ayat terhafal pada sesi ini.',
    'No memorized verses in this session yet.',
    'لا توجد آيات محفوظة في هذه الجلسة بعد.',
  );
  String quranSessionReviewDetail(int needsReview, int total) => t(
    '$needsReview dari $total ayat pada sesi ini perlu diulang.',
    '$needsReview of $total verses in this session need review.',
    '$needsReview من $total آية في هذه الجلسة تحتاج مراجعة.',
  );
  String get quranSessionReviewEmpty => t(
    'Belum ada ayat perlu diulang pada sesi ini.',
    'No verses need review in this session yet.',
    'لا توجد آيات تحتاج مراجعة في هذه الجلسة بعد.',
  );
  String get quranBackToFirstVerse => t(
    'Kembali ke ayat pertama sesi',
    'Back to the first verse of the session',
    'العودة إلى أول آية في الجلسة',
  );
  String quranJumpToVerse(int number, String reason) => t(
    'Lompat ke ayat $number: $reason',
    'Jump to verse $number: $reason',
    'الانتقال إلى الآية $number: $reason',
  );
  String get quranFirstPrioritySuffix =>
      t('(prioritas pertama)', '(first priority)', '(الأولوية الأولى)');
  String get quranFirstNoteReason =>
      t('catatan pertama', 'first note', 'أول ملاحظة');
  String get quranFirstMemorizedReason =>
      t('Terhafal pertama', 'first memorized', 'أول آية محفوظة');
  String get quranJumpNeedsReviewReason =>
      t('perlu diulang', 'needs review', 'تحتاج مراجعة');
  String get quranJumpFocusReason =>
      t('ayat fokus', 'focused verse', 'آية تركيز');
  String get quranJumpMemorizedReason =>
      t('sudah terhafal', 'already memorized', 'محفوظة سابقًا');
  String get quranJumpNoteReason =>
      t('catatan tersimpan', 'saved note', 'ملاحظة محفوظة');
  String quranTajwidColorToggle(bool on) => t(
    'Warna Tajwid: ${on ? 'ON' : 'OFF'}',
    'Tajwid colours: ${on ? 'ON' : 'OFF'}',
    'ألوان التجويد: ${on ? 'مفعّل' : 'متوقف'}',
  );
  String quranSessionProgress(
    int current,
    int total,
    String focusDetail,
    String memorizedDetail,
    String reviewDetail,
  ) => t(
    'Progres sesi: ayat $current dari $total. $focusDetail $memorizedDetail '
        '$reviewDetail',
    'Session progress: verse $current of $total. $focusDetail '
        '$memorizedDetail $reviewDetail',
    'تقدم الجلسة: الآية $current من $total. $focusDetail $memorizedDetail '
        '$reviewDetail',
  );
  String quranRecallModeToggle(bool on) => t(
    'Mode Hafalan: ${on ? 'ON' : 'OFF'}',
    'Recall mode: ${on ? 'ON' : 'OFF'}',
    'وضع الحفظ: ${on ? 'مفعّل' : 'متوقف'}',
  );
  String quranTranslationToggle(bool on) => t(
    'Terjemahan: ${on ? 'ON' : 'OFF'}',
    'Translation: ${on ? 'ON' : 'OFF'}',
    'الترجمة: ${on ? 'مفعّل' : 'متوقف'}',
  );
  String get quranHideRecallAgain =>
      t('Sembunyikan lagi', 'Hide again', 'إخفاء مرة أخرى');
  String quranPeekWords(int count) =>
      t('Intip $count kata', 'Peek at $count words', 'اكشف $count كلمة');
  String get quranRemoveFocusMark => t(
    'Hapus penanda ayat penting',
    'Remove important-verse mark',
    'إزالة علامة الآية المهمة',
  );
  String get quranAddFocusMark =>
      t('Tandai ayat penting', 'Mark verse important', 'علّم الآية كمهمة');
  String get quranVerseHidden => t(
    'Ayat disembunyikan · ketuk untuk mengintip',
    'Verse hidden · tap to peek',
    'الآية مخفية · اضغط للكشف',
  );
  String get quranRecallActiveHint => t(
    'Intipan aktif untuk ayat ini. Ketuk “Sembunyikan lagi” untuk mengulang '
        'latihan.',
    'Peeking is active for this verse. Tap “Hide again” to retry the exercise.',
    'الكشف مفعّل لهذه الآية. اضغط "إخفاء مرة أخرى" لإعادة التمرين.',
  );
  String get quranRecallHowTo => t(
    'Ketuk kata bertitik untuk mengintip satu kata, atau tombol Intip untuk '
        'membuka semuanya.',
    'Tap a dotted word to peek at one word, or the Peek button to reveal all.',
    'اضغط على كلمة منقّطة لكشف كلمة واحدة، أو زر الكشف لإظهار الكل.',
  );
  String get quranHideTranslation =>
      t('Sembunyikan terjemahan', 'Hide translation', 'إخفاء الترجمة');
  String get quranPeekTranslation =>
      t('Intip terjemahan', 'Peek at translation', 'اكشف الترجمة');
  String get quranEvaluationTitle => t(
    'Evaluasi Hafalan · 3 Tingkat',
    'Memorization Evaluation · 3 Levels',
    'تقييم الحفظ · 3 مستويات',
  );
  String get quranScoreWeak =>
      t('Masih Tidak Ingat', 'Not recalled', 'لم يُتذكر');
  String get quranScoreFair => t('Cukup Ingat', 'Fair recall', 'حفظ متوسط');
  String get quranScoreStrong => t('Sangat Ingat', 'Strong recall', 'حفظ قوي');
  String get quranTajwidHint => t(
    'Warna tajwid hanya mengubah warna huruf/harakat. Ketuk huruf berwarna '
        'untuk penjelasan singkat.',
    'Tajwid colours only change letter/vowel marks. Tap a coloured letter for a '
        'short explanation.',
    'ألوان التجويد تغيّر لون الحرف/الحركة فقط. اضغط على حرف ملوّن لشرح مختصر.',
  );
  String get quranTajwidChip => t('Tajwid', 'Tajwid', 'التجويد');
  String get quranPractise => t('Latih', 'Practise', 'تدريب');
  String get quranSessionDone =>
      t('Sesi selesai', 'Session complete', 'اكتملت الجلسة');
  String quranSessionDoneSummary(int evaluated, int strong, int weak) => t(
    '$evaluated ayat dievaluasi · $strong sangat ingat · $weak perlu diulang.',
    '$evaluated verses evaluated · $strong strong recall · $weak to review.',
    '$evaluated آية تم تقييمها · $strong حفظ قوي · $weak للمراجعة.',
  );
  String quranSavedSummary(int memorized, int review) => t(
    'Tersimpan di perangkat: $memorized bertanda hafal · $review perlu '
        'diulang.',
    'Saved on this device: $memorized marked memorized · $review to review.',
    'محفوظ على الجهاز: $memorized محفوظة · $review تحتاج مراجعة.',
  );
  String get quranRepeatSession =>
      t('Ulangi Sesi', 'Repeat Session', 'أعد الجلسة');
  String quranRepeatReview(int count) => t(
    'Ulangi $count ayat perlu diulang',
    'Repeat $count verses to review',
    'أعد $count آية تحتاج مراجعة',
  );
  String get quranPractiseTajwidVerse => t(
    'Latih Tajwid ayat ini',
    'Practise Tajwid on this verse',
    'تدرّب على تجويد هذه الآية',
  );
  String get quranBackToSetup =>
      t('Kembali ke Setup', 'Back to Setup', 'العودة إلى الإعداد');

  // ─── Deck Kosakata ───────────────────────────────────────────────────
  String get vocabTitle =>
      t('Kosakata Bahasa Arab', 'Arabic Vocabulary', 'المفردات العربية');
  String get vocabFilterCategory =>
      t('Filter kategori', 'Category filter', 'تصفية الفئة');
  String get vocabSearchHint => t(
    'Kata, arti, akar (3–4 huruf), atau teks Arab…',
    'Word, meaning, root (3–4 letters), or Arabic text…',
    'كلمة، معنى، جذر (3–4 أحرف)، أو نص عربي…',
  );
  String get vocabClearSearch =>
      t('Hapus pencarian', 'Clear search', 'مسح البحث');
  String vocabMatchCount(int count) =>
      t('$count kata cocok', '$count matching words', '$count كلمة مطابقة');
  String get vocabResetFilter =>
      t('Reset filter', 'Reset filters', 'إعادة تعيين التصفية');
  String get vocabPracticeMode =>
      t('Mode latihan', 'Practice mode', 'وضع التدريب');
  String get vocabQuickCategoryTitle =>
      t('Kuis cepat kategori', 'Quick category quiz', 'اختبار سريع للفئة');
  String vocabQuickCategoryDesc(
    String category,
    int count,
    String mode,
    int max,
  ) => t(
    '$count kata kategori ini · mode $mode. Pencarian deck tidak membatasi '
        'sesi cepat; maksimal $max soal.',
    '$count words in this category · $mode mode. Deck filters do not limit '
        'the quick session; up to $max questions.',
    '$count كلمة في هذه الفئة · وضع $mode. لا تحدّ تصفية الرزمة من الجلسة '
        'السريعة؛ بحد أقصى $max سؤالًا.',
  );
  String get vocabStartQuickQuiz =>
      t('Mulai kuis cepat', 'Start quick quiz', 'ابدأ الاختبار السريع');
  String get vocabWeakWordsTitle =>
      t('Murojaah kata lemah', 'Review weak words', 'مراجعة الكلمات الضعيفة');
  String vocabWeakWordsDesc(int count, int max) => t(
    '$count kata dengan evaluasi terakhir perlu diulang. Latihan memakai '
        'maksimal $max kata agar tetap ringan.',
    '$count words whose last evaluation needs repeating. Practice uses at most '
        '$max words to stay light.',
    '$count كلمة تقييمها الأخير يحتاج إعادة. يستخدم التدريب $max كلمة كحد أقصى '
        'ليبقي خفيفًا.',
  );
  String vocabPractiseWeakWords(int count) => t(
    'Latih $count kata lemah',
    'Practise $count weak words',
    'تدرّب على $count كلمة ضعيفة',
  );
  String get vocabNoWeakRootWords => t(
    'Belum ada kata lemah berakar untuk mode ini.',
    'No weak words with roots for this mode yet.',
    'لا توجد كلمات ضعيفة ذات جذور لهذا الوضع بعد.',
  );
  String get vocabQuickRootTitle => t(
    'Kuis cepat rumpun akar',
    'Quick root-family quiz',
    'اختبار سريع لعائلة الجذر',
  );
  String vocabQuizStartHint(String modeName) {
    switch (modeName) {
      case 'wordToMeaning':
      case 'meaningToWord':
        return t(
          'Uji ingatan dengan pilihan ganda',
          'Test recall with multiple choice',
          'اختبر حفظك بأسئلة اختيار من متعدد',
        );
      case 'root':
        return t(
          'Latih akar kata 3–4 huruf',
          'Practise 3–4 letter word roots',
          'تدرّب على جذور الكلمات من 3–4 أحرف',
        );
      default:
        return t(
          'Latih makna kata dari contoh kalimat',
          'Practise word meaning from example sentences',
          'تدرّب على معنى الكلمة من الجمل المثال',
        );
    }
  }

  String vocabQuizScopeDesc(int max, int words) => t(
    'Maksimal $max soal dari $words kata pada filter ini. Hasil langsung '
        'masuk ke progres Study.',
    'Up to $max questions from $words words in this filter. Results go straight '
        'to Study progress.',
    'بحد أقصى $max سؤالًا من $words كلمة في هذه التصفية. تنتقل النتائج مباشرة '
        'إلى تقدم الدراسة.',
  );
  String vocabQuizRootScopeDesc(String root, int count, int max) => t(
    '$count kata rumpun akar $root · maksimal $max soal; hasil langsung masuk '
        'ke progres Study.',
    '$count words in the $root root family · up to $max questions; results go '
        'straight to Study progress.',
    '$count كلمة من عائلة الجذر $root · بحد أقصى $max سؤالًا؛ تنتقل النتائج '
        'مباشرة إلى تقدم الدراسة.',
  );
  String get vocabStartPractice =>
      t('Mulai latihan', 'Start practice', 'ابدأ التدريب');
  String get vocabStartRootQuiz => t(
    'Mulai kuis rumpun akar',
    'Start root-family quiz',
    'ابدأ اختبار عائلة الجذر',
  );
  String get vocabNotFound => t(
    'Kosakata tidak ditemukan untuk filter ini.',
    'No vocabulary found for this filter.',
    'لا توجد مفردات لهذه التصفية.',
  );
  String vocabRootLabel(String root) =>
      t('Akar: $root', 'Root: $root', 'الجذر: $root');
  String get vocabSearchSameRoot => t(
    'Cari kata seakar',
    'Find words with the same root',
    'ابحث عن كلمات من الجذر نفسه',
  );
  String get vocabPractiseThisWord =>
      t('Latih kata ini →', 'Practise this word →', 'تدرّب على هذه الكلمة ←');
  String get vocabPrevious => t('Sebelumnya', 'Previous', 'السابق');
  String get vocabNext => t('Berikutnya', 'Next', 'التالي');
  String vocabPageLabel(int page, int pages, int words) => t(
    'Hal $page / $pages · $words kata',
    'Page $page / $pages · $words words',
    'الصفحة $page / $pages · $words كلمة',
  );
  String vocabModeLabel(String modeName) {
    switch (modeName) {
      case 'meaningToWord':
        return t('Arti → Arab', 'Meaning → Arabic', 'المعنى ← العربية');
      case 'root':
        return t('Akar kata', 'Word root', 'جذر الكلمة');
      case 'sentenceMeaning':
        return t('Makna kalimat', 'Sentence meaning', 'معنى الجملة');
      default:
        return t('Arab → arti', 'Arabic → meaning', 'العربية ← المعنى');
    }
  }

  String vocabModeTitle(String modeName) {
    switch (modeName) {
      case 'meaningToWord':
        return t('Uji ingatan kata', 'Word recall test', 'اختبار تذكر الكلمة');
      case 'root':
        return t('Tebak akar kata', 'Guess the word root', 'خمّن جذر الكلمة');
      case 'sentenceMeaning':
        return t(
          'Makna dalam kalimat',
          'Meaning in context',
          'المعنى في الجملة',
        );
      default:
        return t(
          'Uji ingatan arti',
          'Meaning recall test',
          'اختبار تذكر المعنى',
        );
    }
  }

  String vocabModePrompt(String modeName) {
    switch (modeName) {
      case 'meaningToWord':
        return t(
          'Kata Arab apa untuk arti berikut?',
          'Which Arabic word matches this meaning?',
          'أي كلمة عربية تطابق هذا المعنى؟',
        );
      case 'root':
        return t(
          'Tentukan akar kata (3–4 huruf) dari kata berikut',
          'Identify the 3–4 letter root of this word',
          'حدّد جذر الكلمة (3–4 أحرف) للكلمة التالية',
        );
      case 'sentenceMeaning':
        return t(
          'Apa makna kata yang disorot dalam kalimat berikut?',
          'What does the highlighted word mean in this sentence?',
          'ما معنى الكلمة المميّزة في هذه الجملة؟',
        );
      default:
        return t(
          'Apa arti kata Arab berikut?',
          'What is the meaning of this Arabic word?',
          'ما معنى هذه الكلمة العربية؟',
        );
    }
  }

  String get vocabQuizHeader =>
      t('LATIHAN KOSAKATA', 'VOCABULARY PRACTICE', 'تدريب المفردات');
  String vocabQuizProgress(int index, int total) => t(
    'Soal $index / $total',
    'Question $index / $total',
    'السؤال $index / $total',
  );
  String vocabQuizCorrect(int count) =>
      t('Benar $count', 'Correct $count', 'صحيح $count');
  String get vocabHideHint => t(
    'Sembunyikan petunjuk akar & kategori',
    'Hide root & category hint',
    'إخفاء تلميح الجذر والفئة',
  );
  String get vocabShowHint => t(
    'Petunjuk akar & kategori',
    'Root & category hint',
    'تلميح الجذر والفئة',
  );
  String vocabHintRoot(String root) =>
      t('Akar kata: $root', 'Word root: $root', 'جذر الكلمة: $root');
  String get vocabHintRootMissing => t(
    'Akar kata belum tersedia untuk kata ini.',
    'A word root is not available for this word yet.',
    'جذر الكلمة غير متاح لهذه الكلمة بعد.',
  );
  String vocabHintCategory(String category) =>
      t('Kategori: $category', 'Category: $category', 'الفئة: $category');
  String vocabAnswerCorrectRoot(String root) =>
      t('Benar — akar $root', 'Correct — root $root', 'صحيح — الجذر $root');
  String vocabAnswerCorrectWord(String word) =>
      t('Benar — $word', 'Correct — $word', 'صحيح — $word');
  String vocabAnswerWrongMeaning(String word) => t(
    'Belum tepat — arti: $word',
    'Not quite — meaning: $word',
    'غير صحيح — المعنى: $word',
  );
  String vocabAnswerWrongSentence(String word) => t(
    'Belum tepat — makna: $word',
    'Not quite — meaning: $word',
    'غير صحيح — المعنى: $word',
  );
  String vocabAnswerWrongWord(String word, String arabic) => t(
    'Belum tepat — $word ($arabic)',
    'Not quite — $word ($arabic)',
    'غير صحيح — $word ($arabic)',
  );
  String vocabAnswerWrongRoot(String root) => t(
    'Belum tepat — akar: $root',
    'Not quite — root: $root',
    'غير صحيح — الجذر: $root',
  );
  String vocabMeaningLine(String word) =>
      t('Arti: $word', 'Meaning: $word', 'المعنى: $word');
  String vocabRootLine(String root) =>
      t('Akar kata: $root', 'Word root: $root', 'جذر الكلمة: $root');
  String get vocabExampleSentence =>
      t('Contoh kalimat', 'Example sentence', 'جملة مثال');
  String get vocabSeeResult => t('Lihat hasil', 'See results', 'عرض النتائج');
  String get vocabNextQuestion =>
      t('Soal berikutnya', 'Next question', 'السؤال التالي');
  String get vocabEndPractice =>
      t('Akhiri latihan', 'End practice', 'إنهاء التدريب');
  String get vocabQuizSummaryTitle =>
      t('Hasil latihan', 'Practice results', 'نتائج التدريب');
  String vocabQuizScore(int correct, int total) => t(
    '$correct dari $total benar',
    '$correct of $total correct',
    '$correct من $total صحيحة',
  );
  String vocabQuizScoreLine(int percent, int missed) => t(
    '$percent% · $missed kata perlu diulang',
    '$percent% · $missed words to repeat',
    '$percent% · $missed كلمة تحتاج إعادة',
  );
  String get vocabModeRecapTitle => t(
    'Rekap per mode latihan',
    'Recap by practice mode',
    'ملخص حسب وضع التدريب',
  );
  String vocabModeRecapTotal(int modes, int answers, int wrong) => t(
    '$modes mode · $answers soal · $wrong salah',
    '$modes modes · $answers questions · $wrong wrong',
    '$modes أوضاع · $answers سؤالًا · $wrong خطأ',
  );
  String get vocabCategoryRecapTitle =>
      t('Rekap per kategori', 'Recap by category', 'ملخص حسب الفئة');
  String vocabRecapModeLine(String mode) =>
      t('Jenis latihan: $mode', 'Practice type: $mode', 'نوع التدريب: $mode');
  String vocabCategoryRecapTotal(int categories, int answers, int wrong) => t(
    '$categories kategori · $answers soal · $wrong salah',
    '$categories categories · $answers questions · $wrong wrong',
    '$categories فئات · $answers سؤالًا · $wrong خطأ',
  );
  String get vocabRootRecapTitle =>
      t('Rekap per akar kata', 'Recap by word root', 'ملخص حسب جذر الكلمة');
  String vocabRootRecapTotal(int roots, int answers, int wrong) => t(
    '$roots akar · $answers soal · $wrong salah',
    '$roots roots · $answers questions · $wrong wrong',
    '$roots جذور · $answers سؤالًا · $wrong خطأ',
  );
  String vocabCorrectOfTotal(int correct, int total) => t(
    '$correct/$total benar',
    '$correct/$total correct',
    '$correct/$total صحيحة',
  );
  String vocabAnswerDetail(int total, int wrong, int accuracy) => t(
    '$total soal · $wrong salah · $accuracy% akurasi',
    '$total questions · $wrong wrong · $accuracy% accuracy',
    '$total سؤالًا · $wrong خطأ · دقة $accuracy%',
  );
  String vocabCorrectWrong(int correct, int wrong) => t(
    '$correct benar · $wrong salah',
    '$correct correct · $wrong wrong',
    '$correct صحيحة · $wrong خطأ',
  );
  String vocabRetryWeakMode(String mode) => t(
    'Latih ulang mode $mode',
    'Practise $mode mode again',
    'أعد التدريب على وضع $mode',
  );
  String vocabRetryCategory(String category) => t(
    'Ulangi kategori $category',
    'Repeat $category category',
    'أعد فئة $category',
  );
  String vocabRetryWeakCategory(String category) => t(
    'Latih ulang kategori $category',
    'Practise $category category again',
    'أعد التدريب على فئة $category',
  );
  String vocabRetryRoot(String root) =>
      t('Ulangi akar $root', 'Repeat root $root', 'أعد الجذر $root');
  String vocabRootFilterTooltip(String root, int count) => t(
    'Filter akar $root: $count kata seakar',
    'Root filter $root: $count words with the same root',
    'تصفية الجذر $root: $count كلمة من الجذر نفسه',
  );
  String vocabViewInDeck(int count) => t(
    'Lihat di deck ($count)',
    'View in deck ($count)',
    'عرض في الرزمة ($count)',
  );
  String vocabRetryWeakRoot(String root) => t(
    'Latih ulang akar $root',
    'Practise root $root again',
    'أعد التدريب على الجذر $root',
  );
  String vocabMissedWordsTitle(int count) => t(
    'Kata yang salah ($count)',
    'Missed words ($count)',
    'الكلمات الخاطئة ($count)',
  );
  String vocabMissedMeta(String word, String category, String root) => t(
    'Arti: $word · Kategori: $category$root',
    'Meaning: $word · Category: $category$root',
    'المعنى: $word · الفئة: $category$root',
  );
  String vocabRootSuffix(String root) =>
      t(' · Akar: $root', ' · Root: $root', ' · الجذر: $root');
  String vocabRetryMissed(int count) => t(
    'Ulangi $count kata ini',
    'Repeat these $count words',
    'أعد هذه الكلمات ($count)',
  );
  String get vocabRepeatPractice =>
      t('Ulangi latihan', 'Repeat practice', 'أعد التدريب');
  String get vocabDone => t('Selesai', 'Done', 'تم');
  String vocabCategoryLabel(String category) {
    switch (category.trim()) {
      case 'Semua':
        return t('Semua', 'All', 'الكل');
      case 'Ibadah':
        return t('Ibadah', 'Worship', 'العبادة');
      case 'Waktu':
        return t('Waktu', 'Time', 'الوقت');
      case 'Tempat':
        return t('Tempat', 'Place', 'المكان');
      case 'Sifat & Emosi':
        return t('Sifat & Emosi', 'Traits & Emotions', 'الصفات والمشاعر');
      case 'Aktivitas':
        return t('Aktivitas', 'Activities', 'الأنشطة');
      case 'Alam':
        return t('Alam', 'Nature', 'الطبيعة');
      case 'Kegiatan':
        return t('Kegiatan', 'Events', 'المناسبات');
      case 'Percakapan':
        return t('Percakapan', 'Conversation', 'المحادثة');
      case 'Keluarga':
        return t('Keluarga', 'Family', 'الأسرة');
      case 'Benda':
        return t('Benda', 'Objects', 'الأشياء');
      default:
        return category;
    }
  }

  String vocabSameRootSnackbar(int count, String root) => t(
    '$count kata seakar akar $root.',
    '$count words share the root $root.',
    '$count كلمة من الجذر $root.',
  );
  String get vocabNoWordsForQuiz => t(
    'Tidak ada kata pada filter ini untuk dilatih.',
    'No words in this filter to practise.',
    'لا توجد كلمات في هذه التصفية للتدريب.',
  );
  String get vocabNoRootsForQuiz => t(
    'Kata pada filter ini belum memiliki akar kata, sehingga latihan akar '
        'tidak dapat dibuat. Pilih kata atau kategori lain.',
    'The words in this filter have no roots yet, so a root exercise cannot be '
        'built. Choose another word or category.',
    'كلمات هذه التصفية بلا جذور بعد، لذا لا يمكن إنشاء تدريب الجذر. اختر كلمة '
        'أو فئة أخرى.',
  );
  String get vocabRootQuizNeedsFourRoots => t(
    'Latihan akar membutuhkan minimal empat akar kata unik. Pilih filter lain.',
    'A root exercise needs at least four unique roots. Choose another filter.',
    'يتطلب تدريب الجذر أربعة جذور فريدة على الأقل. اختر تصفية أخرى.',
  );
  String get vocabQuizNeedsFourWords => t(
    'Latihan membutuhkan minimal empat kata. Pilih kategori lain.',
    'Practice needs at least four words. Choose another category.',
    'يتطلب التدريب أربع كلمات على الأقل. اختر فئة أخرى.',
  );
  String vocabAnswerSaveFailed(String error) => t(
    'Gagal menyimpan jawaban: $error',
    'Failed to save the answer: $error',
    'تعذّر حفظ الإجابة: $error',
  );
  String get vocabMissedRetryImpossible => t(
    'Kata yang salah belum bisa diulang karena pilihan soal terbatas. Pilih '
        'latihan lain.',
    'The missed words cannot be repeated because question options are limited. '
        'Choose another practice.',
    'لا يمكن إعادة الكلمات الخاطئة لأن خيارات الأسئلة محدودة. اختر تدريبًا '
        'آخر.',
  );
  String vocabInQuran(String reference) => t(
    "Dalam Al-Qur'an · $reference",
    'In the Quran · $reference',
    'في القرآن · $reference',
  );
  String get vocabHowIsRecall =>
      t('Bagaimana ingatanmu?', 'How was your recall?', 'كيف كان حفظك؟');
  String get vocabScoreNeedsReview =>
      t('Perlu diulang', 'Needs review', 'يحتاج مراجعة');
  String get vocabScoreFluent => t('Sudah lancar', 'Fluent', 'متقن');
  String vocabMarkedNeedsReview(String word) => t(
    '"$word" ditandai perlu diulang.',
    '"$word" marked as needing review.',
    'تم تعليم "$word" للمراجعة.',
  );
  String vocabMarkedFluent(String word) => t(
    '"$word" tercatat sudah lancar.',
    '"$word" recorded as fluent.',
    'تم تسجيل "$word" كمتقن.',
  );
  String vocabCategoryRecapHint(String weak) => t(
    'Perlu diperkuat: $weak.',
    'Needs strengthening: $weak.',
    'يحتاج تقوية: $weak.',
  );
  String get vocabCategoryRecapEmpty => t(
    'Belum ada jawaban pada sesi ini.',
    'No answers in this session yet.',
    'لا توجد إجابات في هذه الجلسة بعد.',
  );
  String get vocabCategoryRecapAllCorrect => t(
    'Semua kategori pada sesi ini benar.',
    'Every category in this session is correct.',
    'جميع الفئات في هذه الجلسة صحيحة.',
  );
  String get vocabRootRecapEmpty => t(
    'Belum ada soal berakar pada sesi ini.',
    'No questions with roots in this session yet.',
    'لا توجد أسئلة ذات جذور في هذه الجلسة بعد.',
  );
  String get vocabRootRecapAllCorrect => t(
    'Semua akar kata pada sesi ini benar.',
    'Every word root in this session is correct.',
    'جميع جذور الكلمات في هذه الجلسة صحيحة.',
  );
  String vocabRootRecapHint(String weak) => t(
    'Akar perlu diperkuat: $weak.',
    'Roots needing strengthening: $weak.',
    'جذور تحتاج تقوية: $weak.',
  );
  String get vocabRootRecapOrderHint => t(
    'Urutan mengikuti kemunculan soal · akar terlemah: salah terbanyak, '
        'lalu rasio terendah.',
    'Order follows question appearance · weakest root: most wrong, then lowest '
        'ratio.',
    'الترتيب حسب ظهور الأسئلة · أضعف جذر: الأكثر خطأً ثم الأدنى نسبةً.',
  );

  // ─── Deck Tajwid ─────────────────────────────────────────────────────
  String get tajwidEyebrow => t('DECK TAJWID', 'TAJWID DECK', 'رزمة التجويد');
  String get tajwidSetupTitle => t(
    'Hukum Bacaan & Mode Tes',
    'Recitation Laws & Test Mode',
    'أحكام التلاوة ووضع الاختبار',
  );
  String get tajwidPreparing => t(
    'Menyiapkan anotasi tajwid…',
    'Preparing Tajwid annotations…',
    'جارٍ تحضير ملاحظات التجويد…',
  );
  String get tajwidFilterLaw =>
      t('Filter Hukum Tajwid', 'Filter Tajwid Laws', 'تصفية أحكام التجويد');
  String get tajwidAllLaws => t('Semua hukum', 'All laws', 'كل الأحكام');
  String tajwidMatchCount(int count) =>
      t('$count ayat cocok', '$count matching verses', '$count آية مطابقة');
  String tajwidMatchCountFiltered(int count, String law) => t(
    '$count ayat cocok · $law',
    '$count matching verses · $law',
    '$count آية مطابقة · $law',
  );
  String get tajwidClearFilter =>
      t('Hapus filter', 'Clear filter', 'مسح التصفية');
  String get tajwidPrevVerse =>
      t('Ayat sebelumnya', 'Previous verse', 'الآية السابقة');
  String get tajwidNextVerse =>
      t('Ayat berikutnya', 'Next verse', 'الآية التالية');
  String get tajwidPathVerse =>
      t('Jalur A · Ayat', 'Path A · Verse', 'المسار أ · الآية');
  String get tajwidPathLaw =>
      t('Jalur B · Hukum', 'Path B · Law', 'المسار ب · الحكم');
  String get tajwidEmptyScope => t(
    'Belum ada anotasi tajwid untuk pilihan ini. Cakupan anotasi ditambahkan '
        'bertahap; ayat tanpa anotasi tetap tampil bersih.',
    'No Tajwid annotations for this selection yet. Annotation coverage grows '
        'gradually; verses without annotations still display cleanly.',
    'لا توجد ملاحظات تجويد لهذا الاختيار بعد. يزداد التغطية تدريجيًا؛ '
        'والآيات بلا ملاحظات تظهر نظيفة.',
  );
  String tajwidEmptyScopeFiltered(String law, String surah) => t(
    'Tidak ada ayat berhukum $law pada $surah. Hapus filter atau pilih surah '
        'lain; ayat tanpa anotasi tetap tampil bersih.',
    'No verses with the $law law in $surah. Clear the filter or pick another '
        'surah; verses without annotations still display cleanly.',
    'لا توجد آيات بحكم $law في $surah. امسح التصفية أو اختر سورة أخرى؛ '
        'والآيات بلا ملاحظات تظهر نظيفة.',
  );
  String get tajwidThisSelection =>
      t('pilihan ini', 'this selection', 'هذا الاختيار');
  String get tajwidSelectVerse => t('Pilih Ayat', 'Select Verse', 'اختر الآية');
  String get tajwidSelectLaw =>
      t('Pilih Hukum Tajwid', 'Select Tajwid Law', 'اختر حكم التجويد');
  String get tajwidSelectRelatedVerse =>
      t('Pilih Ayat Terkait', 'Select Related Verse', 'اختر الآية المرتبطة');
  String get tajwidTestModeTitle =>
      t('Mode Tes Tajwid', 'Tajwid Test Mode', 'وضع اختبار التجويد');
  String get tajwidTestModeDesc => t(
    'Sembunyikan warna dan penjelasan hukum untuk menguji kepekaan bacaan.',
    'Hide colours and law explanations to test recitation sensitivity.',
    'أخفِ الألوان وشرح الأحكام لاختبار حساسية التلاوة.',
  );
  String get tajwidTestModeBadge => t('MODE TES', 'TEST MODE', 'وضع الاختبار');
  String tajwidReadingTip(String tip) =>
      t('Cara baca: $tip', 'How to recite: $tip', 'كيفية التلاوة: $tip');
  String get tajwidDetectedLaws => t(
    'Hukum terdeteksi pada ayat ini',
    'Laws detected in this verse',
    'الأحكام المكتشفة في هذه الآية',
  );
  String get tajwidTestHiddenNote => t(
    'Warna dan penjelasan hukum disembunyikan. Baca ayat, lalu matikan mode '
        'tes untuk memeriksa kaidah.',
    'Colours and law explanations are hidden. Recite the verse, then turn off '
        'test mode to check the rules.',
    'الألوان وشرح الأحكام مخفية. اقرأ الآية ثم أوقف وضع الاختبار للتحقق من '
        'القواعد.',
  );
  String get tajwidOpenInQuran => t(
    'Buka ayat ini di Deck Quran',
    'Open this verse in the Quran Deck',
    'افتح هذه الآية في رزمة القرآن',
  );
  String get tajwidQuizTitle => t(
    'Kuis Identifikasi Hukum',
    'Law Identification Quiz',
    'اختبار تحديد الحكم',
  );
  String get tajwidQuizSubtitle => t(
    'Maksimal 8 ayat · 4 opsi · warna dibuka setelah menjawab',
    'Up to 8 verses · 4 options · colours revealed after answering',
    'بحد أقصى 8 آيات · 4 خيارات · تُكشف الألوان بعد الإجابة',
  );
  String tajwidCorpusNoteFull(int examples, int juzCount) => t(
    '$examples contoh anotasi pada $juzCount juz. Hanya potongan yang '
        'dianotasi diberi warna; ayat lain tetap bersih.',
    '$examples annotation examples across $juzCount juz. Only annotated '
        'segments are coloured; other verses stay clean.',
    '$examples مثالًا لملاحظات التجويد في $juzCount جزءًا. الأجزاء المعلّمة فقط '
        'تُلوَّن؛ وبقية الآيات تبقى نظيفة.',
  );
  String tajwidCorpusNoteSample(int examples) => t(
    'Mode sampel: $examples bahan anotasi lokal. Korpus penuh tidak dapat '
        'dimuat pada perangkat ini.',
    'Sample mode: $examples local annotation items. The full corpus cannot be '
        'loaded on this device.',
    'وضع العينة: $examples مادة توضيحية محلية. لا يمكن تحميل المصحف الكامل على '
        'هذا الجهاز.',
  );
  String get tajwidExampleLink =>
      t('Contoh lain', 'Other examples', 'أمثلة أخرى');
  String tajwidSummary(String law) => _tajwidSummary(law);
  String tajwidReadingTipFor(String law) => _tajwidReadingTip(law);
  String _tajwidSummary(String law) {
    switch (law) {
      case 'Mad Thabi’i':
        return t(
          'Huruf mad dibaca panjang dua harakat',
          'A mad letter is lengthened by two counts',
          'حرف المد يُمد بمقدار حركتين',
        );
      case 'Mad Lazim':
        return t(
          'Huruf mad dibaca panjang sesuai kaidah mad lazim',
          'A mad letter is lengthened according to the mad lazim rule',
          'حرف المد يُمد وفق حكم المد اللازم',
        );
      case 'Mad Badal':
        return t(
          'Hamza bertemu huruf mad, dibaca panjang dua harakat',
          'A hamza meets a mad letter and is lengthened by two counts',
          'همزة تلتقي حرف مد فتُمد حركتين',
        );
      case 'Mad Munfasil':
        return t(
          'Mad di akhir kata bertemu hamza awal kata berikutnya, dibaca panjang',
          'A word-final mad meets the next word’s initial hamza and is lengthened',
          'مد في آخر الكلمة يلتقي همزة أول الكلمة التالية فيُمد',
        );
      case 'Ikhfa':
        return t(
          'Nun sukun bertemu huruf ikhfa, dibaca samar berdengung',
          'A silent nun meets an ikhfa letter and is read faintly with nasalisation',
          'نون ساكنة تلتقي حرف إخفاء فتُقرأ مخفاة مع غنة',
        );
      case 'Izhar Halqi':
        return t(
          'Nun sukun/tanwin bertemu huruf halqi, dibaca jelas tanpa dengung',
          'A silent nun/tanwin meets a throat letter and is read clearly without nasalisation',
          'نون ساكنة أو تنوين يلتقي حرف حلقي فيُقرأ واضحًا دون غنة',
        );
      case 'Ikhfa Syafawi':
        return t(
          'Mim sukun bertemu ba, dibaca samar berdengung',
          'A silent mim meets ba and is read faintly with nasalisation',
          'ميم ساكنة تلتقي الباء فتُقرأ مخفاة مع غنة',
        );
      case 'Ghunnah':
        return t(
          'Nun atau mim bertasydid dibaca berdengung',
          'A doubled nun or mim is read with nasalisation',
          'نون أو ميم مشددة تُقرأ بغنة',
        );
      case 'Idgham Bilaghunnah':
        return t(
          'Nun sukun bertemu lam/ra, dilebur tanpa dengung',
          'A silent nun meets lam/ra and merges without nasalisation',
          'نون ساكنة تلتقي اللام أو الراء فتُدغم دون غنة',
        );
      case 'Idgham Bighunnah':
        return t(
          'Nun sukun/tanwin bertemu ya/nun/mim/waw, dilebur berdengung',
          'A silent nun/tanwin meets ya/nun/mim/waw and merges with nasalisation',
          'نون ساكنة أو تنوين يلتقي الياء أو النون أو الميم أو الواو فيُدغم بغنة',
        );
      case 'Iqlab':
        return t(
          'Nun sukun/tanwin bertemu ba, dibaca menjadi mim berdengung',
          'A silent nun/tanwin meets ba and is read as a nasalised mim',
          'نون ساكنة أو تنوين يلتقي الباء فيُقرأ ميمًا بغنة',
        );
      default:
        return t(
          'Huruf qalqalah dibaca memantul',
          'A qalqalah letter is read with a bounce',
          'حرف القلقلة يُقرأ مقلقلًا',
        );
    }
  }

  String _tajwidReadingTip(String law) {
    switch (law) {
      case 'Mad Thabi’i':
        return t(
          'Baca dua harakat rata; jangan dipendekkan atau ditarik lebih dari dua.',
          'Hold an even two counts; do not shorten or stretch beyond two.',
          'امدد حركتين بالتساوي؛ لا تقصر ولا تزد على حركتين.',
        );
      case 'Mad Lazim':
        return t(
          'Baca enam harakat penuh dan tahan napas sampai huruf berikutnya.',
          'Hold the full six counts and sustain the breath to the next letter.',
          'امدد ست حركات كاملة واحبس النفس حتى الحرف التالي.',
        );
      case 'Mad Badal':
        return t(
          'Hamzah diikuti huruf mad dibaca dua harakat, bukan empat atau enam.',
          'A hamza followed by a mad letter takes two counts, not four or six.',
          'الهمزة المتبوعة بحرف مد تُمد حركتين لا أربعًا ولا ستًا.',
        );
      case 'Mad Munfasil':
        return t(
          'Panjangkan empat harakat karena mad bertemu hamzah di kata berikutnya.',
          'Lengthen four counts because the mad meets a hamza in the next word.',
          'امدد أربع حركات لأن المد يلتقي همزة في الكلمة التالية.',
        );
      case 'Ikhfa':
        return t(
          'Samarkan nun lalu dengungkan dua harakat tanpa menekan huruf berikutnya.',
          'Conceal the nun and nasalise two counts without pressing the next letter.',
          'أخفِ النون وأغنّ حركتين دون ضغط على الحرف التالي.',
        );
      case 'Izhar Halqi':
        return t(
          'Baca nun dengan jelas dari makhrajnya, tanpa dengung tambahan.',
          'Read the nun clearly from its articulation point, with no extra nasalisation.',
          'اقرأ النون واضحة من مخرجها دون غنة زائدة.',
        );
      case 'Ikhfa Syafawi':
        return t(
          'Rapatkan bibir untuk mim, lalu dengungkan samar sebelum huruf ba.',
          'Close the lips for the mim, then nasalise faintly before the ba.',
          'أطبق الشفتين للميم ثم أغنّ إخفاءً قبل الباء.',
        );
      case 'Ghunnah':
        return t(
          'Tahan dengung dua harakat pada nun atau mim yang bertasydid.',
          'Hold the nasalisation two counts on the doubled nun or mim.',
          'احبس الغنة حركتين في النون أو الميم المشددة.',
        );
      case 'Idgham Bilaghunnah':
        return t(
          'Leburkan nun ke lam atau ra tanpa dengung dan tanpa jeda.',
          'Merge the nun into lam or ra without nasalisation and without a pause.',
          'أدغم النون في اللام أو الراء دون غنة ودون وقف.',
        );
      case 'Idgham Bighunnah':
        return t(
          'Leburkan nun ke huruf berikutnya sambil menjaga dengung dua harakat.',
          'Merge the nun into the next letter while keeping two counts of nasalisation.',
          'أدغم النون في الحرف التالي مع حفظ غنة حركتين.',
        );
      case 'Iqlab':
        return t(
          'Ubah nun menjadi mim samar berdengung ketika bertemu huruf ba.',
          'Turn the nun into a faint nasalised mim when it meets ba.',
          'اقلب النون ميمًا مخفاة بغنة عند لقاء الباء.',
        );
      default:
        return t(
          'Pantulkan huruf qalqalah dengan ringan, tanpa menambah vokal.',
          'Bounce the qalqalah letter lightly, without adding a vowel.',
          'اقلقل حرف القلقلة بخفة دون إضافة حركة.',
        );
    }
  }

  String get tajwidQuizDone =>
      t('Kuis selesai', 'Quiz complete', 'اكتمل الاختبار');
  String tajwidQuizSummary(int correct, int total, int wrong) => t(
    '$correct dari $total benar · $wrong perlu diulang.',
    '$correct of $total correct · $wrong to review.',
    '$correct من $total صحيحة · $wrong تحتاج مراجعة.',
  );
  String get tajwidQuizAccuracy => t('Akurasi', 'Accuracy', 'الدقة');
  String tajwidQuizCorrectCount(int correct, int total) => t(
    '$correct / $total benar',
    '$correct / $total correct',
    '$correct / $total صحيحة',
  );
  String get tajwidQuizWrongStat =>
      t('Soal salah', 'Wrong answers', 'أسئلة خاطئة');
  String tajwidQuizWrongCount(int wrong) =>
      t('$wrong soal salah', '$wrong wrong answers', '$wrong أسئلة خاطئة');
  String tajwidQuizWrongTitle(int count) => t(
    'Soal yang perlu diulang ($count)',
    'Questions to review ($count)',
    'أسئلة تحتاج مراجعة ($count)',
  );
  String tajwidQuizQuestionRef(int number, String reference) => t(
    'Soal $number · $reference',
    'Question $number · $reference',
    'السؤال $number · $reference',
  );
  String tajwidQuizTargetAnswer(String target, String selected) => t(
    'Target: $target · Jawabanmu: $selected',
    'Target: $target · Your answer: $selected',
    'الهدف: $target · إجابتك: $selected',
  );
  String get tajwidReadingTipUnavailable => t(
    'Cara baca: belum tersedia',
    'How to recite: not available yet',
    'كيفية التلاوة: غير متاحة بعد',
  );
  String tajwidQuizRetryWrong(int count) => t(
    'Ulangi $count soal salah',
    'Repeat $count wrong questions',
    'أعد $count أسئلة خاطئة',
  );
  String get tajwidQuizRestart =>
      t('Ulangi Kuis', 'Repeat Quiz', 'أعد الاختبار');
  String get tajwidQuizBack => t(
    'Kembali ke Deck Tajwid',
    'Back to Tajwid Deck',
    'العودة إلى رزمة التجويد',
  );
  String get tajwidQuizUnavailable => t(
    'Soal kuis tidak tersedia.',
    'Quiz questions are unavailable.',
    'أسئلة الاختبار غير متاحة.',
  );
  String get tajwidQuizVerseMissing => t(
    'Ayat kuis tidak ditemukan.',
    'Quiz verse not found.',
    'آية الاختبار غير موجودة.',
  );
  String get tajwidQuizEyebrow =>
      t('KUIS TAJWID', 'TAJWID QUIZ', 'اختبار التجويد');
  String get tajwidQuizHeading =>
      t('Identifikasi Hukum', 'Identify the Law', 'تحديد الحكم');
  String tajwidQuizProgress(int index, int total) => t(
    'Soal $index / $total',
    'Question $index / $total',
    'السؤال $index / $total',
  );
  String tajwidQuizCorrectTally(int correct) =>
      t('$correct benar', '$correct correct', '$correct صحيحة');
  String get tajwidQuizHiddenNote => t(
    'Warna tajwid disembunyikan. Baca ayat, lalu pilih satu hukum yang paling '
        'tepat.',
    'Tajwid colours are hidden. Recite the verse, then pick the single most '
        'accurate law.',
    'ألوان التجويد مخفية. اقرأ الآية ثم اختر الحكم الأصح.',
  );
  String tajwidAnswerCorrect(String law) =>
      t('Benar — $law', 'Correct — $law', 'صحيح — $law');
  String tajwidAnswerWrong(String law) =>
      t('Belum tepat — $law', 'Not quite — $law', 'غير صحيح — $law');
  String get tajwidSeeResult => t('Lihat Hasil', 'See Results', 'عرض النتائج');
  String get tajwidNextQuestion =>
      t('Soal Berikutnya', 'Next Question', 'السؤال التالي');
  String get tajwidLawFilteredBy =>
      t('Difilter hukum', 'Filtered by law', 'مُصفّى حسب الحكم');
  String tajwidLawCount(String law, int segments) => t(
    '$law · $segments segmen',
    '$law · $segments segments',
    '$law · $segments مقطعًا',
  );
  String tajwidLawPosition(int current, int total) => t(
    'Ayat $current / $total',
    'Verse $current / $total',
    'الآية $current / $total',
  );
  String get tajwidNoVerses => t('Tidak ada ayat', 'No verses', 'لا توجد آيات');
  String get tajwidNoAnnotations => t(
    'Belum ada anotasi tajwid yang dapat dimuat.',
    'No Tajwid annotations could be loaded yet.',
    'لم يتم تحميل أي ملاحظات تجويد بعد.',
  );
  String get tajwidSampleFallback => t(
    'Korpus penuh tidak tersedia; anotasi memakai bahan sampel.',
    'Full corpus unavailable; annotations use sample material.',
    'المصحف الكامل غير متاح؛ تستخدم الملاحظات مادة العينة.',
  );
  String tajwidNoticeVerseNoAnnotation(String reference, String surah) => t(
    'Ayat $reference belum memiliki anotasi tajwid. Menampilkan ayat '
        'beranotasi pertama pada $surah.',
    'Verse $reference has no Tajwid annotation yet. Showing the first '
        'annotated verse in $surah.',
    'الآية $reference بلا ملاحظة تجويد بعد. يُعرض أول آية معلّمة في $surah.',
  );
  String tajwidNoticeIdNoAnnotation(String verseId) => t(
    'Ayat $verseId belum memiliki anotasi tajwid. Menampilkan ayat '
        'beranotasi pertama pada pilihan awal.',
    'Verse $verseId has no Tajwid annotation yet. Showing the first annotated '
        'verse in the initial selection.',
    'الآية $verseId بلا ملاحظة تجويد بعد. يُعرض أول آية معلّمة في الاختيار '
        'الأولي.',
  );
  String tajwidLawMarkerNote(String summary) => t(
    '$summary. Potongan berwarna pada ayat ini menandai hukum tersebut.',
    '$summary. The coloured segment in this verse marks that law.',
    '$summary. المقطع الملوّن في هذه الآية يدل على ذلك الحكم.',
  );
  String tajwidOtherExamples(String law) =>
      t('Contoh lain · $law', 'Other examples · $law', 'أمثلة أخرى · $law');
  String get tajwidOtherExamplesDesc => t(
    'Bandingkan penerapan hukum yang sama pada ayat berbeda.',
    'Compare the same law applied in different verses.',
    'قارن تطبيق الحكم نفسه في آيات مختلفة.',
  );
  String get tajwidNotEnoughVerses => t(
    'Belum ada cukup ayat satu-hukum untuk menyusun kuis.',
    'Not enough single-law verses to build a quiz yet.',
    'لا توجد آيات كافية بحكم واحد لإنشاء اختبار بعد.',
  );

  // ─── Pemutar audio Qari & latihan intip ──────────────────────────────
  String get audioLoading => t('Memuat…', 'Loading…', 'جارٍ التحميل…');
  String get audioStop => t('Hentikan', 'Stop', 'إيقاف');
  String get audioResume => t('Lanjutkan', 'Resume', 'متابعة');
  String get audioReplay => t('Putar Ulang', 'Replay', 'إعادة التشغيل');
  String get audioMissing =>
      t('Audio Belum Ada', 'Audio Not Available', 'الصوت غير متوفر');
  String get audioRetry => t('Coba Lagi', 'Try Again', 'إعادة المحاولة');
  String get audioListenQari =>
      t('Dengar Qari', 'Listen to Qari', 'استمع للقارئ');
  String tajwidQuickDetail(String law, String colorName) => t(
    'Tajwid Kilat · $law ($colorName)',
    'Tajwid Quick · $law ($colorName)',
    'التجويد السريع · $law ($colorName)',
  );
  String quranPeekContinuation(int remaining) => t(
    'Intip $remaining kata kelanjutan ayat',
    'Peek at $remaining remaining words',
    'اكشف $remaining كلمة متبقية من الآية',
  );
  String quranContinuationHidden(int remaining) => t(
    '••• $remaining kata · ketuk untuk intip',
    '••• $remaining words · tap to peek',
    '••• $remaining كلمة · اضغط للكشف',
  );
  String get recorderRecord =>
      t('Rekam Uji', 'Record Practice', 'سجّل التلاوة');
  String recorderStop(String elapsed) =>
      t('Berhenti · $elapsed', 'Stop · $elapsed', 'إيقاف · $elapsed');
  String get recorderSaved => t(
    'Rekaman tersimpan lokal di perangkat.',
    'Recording saved locally on this device.',
    'تم حفظ التسجيل محليًا على هذا الجهاز.',
  );
  String get recorderPlayTooltip =>
      t('Putar rekaman', 'Play recording', 'تشغيل التسجيل');
  String recorderFailed(String error) => t(
    'Gagal merekam: $error',
    'Failed to record: $error',
    'تعذّر التسجيل: $error',
  );
  String recorderStopFailed(String error) => t(
    'Gagal menghentikan rekaman: $error',
    'Failed to stop the recording: $error',
    'تعذّر إيقاف التسجيل: $error',
  );
  String recorderOpenFailed(String error) => t(
    'Rekaman tersimpan, tetapi gagal dibuka: $error',
    'Recording saved but could not be opened: $error',
    'تم حفظ التسجيل لكن تعذّر فتحه: $error',
  );
  String recorderPlayFailed(String error) => t(
    'Gagal memutar rekaman: $error',
    'Failed to play the recording: $error',
    'تعذّر تشغيل التسجيل: $error',
  );
  String quranWordHidden(int index) => t(
    'Kata ke-$index tersembunyi',
    'Word $index hidden',
    'الكلمة $index مخفية',
  );

  // ─── Hukum Tajwid: nama, warna & penjelasan (id/en/ar) ───────────────
  /// Nama 10 hukum Tajwid Model 6. Kunci sama dengan `TajwidLawConfig.key`.
  String tajwidLawName(String key) {
    switch (key) {
      case 'ikhfa':
        return t('Ikhfa Haqiqi', 'Ikhfa Haqiqi', 'إخفاء حقيقي');
      case 'qalqalah':
        return t('Qalqalah', 'Qalqalah', 'قلقلة');
      case 'idgham_bi':
        return t('Idgham Bighunnah', 'Idgham Bighunnah', 'إدغام بغنة');
      case 'idgham_bila':
        return t('Idgham Bilaghunnah', 'Idgham Bilaghunnah', 'إدغام بلا غنة');
      case 'iqlab':
        return t('Iqlab', 'Iqlab', 'إقلاب');
      case 'mad_thabii':
        return t('Mad Thabi’i / Asli', 'Mad Thabi’i / Asli', 'مد طبيعي');
      case 'mad_farqi':
        return t('Mad Far’i', 'Mad Far’i', 'مد فرعي');
      case 'izhar':
        return t('Izhar Halqi', 'Izhar Halqi', 'إظهار حلقي');
      case 'ghunnah':
        return t('Ghunnah Musyaddadah', 'Ghunnah Musyaddadah', 'غنة مشددة');
      case 'idgham_mimi':
        return t(
          'Idgham Mimi / Syafawi',
          'Idgham Mimi / Shafawi',
          'إدغام ميمي',
        );
      default:
        return key;
    }
  }

  /// Nama warna hukum pada legenda, Setelan, dan kuis.
  String tajwidColorName(String key) {
    switch (key) {
      case 'ikhfa':
        return t('Merah', 'Red', 'أحمر');
      case 'qalqalah':
        return t('Hijau', 'Green', 'أخضر');
      case 'idgham_bi':
        return t('Ungu', 'Purple', 'بنفسجي');
      case 'idgham_bila':
        return t('Abu Biru', 'Blue Grey', 'رمادي أزرق');
      case 'iqlab':
        return t('Biru Muda', 'Light Blue', 'أزرق فاتح');
      case 'mad_thabii':
        return t('Emas Hangat', 'Warm Gold', 'ذهبي دافئ');
      case 'mad_farqi':
        return t('Zaitun Emas', 'Golden Olive', 'زيتوني ذهبي');
      case 'izhar':
        return t('Tosca', 'Teal', 'فيروزي');
      case 'ghunnah':
        return t('Magenta', 'Magenta', 'أرجواني');
      case 'idgham_mimi':
        return t('Indigo', 'Indigo', 'نيلي');
      default:
        return key;
    }
  }

  /// Penjelasan cara baca untuk 10 hukum (sumber: `TajwidLawConfig`).
  String tajwidLawTip(String key) {
    switch (key) {
      case 'ikhfa':
        return t(
          'Nun sukun/tanwin dibaca samar mendekati huruf berikutnya disertai '
              'dengung 2 harakat.',
          'A silent nun/tanwin is read faintly toward the next letter with a '
              'two-count nasalisation.',
          'النون الساكنة أو التنوين تُقرأ مخفاة مع غنة بمقدار حركتين.',
        );
      case 'qalqalah':
        return t(
          'Huruf ق ط ب ج د yang bersukun atau diwaqafkan dipantulkan dengan '
              'jelas.',
          'The letters ق ط ب ج د, when silent or stopped upon, are bounced '
              'clearly.',
          'حروف ق ط ب ج د الساكنة أو الموقوف عليها تُقلقل بوضوح.',
        );
      case 'idgham_bi':
        return t(
          'Nun sukun/tanwin dilebur ke huruf ي ن م و disertai dengung 2 '
              'harakat.',
          'A silent nun/tanwin merges into ي ن م و with a two-count '
              'nasalisation.',
          'النون الساكنة أو التنوين تُدغم في ي ن م و مع غنة حركتين.',
        );
      case 'idgham_bila':
        return t(
          'Nun sukun/tanwin dilebur sempurna ke huruf ل atau ر tanpa dengung.',
          'A silent nun/tanwin merges fully into ل or ر without nasalisation.',
          'النون الساكنة أو التنوين تُدغم إدغامًا كاملًا في اللام أو الراء دون غنة.',
        );
      case 'iqlab':
        return t(
          'Nun sukun/tanwin bertemu huruf ب berubah menjadi bunyi mim ringan '
              'berdengung.',
          'A silent nun/tanwin meeting ب turns into a light nasalised mim '
              'sound.',
          'النون الساكنة أو التنوين عند الباء تُقلب ميمًا مخفاة بغنة.',
        );
      case 'mad_thabii':
        return t(
          'Huruf mad dipanjangkan 2 harakat secara alami.',
          'A mad letter is lengthened naturally by two counts.',
          'حرف المد يُمد حركتين بشكل طبيعي.',
        );
      case 'mad_farqi':
        return t(
          'Bacaan panjang turunan (4–6 harakat) karena bertemu hamzah, sukun, '
              'atau waqaf.',
          'A derived long recitation (4–6 counts) caused by hamzah, sukun, or '
              'a stop.',
          'مد فرعي (٤–٦ حركات) بسبب همزة أو سكون أو وقف.',
        );
      case 'izhar':
        return t(
          'Nun sukun/tanwin dibaca jelas tanpa dengung saat bertemu huruf '
              'tenggorokan.',
          'A silent nun/tanwin is read clearly without nasalisation before a '
              'throat letter.',
          'النون الساكنة أو التنوين تُقرأ واضحة دون غنة عند حروف الحلق.',
        );
      case 'ghunnah':
        return t(
          'Huruf مّ atau نّ bertasydid ditahan dengan dengung lembut selama 2 '
              'harakat.',
          'A doubled مّ or نّ is held with a soft two-count nasalisation.',
          'الميم أو النون المشددة تُغَنّ غنة لطيفة بمقدار حركتين.',
        );
      case 'idgham_mimi':
        return t(
          'Mim sukun bertemu huruf م atau ب dibaca melebur/samar dengan dengung '
              '2 harakat.',
          'A silent mim meeting م or ب merges/fades with a two-count '
              'nasalisation.',
          'الميم الساكنة عند الميم أو الباء تُدغم أو تُخفى مع غنة حركتين.',
        );
      default:
        return '';
    }
  }

  String tajwidLawTitle(String key) =>
      '${tajwidLawName(key)} (${tajwidColorName(key)})';

  // ─── Pemutar mini (ala Spotify) & lompat surah/ayat ──────────────────
  String get playerPlay => t('Putar', 'Play', 'تشغيل');
  String get playerPause => t('Jeda', 'Pause', 'إيقاف مؤقت');
  String get playerPrevAyah =>
      t('Ayat sebelumnya', 'Previous ayah', 'الآية السابقة');
  String get playerNextAyah =>
      t('Ayat berikutnya', 'Next ayah', 'الآية التالية');
  String get playerPrevSurah =>
      t('Surah sebelumnya', 'Previous surah', 'السورة السابقة');
  String get playerNextSurah =>
      t('Surah berikutnya', 'Next surah', 'السورة التالية');
  String get playerLoopAyah =>
      t('Ulang 1 ayat', 'Loop 1 ayah', 'تكرار آية واحدة');
  String get playerLoopAyahOn =>
      t('Loop 1 ayat aktif', 'Loop 1 ayah active', 'تكرار آية واحدة مفعّل');
  String get playerClose => t('Tutup pemutar', 'Close player', 'إغلاق المشغّل');
  String playerGapLabel(int seconds) {
    if (seconds <= 0) {
      return t('Jeda off', 'Gap off', 'بدون فاصل');
    }
    return t(
      'Jeda ${seconds.toString()}s',
      'Gap ${seconds.toString()}s',
      'فاصل ${seconds.toString()} ث',
    );
  }

  String playerGapWaiting(int seconds) {
    final String value = '$seconds';
    return t(
      'Jeda $value dtk — menyimak ulang…',
      'Gap ${value.toString()}s — review aloud…',
      'فاصل $value ث — راجع بصوتك…',
    );
  }

  String get playerStatusLoading =>
      t('Memuat audio…', 'Loading audio…', 'جارٍ تحميل التلاوة…');
  String get playerStatusPrefetching => t(
    'Menyiapkan ayat berikutnya…',
    'Preparing next ayah…',
    'جارٍ تجهيز الآية التالية…',
  );
  String get playerStatusFallback =>
      t('Sumber cadangan aktif', 'Fallback source active', 'مصدر بديل مفعّل');
  String get playerStatusSlowNetwork => t(
    'Jaringan lambat — audio mungkin terlambat',
    'Slow network — audio may lag',
    'شبكة بطيئة — قد يتأخر الصوت',
  );
  String get playerStatusStreaming =>
      t('Streaming online', 'Streaming online', 'بث مباشر عبر الإنترنت');
  String get playerNowPlaying =>
      t('Sedang diputar', 'Now playing', 'قيد التشغيل');
  String get mushafLastSurahCompleted => t(
    'Selesai — surah terakhir (114) sudah diputar sampai akhir.',
    'Finished — the last surah (114) has played to the end.',
    'انتهى — تم تشغيل السورة الأخيرة (114) حتى نهايتها.',
  );
  String playerSurahLabel(int surah, String name) =>
      t('Surah $surah · $name', 'Surah $surah · $name', 'سورة $surah · $name');

  // ─── Lanjut posisi terakhir & penanda ayat ───────────────────────────
  String get resumeLastPosition =>
      t('Lanjut posisi terakhir', 'Resume last position', 'متابعة آخر موضع');
  String get resumeLastPositionEmpty => t(
    'Belum ada posisi baca tersimpan.',
    'No saved reading position yet.',
    'لا يوجد موضع قراءة محفوظ بعد.',
  );
  String resumeLastPositionLabel(String reference) =>
      t('Kembali ke $reference', 'Back to $reference', 'العودة إلى $reference');
  String get bookmarkAction => t('Tandai ayat', 'Bookmark ayah', 'إضافة علامة');
  String get bookmarkRemove =>
      t('Hapus penanda', 'Remove bookmark', 'إزالة العلامة');
  String bookmarkAdded(String reference) => t(
    'Penanda $reference disimpan.',
    'Bookmark $reference saved.',
    'تم حفظ علامة $reference.',
  );
  String bookmarkRemoved(String reference) => t(
    'Penanda $reference dihapus.',
    'Bookmark $reference removed.',
    'تمت إزالة علامة $reference.',
  );
  String get bookmarkJump => t('Penanda', 'Bookmarks', 'العلامات');
  String get bookmarkEmpty => t(
    'Belum ada ayat ditandai.',
    'No bookmarked verses yet.',
    'لا توجد آيات معلّمة بعد.',
  );
  String get bookmarkTitle =>
      t('Penanda Ayat', 'Ayah Bookmarks', 'علامات الآيات');

  // ─── Ringkasan sesi baca / murojaah ─────────────────────────────────
  String get sessionSummary =>
      t('Ringkasan Sesi', 'Session Summary', 'ملخص الجلسة');
  String get sessionSummaryTitle =>
      t('Ringkasan Sesi Baca', 'Reading Session Summary', 'ملخص جلسة القراءة');
  String sessionSummaryVerses(int count) => t(
    '$count ayat unik dibaca/dimurojaah',
    '$count unique ayahs read/reviewed',
    '$count آية فريدة قُرئت أو روجعت',
  );
  String sessionSummarySurahs(int count) => t(
    '$count surah dikunjungi',
    '$count surahs visited',
    '$count سورة تمت زيارتها',
  );
  String sessionSummaryCurrent(String reference) => t(
    'Posisi sekarang: $reference',
    'Current position: $reference',
    'الموضع الحالي: $reference',
  );
  String get sessionNext => t(
    'Lanjut ke target berikutnya',
    'Continue to next target',
    'الانتقال إلى الهدف التالي',
  );
  String get sessionRepeatSurah =>
      t('Ulangi surah ini', 'Repeat this surah', 'إعادة هذه السورة');
  String get sessionLastTarget => t(
    'Sudah di akhir surah 114.',
    'Already at the end of surah 114.',
    'وصلت إلى نهاية السورة 114.',
  );
  String get sessionStartFresh => t(
    'Kembali ke ayat 1 surah ini dan mulai sesi baru.',
    'Back to ayah 1 of this surah and start a fresh session.',
    'العودة إلى الآية 1 من هذه السورة وبدء جلسة جديدة.',
  );

  String get mushafCorpusLoadFailed => t(
    'Korpus Quran tidak dapat dimuat.',
    'The Quran corpus could not be loaded.',
    'تعذّر تحميل مصحف القرآن.',
  );
  String mushafTajwidToggle(int active) => t(
    '● Tajwid ($active/10)',
    '● Tajwid ($active/10)',
    '● التجويد ($active/10)',
  );

  // ─── Mushaf: mode bahasa Arab ────────────────────────────────────
  String get mushafArabicOnlyNote => t(
    'Terjemahan disembunyikan karena bahasa aktif adalah Arab. Teks Uthmani '
        'ditampilkan bersih tanpa baris terjemahan.',
    'Translation is hidden because the active language is Arabic. The Uthmani '
        'text is shown cleanly without a translation line.',
    'الترجمة مخفية لأن اللغة النشطة هي العربية. يُعرض النص العثماني نظيفًا دون '
        'سطر ترجمة.',
  );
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
