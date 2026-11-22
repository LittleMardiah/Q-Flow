import '../../domain/entities/qflow_content.dart';

/// Korpus sampel Q-Flow (offline).
///
/// Cakupan: Juz 1 (Al-Fatihah, Al-Baqarah 1-5), Juz 30 (Al-Ikhlas),
/// 20 kosakata bertema, dan 4 bahan tajwid. Teks Arab memakai harakat;
/// terjemahan bahasa Indonesia menjadi fokus rilis awal.
///
/// Catatan kejujuran: ini BUKAN korpus 30 juz. Struktur data sudah siap
/// menerima korpus penuh tanpa mengubah layar/alur.
class QFlowCorpus {
  QFlowCorpus._();

  static const List<String> vocabularyCategories = <String>[
    'Semua',
    'Ibadah',
    'Waktu',
    'Tempat',
    'Sifat & Emosi',
    'Aktivitas',
    'Alam',
    'Kegiatan',
    'Percakapan',
    'Keluarga',
    'Benda',
  ];

  static const List<int> juzOptions = <int>[1, 30];

  static const List<QuranVerse> verses = <QuranVerse>[
    QuranVerse(
      id: 'fatihah-1',
      juz: 1,
      surah: 'Al-Fatihah',
      surahNumber: 1,
      ayah: 1,
      arabic: 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
      tajwidMarkup:
          'بِسْمِ اللَّهِ الرَّحْمَ[mad]ٰنِ[/mad] الرَّحِ[mad]يمِ[/mad]',
      translation: 'Dengan nama Allah Yang Maha Pengasih, Maha Penyayang.',
    ),
    QuranVerse(
      id: 'fatihah-2',
      juz: 1,
      surah: 'Al-Fatihah',
      surahNumber: 1,
      ayah: 2,
      arabic: 'الْحَمْدُ لِلَّهِ رَبِّ الْعَالَمِينَ',
      tajwidMarkup: 'الْحَمْدُ لِلَّهِ رَبِّ الْعَالَمِ[mad]ينَ[/mad]',
      translation: 'Segala puji bagi Allah, Tuhan seluruh alam.',
    ),
    QuranVerse(
      id: 'fatihah-3',
      juz: 1,
      surah: 'Al-Fatihah',
      surahNumber: 1,
      ayah: 3,
      arabic: 'الرَّحْمَٰنِ الرَّحِيمِ',
      tajwidMarkup: 'الرَّحْمَ[mad]ٰنِ[/mad] الرَّحِ[mad]يمِ[/mad]',
      translation: 'Yang Maha Pengasih, Maha Penyayang.',
    ),
    QuranVerse(
      id: 'fatihah-4',
      juz: 1,
      surah: 'Al-Fatihah',
      surahNumber: 1,
      ayah: 4,
      arabic: 'مَالِكِ يَوْمِ الدِّينِ',
      tajwidMarkup: 'مَالِكِ يَوْمِ الدِّ[mad]ينِ[/mad]',
      translation: 'Pemilik hari pembalasan.',
    ),
    QuranVerse(
      id: 'fatihah-5',
      juz: 1,
      surah: 'Al-Fatihah',
      surahNumber: 1,
      ayah: 5,
      arabic: 'إِيَّاكَ نَعْبُدُ وَإِيَّاكَ نَسْتَعِينُ',
      tajwidMarkup: 'إِيَّاكَ نَعْبُدُ وَإِيَّاكَ نَسْتَعِ[mad]ينُ[/mad]',
      translation:
          'Hanya kepada Engkau kami menyembah dan hanya kepada Engkau kami '
          'memohon pertolongan.',
    ),
    QuranVerse(
      id: 'fatihah-6',
      juz: 1,
      surah: 'Al-Fatihah',
      surahNumber: 1,
      ayah: 6,
      arabic: 'اهْدِنَا الصِّرَاطَ الْمُسْتَقِيمَ',
      tajwidMarkup: 'اهْدِنَا الصِّرَاطَ الْمُسْتَقِ[mad]يمَ[/mad]',
      translation: 'Tunjukilah kami jalan yang lurus.',
    ),
    QuranVerse(
      id: 'fatihah-7',
      juz: 1,
      surah: 'Al-Fatihah',
      surahNumber: 1,
      ayah: 7,
      arabic:
          'صِرَاطَ الَّذِينَ أَنْعَمْتَ عَلَيْهِمْ غَيْرِ الْمَغْضُوبِ '
          'عَلَيْهِمْ وَلَا الضَّالِّينَ',
      tajwidMarkup:
          'صِرَاطَ الَّذِينَ أَنْعَمْتَ عَلَيْهِمْ غَيْرِ الْمَغْضُوبِ '
          'عَلَيْهِمْ وَلَا الضَّا[mad]لِّينَ[/mad]',
      translation:
          '(yaitu) jalan orang-orang yang telah Engkau beri nikmat, bukan '
          '(jalan) mereka yang dimurkai dan bukan (pula jalan) mereka yang '
          'sesat.',
    ),
    QuranVerse(
      id: 'baqarah-1',
      juz: 1,
      surah: 'Al-Baqarah',
      surahNumber: 2,
      ayah: 1,
      arabic: 'الٓمٓ',
      tajwidMarkup: '[mad]الٓمٓ[/mad]',
      translation: 'Alif Lam Mim.',
    ),
    QuranVerse(
      id: 'baqarah-2',
      juz: 1,
      surah: 'Al-Baqarah',
      surahNumber: 2,
      ayah: 2,
      arabic: 'ذَٰلِكَ الْكِتَابُ لَا رَيْبَ ۛ فِيهِ ۛ هُدًى لِّلْمُتَّقِينَ',
      tajwidMarkup: 'ذَٰلِكَ الْكِتَابُ لَا رَيْبَ ۛ فِيهِ ۛ هُدًى لِّلْمُتَّقِ[mad]ينَ[/mad]',
      translation:
          'Kitab (Al-Qur’an) ini tidak ada keraguan padanya; petunjuk bagi '
          'mereka yang bertakwa.',
    ),
    QuranVerse(
      id: 'baqarah-3',
      juz: 1,
      surah: 'Al-Baqarah',
      surahNumber: 2,
      ayah: 3,
      arabic:
          'الَّذِينَ يُؤْمِنُونَ بِالْغَيْبِ وَيُقِيمُونَ الصَّلَاةَ وَمِمَّا '
          'رَزَقْنَاهُمْ يُنفِقُونَ',
      tajwidMarkup:
          'الَّذِينَ يُؤْمِنُونَ بِالْغَيْبِ وَيُقِيمُونَ الصَّلَاةَ '
          'وَمِ[ghunnah]مَّا[/ghunnah] رَزَ[qalqalah]قْ[/qalqalah]نَاهُمْ '
          'يُ[ikhfa]نفِ[/ikhfa]قُونَ',
      translation:
          '(yaitu) mereka yang beriman kepada yang gaib, melaksanakan salat, '
          'dan menginfakkan sebagian rezeki yang Kami berikan kepada mereka.',
    ),
    QuranVerse(
      id: 'baqarah-4',
      juz: 1,
      surah: 'Al-Baqarah',
      surahNumber: 2,
      ayah: 4,
      arabic:
          'وَالَّذِينَ يُؤْمِنُونَ بِمَا أُنزِلَ إِلَيْكَ وَمَا أُنزِلَ مِن '
          'قَبْلِكَ وَبِالْآخِرَةِ هُمْ يُوقِنُونَ',
      tajwidMarkup:
          'وَالَّذِينَ يُؤْمِنُونَ بِمَا أُ[ikhfa]نزِ[/ikhfa]لَ إِلَيْكَ '
          'وَمَا أُ[ikhfa]نزِ[/ikhfa]لَ مِ[ikhfa]ن قَ[/ikhfa]بْلِكَ '
          'وَبِالْآخِرَةِ هُمْ يُوقِنُونَ',
      translation:
          'dan mereka yang beriman kepada (Al-Qur’an) yang diturunkan '
          'kepadamu (Muhammad) dan (kitab-kitab) yang telah diturunkan '
          'sebelum engkau, dan mereka yakin akan adanya akhirat.',
    ),
    QuranVerse(
      id: 'baqarah-5',
      juz: 1,
      surah: 'Al-Baqarah',
      surahNumber: 2,
      ayah: 5,
      arabic:
          'أُولَٰئِكَ عَلَىٰ هُدًى مِّن رَّبِّهِمْ ۖ وَأُولَٰئِكَ هُمُ '
          'الْمُفْلِحُونَ',
      tajwidMarkup:
          'أُولَٰئِكَ عَلَىٰ هُدًى مِّ[idgham]ن رَّ[/idgham]بِّهِمْ ۖ '
          'وَأُولَٰئِكَ هُمُ الْمُفْلِحُونَ',
      translation:
          'Merekalah yang mendapat petunjuk dari Tuhannya, dan mereka itulah '
          'orang-orang yang beruntung.',
    ),
    QuranVerse(
      id: 'ikhlas-1',
      juz: 30,
      surah: 'Al-Ikhlas',
      surahNumber: 112,
      ayah: 1,
      arabic: 'قُلْ هُوَ اللَّهُ أَحَدٌ',
      tajwidMarkup: 'قُلْ هُوَ اللَّهُ أَحَ[qalqalah]دٌ[/qalqalah]',
      translation: 'Katakanlah (Muhammad), “Dialah Allah, Yang Maha Esa.”',
    ),
    QuranVerse(
      id: 'ikhlas-2',
      juz: 30,
      surah: 'Al-Ikhlas',
      surahNumber: 112,
      ayah: 2,
      arabic: 'اللَّهُ الصَّمَدُ',
      translation: 'Allah tempat meminta segala sesuatu.',
    ),
    QuranVerse(
      id: 'ikhlas-3',
      juz: 30,
      surah: 'Al-Ikhlas',
      surahNumber: 112,
      ayah: 3,
      arabic: 'لَمْ يَلِدْ وَلَمْ يُولَدْ',
      tajwidMarkup: 'لَمْ يَلِ[qalqalah]دْ[/qalqalah] وَلَمْ يُولَ[qalqalah]دْ[/qalqalah]',
      translation: '(Allah) tidak beranak dan tidak pula diperanakkan.',
    ),
    QuranVerse(
      id: 'ikhlas-4',
      juz: 30,
      surah: 'Al-Ikhlas',
      surahNumber: 112,
      ayah: 4,
      arabic: 'وَلَمْ يَكُن لَّهُ كُفُوًا أَحَدٌ',
      tajwidMarkup: 'وَلَمْ يَكُ[idgham]ن لَّ[/idgham]هُ كُفُوًا أَحَ[qalqalah]دٌ[/qalqalah]',
      translation: 'dan tidak ada sesuatu yang setara dengan Dia.',
    ),
  ];

  static const List<VocabularyItem> vocabulary = <VocabularyItem>[
    VocabularyItem(
      id: 'vocab-1',
      word: 'Belajar',
      arabic: 'يَتَعَلَّمُ / تَعَلُّمٌ',
      category: 'Kegiatan',
      exampleArabic: 'أُحِبُّ أَنْ أَتَعَلَّمَ اللُّغَةَ الْعَرَبِيَّةَ',
      exampleTranslation: 'Saya suka belajar bahasa Arab.',
    ),
    VocabularyItem(
      id: 'vocab-2',
      word: 'Membaca',
      arabic: 'يَقْرَأُ / قِرَاءَةٌ',
      category: 'Kegiatan',
      exampleArabic: 'أَقْرَأُ الْقُرْآنَ كُلَّ يَوْمٍ',
      exampleTranslation: 'Saya membaca Al-Qur’an setiap hari.',
    ),
    VocabularyItem(
      id: 'vocab-3',
      word: 'Menulis',
      arabic: 'يَكْتُبُ / كِتَابَةٌ',
      category: 'Kegiatan',
      exampleArabic: 'أَكْتُبُ الدَّرْسَ بِالْقَلَمِ',
      exampleTranslation: 'Saya menulis pelajaran dengan pena.',
    ),
    VocabularyItem(
      id: 'vocab-4',
      word: 'Berenang',
      arabic: 'يَسْبَحُ / سِبَاحَةٌ',
      category: 'Kegiatan',
      exampleArabic: 'يَسْبَحُ الْوَلَدُ فِي النَّهْرِ',
      exampleTranslation: 'Anak itu berenang di sungai.',
    ),
    VocabularyItem(
      id: 'vocab-5',
      word: 'Bekerja',
      arabic: 'يَعْمَلُ / عَمَلٌ',
      category: 'Kegiatan',
      exampleArabic: 'يَعْمَلُ أَبِي فِي الْمَكْتَبِ',
      exampleTranslation: 'Ayah saya bekerja di kantor.',
    ),
    VocabularyItem(
      id: 'vocab-6',
      word: 'Assalamu’alaikum',
      arabic: 'السَّلَامُ عَلَيْكُمْ',
      category: 'Percakapan',
      exampleArabic: 'السَّلَامُ عَلَيْكُمْ وَرَحْمَةُ اللَّهِ',
      exampleTranslation: 'Semoga keselamatan dan rahmat Allah atas kalian.',
    ),
    VocabularyItem(
      id: 'vocab-7',
      word: 'Apa kabar?',
      arabic: 'كَيْفَ حَالُكَ؟',
      category: 'Percakapan',
      exampleArabic: 'كَيْفَ حَالُكَ الْيَوْمَ؟',
      exampleTranslation: 'Bagaimana kabarmu hari ini?',
    ),
    VocabularyItem(
      id: 'vocab-8',
      word: 'Terima kasih',
      arabic: 'شُكْرًا',
      category: 'Percakapan',
      exampleArabic: 'شُكْرًا عَلَى مُسَاعَدَتِكَ',
      exampleTranslation: 'Terima kasih atas bantuanmu.',
    ),
    VocabularyItem(
      id: 'vocab-9',
      word: 'Maaf',
      arabic: 'عَفْوًا',
      category: 'Percakapan',
      exampleArabic: 'عَفْوًا، لَمْ أَفْهَمْ',
      exampleTranslation: 'Maaf, saya belum paham.',
    ),
    VocabularyItem(
      id: 'vocab-10',
      word: 'Selamat pagi',
      arabic: 'صَبَاحُ الْخَيْرِ',
      category: 'Percakapan',
      exampleArabic: 'صَبَاحُ الْخَيْرِ يَا أُسْتَاذُ',
      exampleTranslation: 'Selamat pagi, wahai guru.',
    ),
    VocabularyItem(
      id: 'vocab-11',
      word: 'Ayah',
      arabic: 'أَبٌ',
      category: 'Keluarga',
      exampleArabic: 'أَبِي وَأُمِّي فِي الْبَيْتِ',
      exampleTranslation: 'Ayahku dan ibuku di rumah.',
    ),
    VocabularyItem(
      id: 'vocab-12',
      word: 'Ibu',
      arabic: 'أُمٌّ',
      category: 'Keluarga',
      exampleArabic: 'أُمِّي تُحِبُّ الْقِرَاءَةَ',
      exampleTranslation: 'Ibuku suka membaca.',
    ),
    VocabularyItem(
      id: 'vocab-13',
      word: 'Anak laki-laki',
      arabic: 'اِبْنٌ',
      category: 'Keluarga',
      exampleArabic: 'هَذَا اِبْنِي',
      exampleTranslation: 'Ini anak laki-laki saya.',
    ),
    VocabularyItem(
      id: 'vocab-14',
      word: 'Anak perempuan',
      arabic: 'بِنْتٌ',
      category: 'Keluarga',
      exampleArabic: 'هَذِهِ بِنْتِي',
      exampleTranslation: 'Ini anak perempuan saya.',
    ),
    VocabularyItem(
      id: 'vocab-15',
      word: 'Keluarga',
      arabic: 'أُسْرَةٌ',
      category: 'Keluarga',
      exampleArabic: 'أُسْرَتِي صَغِيرَةٌ وَسَعِيدَةٌ',
      exampleTranslation: 'Keluarga saya kecil dan bahagia.',
    ),
    VocabularyItem(
      id: 'vocab-16',
      word: 'Buku',
      arabic: 'كِتَابٌ',
      category: 'Benda',
      exampleArabic: 'هَذَا كِتَابٌ مُفِيدٌ',
      exampleTranslation: 'Ini adalah buku yang bermanfaat.',
    ),
    VocabularyItem(
      id: 'vocab-17',
      word: 'Pena',
      arabic: 'قَلَمٌ',
      category: 'Benda',
      exampleArabic: 'الْقَلَمُ عَلَى الْمَكْتَبِ',
      exampleTranslation: 'Pena itu di atas meja.',
    ),
    VocabularyItem(
      id: 'vocab-18',
      word: 'Meja',
      arabic: 'مَكْتَبٌ',
      category: 'Benda',
      exampleArabic: 'الْكِتَابُ عَلَى الْمَكْتَبِ',
      exampleTranslation: 'Buku itu di atas meja.',
    ),
    VocabularyItem(
      id: 'vocab-19',
      word: 'Pintu',
      arabic: 'بَابٌ',
      category: 'Benda',
      exampleArabic: 'الْبَابُ مَفْتُوحٌ',
      exampleTranslation: 'Pintu itu terbuka.',
    ),
    VocabularyItem(
      id: 'vocab-20',
      word: 'Lampu',
      arabic: 'مِصْبَاحٌ',
      category: 'Benda',
      exampleArabic: 'الْمِصْبَاحُ فِي الْغُرْفَةِ',
      exampleTranslation: 'Lampu itu di kamar.',
    ),
    // Batch 2 (2026-11-22): 60 kosakata baru, 10 per kategori.
    VocabularyItem(
      id: 'vocab-21',
      word: 'Shalat',
      arabic: 'صَلَاةٌ',
      category: 'Ibadah',
      exampleArabic: 'أُصَلِّي الصَّلَوَاتِ الْخَمْسَ',
      exampleTranslation: 'Saya mendirikan shalat lima waktu.',
    ),
    VocabularyItem(
      id: 'vocab-22',
      word: 'Wudhu',
      arabic: 'وُضُوءٌ',
      category: 'Ibadah',
      exampleArabic: 'أَتَوَضَّأُ قَبْلَ الصَّلَاةِ',
      exampleTranslation: 'Saya berwudhu sebelum shalat.',
    ),
    VocabularyItem(
      id: 'vocab-23',
      word: 'Puasa',
      arabic: 'صِيَامٌ',
      category: 'Ibadah',
      exampleArabic: 'أَصُومُ فِي شَهْرِ رَمَضَانَ',
      exampleTranslation: 'Saya berpuasa di bulan Ramadhan.',
    ),
    VocabularyItem(
      id: 'vocab-24',
      word: 'Zakat',
      arabic: 'زَكَاةٌ',
      category: 'Ibadah',
      exampleArabic: 'أُخْرِجُ الزَّكَاةَ لِلْفُقَرَاءِ',
      exampleTranslation: 'Saya mengeluarkan zakat untuk orang miskin.',
    ),
    VocabularyItem(
      id: 'vocab-25',
      word: 'Haji',
      arabic: 'حَجٌّ',
      category: 'Ibadah',
      exampleArabic: 'أَدْعُو أَنْ أَحُجَّ إِلَى مَكَّةَ',
      exampleTranslation: 'Saya berdoa agar dapat berhaji ke Makkah.',
    ),
    VocabularyItem(
      id: 'vocab-26',
      word: 'Doa',
      arabic: 'دُعَاءٌ',
      category: 'Ibadah',
      exampleArabic: 'أَدْعُو اللَّهَ كُلَّ يَوْمٍ',
      exampleTranslation: 'Saya berdoa kepada Allah setiap hari.',
    ),
    VocabularyItem(
      id: 'vocab-27',
      word: 'Masjid',
      arabic: 'مَسْجِدٌ',
      category: 'Ibadah',
      exampleArabic: 'نَذْهَبُ إِلَى الْمَسْجِدِ مَعًا',
      exampleTranslation: 'Kami pergi ke masjid bersama.',
    ),
    VocabularyItem(
      id: 'vocab-28',
      word: 'Imam',
      arabic: 'إِمَامٌ',
      category: 'Ibadah',
      exampleArabic: 'الْإِمَامُ يَقْرَأُ الْقُرْآنَ',
      exampleTranslation: 'Imam membaca Al-Qur’an.',
    ),
    VocabularyItem(
      id: 'vocab-29',
      word: 'Adzan',
      arabic: 'أَذَانٌ',
      category: 'Ibadah',
      exampleArabic: 'سَمِعْتُ الْأَذَانَ عِنْدَ الْمَسْجِدِ',
      exampleTranslation: 'Saya mendengar adzan di dekat masjid.',
    ),
    VocabularyItem(
      id: 'vocab-30',
      word: 'Sedekah',
      arabic: 'صَدَقَةٌ',
      category: 'Ibadah',
      exampleArabic: 'نُقَدِّمُ صَدَقَةً لِلْمُحْتَاجِينَ',
      exampleTranslation: 'Kami memberikan sedekah kepada yang membutuhkan.',
    ),
    VocabularyItem(
      id: 'vocab-31',
      word: 'Hari',
      arabic: 'يَوْمٌ',
      category: 'Waktu',
      exampleArabic: 'هَذَا يَوْمٌ جَمِيلٌ',
      exampleTranslation: 'Ini hari yang indah.',
    ),
    VocabularyItem(
      id: 'vocab-32',
      word: 'Malam',
      arabic: 'لَيْلٌ',
      category: 'Waktu',
      exampleArabic: 'أَقْرَأُ الْكِتَابَ فِي اللَّيْلِ',
      exampleTranslation: 'Saya membaca buku pada malam hari.',
    ),
    VocabularyItem(
      id: 'vocab-33',
      word: 'Pagi',
      arabic: 'صَبَاحٌ',
      category: 'Waktu',
      exampleArabic: 'أَشْرَبُ الْقَهْوَةَ فِي الصَّبَاحِ',
      exampleTranslation: 'Saya minum kopi pada pagi hari.',
    ),
    VocabularyItem(
      id: 'vocab-34',
      word: 'Siang',
      arabic: 'نَهَارٌ',
      category: 'Waktu',
      exampleArabic: 'أَعْمَلُ فِي النَّهَارِ',
      exampleTranslation: 'Saya bekerja pada siang hari.',
    ),
    VocabularyItem(
      id: 'vocab-35',
      word: 'Sore',
      arabic: 'عَصْرٌ',
      category: 'Waktu',
      exampleArabic: 'نَتَمَشَّى فِي الْعَصْرِ',
      exampleTranslation: 'Kami berjalan-jalan pada sore hari.',
    ),
    VocabularyItem(
      id: 'vocab-36',
      word: 'Minggu',
      arabic: 'أُسْبُوعٌ',
      category: 'Waktu',
      exampleArabic: 'سَأُسَافِرُ بَعْدَ أُسْبُوعٍ',
      exampleTranslation: 'Saya akan bepergian setelah satu minggu.',
    ),
    VocabularyItem(
      id: 'vocab-37',
      word: 'Bulan',
      arabic: 'شَهْرٌ',
      category: 'Waktu',
      exampleArabic: 'هَذَا شَهْرُ رَمَضَانَ',
      exampleTranslation: 'Ini bulan Ramadhan.',
    ),
    VocabularyItem(
      id: 'vocab-38',
      word: 'Tahun',
      arabic: 'سَنَةٌ',
      category: 'Waktu',
      exampleArabic: 'أَدْرُسُ الْعَرَبِيَّةَ كُلَّ سَنَةٍ',
      exampleTranslation: 'Saya belajar bahasa Arab setiap tahun.',
    ),
    VocabularyItem(
      id: 'vocab-39',
      word: 'Sekarang',
      arabic: 'الْآنَ',
      category: 'Waktu',
      exampleArabic: 'أَنَا مَشْغُولٌ الْآنَ',
      exampleTranslation: 'Saya sibuk sekarang.',
    ),
    VocabularyItem(
      id: 'vocab-40',
      word: 'Besok',
      arabic: 'غَدًا',
      category: 'Waktu',
      exampleArabic: 'سَنَلْتَقِي غَدًا',
      exampleTranslation: 'Kita akan bertemu besok.',
    ),
    VocabularyItem(
      id: 'vocab-41',
      word: 'Rumah',
      arabic: 'بَيْتٌ',
      category: 'Tempat',
      exampleArabic: 'بَيْتِي قَرِيبٌ مِنَ الْمَسْجِدِ',
      exampleTranslation: 'Rumah saya dekat masjid.',
    ),
    VocabularyItem(
      id: 'vocab-42',
      word: 'Sekolah',
      arabic: 'مَدْرَسَةٌ',
      category: 'Tempat',
      exampleArabic: 'أَذْهَبُ إِلَى الْمَدْرَسَةِ',
      exampleTranslation: 'Saya pergi ke sekolah.',
    ),
    VocabularyItem(
      id: 'vocab-43',
      word: 'Pasar',
      arabic: 'سُوقٌ',
      category: 'Tempat',
      exampleArabic: 'نَشْتَرِي الْفَاكِهَةَ فِي السُّوقِ',
      exampleTranslation: 'Kami membeli buah di pasar.',
    ),
    VocabularyItem(
      id: 'vocab-44',
      word: 'Tempat kerja',
      arabic: 'مَكَانُ الْعَمَلِ',
      category: 'Tempat',
      exampleArabic: 'أَعْمَلُ فِي مَكَانٍ قَرِيبٍ',
      exampleTranslation: 'Saya bekerja di tempat yang dekat.',
    ),
    VocabularyItem(
      id: 'vocab-45',
      word: 'Jalan',
      arabic: 'طَرِيقٌ',
      category: 'Tempat',
      exampleArabic: 'الطَّرِيقُ إِلَى السُّوقِ طَوِيلٌ',
      exampleTranslation: 'Jalan ke pasar itu panjang.',
    ),
    VocabularyItem(
      id: 'vocab-46',
      word: 'Kota',
      arabic: 'مَدِينَةٌ',
      category: 'Tempat',
      exampleArabic: 'مَدِينَةُ الْقَاهِرَةِ كَبِيرَةٌ',
      exampleTranslation: 'Kota Kairo itu besar.',
    ),
    VocabularyItem(
      id: 'vocab-47',
      word: 'Desa',
      arabic: 'قَرْيَةٌ',
      category: 'Tempat',
      exampleArabic: 'جَدِّي يَسْكُنُ فِي قَرْيَةٍ صَغِيرَةٍ',
      exampleTranslation: 'Kakek saya tinggal di desa kecil.',
    ),
    VocabularyItem(
      id: 'vocab-48',
      word: 'Perpustakaan',
      arabic: 'مَكْتَبَةٌ',
      category: 'Tempat',
      exampleArabic: 'أَقْرَأُ فِي الْمَكْتَبَةِ',
      exampleTranslation: 'Saya membaca di perpustakaan.',
    ),
    VocabularyItem(
      id: 'vocab-49',
      word: 'Taman',
      arabic: 'حَدِيقَةٌ',
      category: 'Tempat',
      exampleArabic: 'نَلْعَبُ فِي الْحَدِيقَةِ',
      exampleTranslation: 'Kami bermain di taman.',
    ),
    VocabularyItem(
      id: 'vocab-50',
      word: 'Kamar',
      arabic: 'غُرْفَةٌ',
      category: 'Tempat',
      exampleArabic: 'غُرْفَتِي نَظِيفَةٌ',
      exampleTranslation: 'Kamar saya bersih.',
    ),
    VocabularyItem(
      id: 'vocab-51',
      word: 'Bahagia',
      arabic: 'سَعِيدٌ',
      category: 'Sifat & Emosi',
      exampleArabic: 'أَنَا سَعِيدٌ بِنَجَاحِي',
      exampleTranslation: 'Saya bahagia dengan keberhasilan saya.',
    ),
    VocabularyItem(
      id: 'vocab-52',
      word: 'Sedih',
      arabic: 'حَزِينٌ',
      category: 'Sifat & Emosi',
      exampleArabic: 'هُوَ حَزِينٌ لِفِرَاقِ صَدِيقِهِ',
      exampleTranslation: 'Dia sedih karena berpisah dengan temannya.',
    ),
    VocabularyItem(
      id: 'vocab-53',
      word: 'Marah',
      arabic: 'غَاضِبٌ',
      category: 'Sifat & Emosi',
      exampleArabic: 'لَا تَكُنْ غَاضِبًا مِنِّي',
      exampleTranslation: 'Jangan marah kepadaku.',
    ),
    VocabularyItem(
      id: 'vocab-54',
      word: 'Takut',
      arabic: 'خَائِفٌ',
      category: 'Sifat & Emosi',
      exampleArabic: 'الطِّفْلُ خَائِفٌ مِنَ الظَّلَامِ',
      exampleTranslation: 'Anak itu takut gelap.',
    ),
    VocabularyItem(
      id: 'vocab-55',
      word: 'Lelah',
      arabic: 'مُتْعَبٌ',
      category: 'Sifat & Emosi',
      exampleArabic: 'أَنَا مُتْعَبٌ بَعْدَ الْعَمَلِ',
      exampleTranslation: 'Saya lelah setelah bekerja.',
    ),
    VocabularyItem(
      id: 'vocab-56',
      word: 'Rajin',
      arabic: 'مُجْتَهِدٌ',
      category: 'Sifat & Emosi',
      exampleArabic: 'الطَّالِبُ الْمُجْتَهِدُ يَنْجَحُ',
      exampleTranslation: 'Siswa yang rajin akan berhasil.',
    ),
    VocabularyItem(
      id: 'vocab-57',
      word: 'Sabar',
      arabic: 'صَابِرٌ',
      category: 'Sifat & Emosi',
      exampleArabic: 'كُنْ صَابِرًا فِي الشِّدَّةِ',
      exampleTranslation: 'Bersabarlah dalam kesulitan.',
    ),
    VocabularyItem(
      id: 'vocab-58',
      word: 'Jujur',
      arabic: 'صَادِقٌ',
      category: 'Sifat & Emosi',
      exampleArabic: 'الصَّادِقُ يُحِبُّهُ النَّاسُ',
      exampleTranslation: 'Orang jujur dicintai manusia.',
    ),
    VocabularyItem(
      id: 'vocab-59',
      word: 'Baik',
      arabic: 'طَيِّبٌ',
      category: 'Sifat & Emosi',
      exampleArabic: 'هَذَا رَجُلٌ طَيِّبٌ',
      exampleTranslation: 'Ini orang yang baik.',
    ),
    VocabularyItem(
      id: 'vocab-60',
      word: 'Tenang',
      arabic: 'هَادِئٌ',
      category: 'Sifat & Emosi',
      exampleArabic: 'الْمَكَانُ هَادِئٌ جِدًّا',
      exampleTranslation: 'Tempat ini sangat tenang.',
    ),
    VocabularyItem(
      id: 'vocab-61',
      word: 'Makan',
      arabic: 'يَأْكُلُ / أَكْلٌ',
      category: 'Aktivitas',
      exampleArabic: 'نَأْكُلُ الْفَاكِهَةَ مَعًا',
      exampleTranslation: 'Kami makan buah bersama.',
    ),
    VocabularyItem(
      id: 'vocab-62',
      word: 'Minum',
      arabic: 'يَشْرَبُ / شُرْبٌ',
      category: 'Aktivitas',
      exampleArabic: 'أَشْرَبُ الْمَاءَ كَثِيرًا',
      exampleTranslation: 'Saya minum banyak air.',
    ),
    VocabularyItem(
      id: 'vocab-63',
      word: 'Tidur',
      arabic: 'يَنَامُ / نَوْمٌ',
      category: 'Aktivitas',
      exampleArabic: 'أَنَامُ مُبَكِّرًا كُلَّ لَيْلَةٍ',
      exampleTranslation: 'Saya tidur lebih awal setiap malam.',
    ),
    VocabularyItem(
      id: 'vocab-64',
      word: 'Berjalan',
      arabic: 'يَمْشِي / مَشْيٌ',
      category: 'Aktivitas',
      exampleArabic: 'أَمْشِي إِلَى الْمَسْجِدِ',
      exampleTranslation: 'Saya berjalan ke masjid.',
    ),
    VocabularyItem(
      id: 'vocab-65',
      word: 'Berlari',
      arabic: 'يَجْرِي / جَرْيٌ',
      category: 'Aktivitas',
      exampleArabic: 'يَجْرِي الْأَطْفَالُ فِي الْحَدِيقَةِ',
      exampleTranslation: 'Anak-anak berlari di taman.',
    ),
    VocabularyItem(
      id: 'vocab-66',
      word: 'Berbicara',
      arabic: 'يَتَكَلَّمُ / كَلَامٌ',
      category: 'Aktivitas',
      exampleArabic: 'يَتَكَلَّمُ الْأُسْتَاذُ بِوُضُوحٍ',
      exampleTranslation: 'Guru berbicara dengan jelas.',
    ),
    VocabularyItem(
      id: 'vocab-67',
      word: 'Mendengar',
      arabic: 'يَسْمَعُ / سَمَاعٌ',
      category: 'Aktivitas',
      exampleArabic: 'أَسْمَعُ الْقُرْآنَ فِي الصَّبَاحِ',
      exampleTranslation: 'Saya mendengar Al-Qur’an pada pagi hari.',
    ),
    VocabularyItem(
      id: 'vocab-68',
      word: 'Melihat',
      arabic: 'يَرَى / رُؤْيَةٌ',
      category: 'Aktivitas',
      exampleArabic: 'أَرَى الْجِبَالَ مِنْ نَافِذَتِي',
      exampleTranslation: 'Saya melihat gunung dari jendela saya.',
    ),
    VocabularyItem(
      id: 'vocab-69',
      word: 'Membantu',
      arabic: 'يُسَاعِدُ / مُسَاعَدَةٌ',
      category: 'Aktivitas',
      exampleArabic: 'أُسَاعِدُ أُمِّي فِي الْبَيْتِ',
      exampleTranslation: 'Saya membantu ibu di rumah.',
    ),
    VocabularyItem(
      id: 'vocab-70',
      word: 'Bermain',
      arabic: 'يَلْعَبُ / لَعِبٌ',
      category: 'Aktivitas',
      exampleArabic: 'يَلْعَبُ الْأَوْلَادُ بِالْكُرَةِ',
      exampleTranslation: 'Anak-anak bermain bola.',
    ),
    VocabularyItem(
      id: 'vocab-71',
      word: 'Langit',
      arabic: 'سَمَاءٌ',
      category: 'Alam',
      exampleArabic: 'السَّمَاءُ زَرْقَاءُ الْيَوْمَ',
      exampleTranslation: 'Langit biru hari ini.',
    ),
    VocabularyItem(
      id: 'vocab-72',
      word: 'Bumi',
      arabic: 'أَرْضٌ',
      category: 'Alam',
      exampleArabic: 'الْأَرْضُ وَاسِعَةٌ',
      exampleTranslation: 'Bumi itu luas.',
    ),
    VocabularyItem(
      id: 'vocab-73',
      word: 'Matahari',
      arabic: 'شَمْسٌ',
      category: 'Alam',
      exampleArabic: 'الشَّمْسُ تُشْرِقُ فِي الشَّرْقِ',
      exampleTranslation: 'Matahari terbit di timur.',
    ),
    VocabularyItem(
      id: 'vocab-74',
      word: 'Bulan (satelit)',
      arabic: 'قَمَرٌ',
      category: 'Alam',
      exampleArabic: 'الْقَمَرُ مُنِيرٌ فِي اللَّيْلِ',
      exampleTranslation: 'Bulan bersinar pada malam hari.',
    ),
    VocabularyItem(
      id: 'vocab-75',
      word: 'Bintang',
      arabic: 'نَجْمٌ',
      category: 'Alam',
      exampleArabic: 'النُّجُومُ تَلْمَعُ فِي السَّمَاءِ',
      exampleTranslation: 'Bintang-bintang berkilau di langit.',
    ),
    VocabularyItem(
      id: 'vocab-76',
      word: 'Air',
      arabic: 'مَاءٌ',
      category: 'Alam',
      exampleArabic: 'الْمَاءُ ضَرُورِيٌّ لِلْحَيَاةِ',
      exampleTranslation: 'Air penting bagi kehidupan.',
    ),
    VocabularyItem(
      id: 'vocab-77',
      word: 'Hujan',
      arabic: 'مَطَرٌ',
      category: 'Alam',
      exampleArabic: 'يَنْزِلُ الْمَطَرُ بِغَزَارَةٍ',
      exampleTranslation: 'Hujan turun dengan lebat.',
    ),
    VocabularyItem(
      id: 'vocab-78',
      word: 'Pohon',
      arabic: 'شَجَرَةٌ',
      category: 'Alam',
      exampleArabic: 'الشَّجَرَةُ خَضْرَاءُ',
      exampleTranslation: 'Pohon itu hijau.',
    ),
    VocabularyItem(
      id: 'vocab-79',
      word: 'Laut',
      arabic: 'بَحْرٌ',
      category: 'Alam',
      exampleArabic: 'الْبَحْرُ عَمِيقٌ',
      exampleTranslation: 'Laut itu dalam.',
    ),
    VocabularyItem(
      id: 'vocab-80',
      word: 'Gunung',
      arabic: 'جَبَلٌ',
      category: 'Alam',
      exampleArabic: 'الْجَبَلُ عَالٍ',
      exampleTranslation: 'Gunung itu tinggi.',
    ),
  ];

  static const List<TajwidItem> tajwidItems = <TajwidItem>[
    TajwidItem(
      id: 'tajwid-ikhfa',
      law: 'Ikhfa & Ghunnah',
      summary: 'Nun sukun bertemu fa, mim bertasydid',
      note:
          'Nun sukun bertemu Fa dibaca ikhfa haqiqi dengan dengung. Mim '
          'bertasydid dibaca ghunnah.',
      verseId: 'baqarah-3',
    ),
    TajwidItem(
      id: 'tajwid-idgham',
      law: 'Idgham Bilaghunnah',
      summary: 'Nun sukun bertemu ra',
      note: 'Nun sukun bertemu Ra dilebur tanpa dengung (idgham bilaghunnah).',
      verseId: 'baqarah-5',
    ),
    TajwidItem(
      id: 'tajwid-mad',
      law: 'Mad Thabi’i',
      summary: 'Huruf mad tanpa hamzah/sukun setelahnya',
      note:
          'Panjangkan dua harakat pada ya setelah kasrah, seperti pada kata '
          'الرَّحِيمِ.',
      verseId: 'fatihah-3',
    ),
    TajwidItem(
      id: 'tajwid-qalqalah',
      law: 'Qalqalah Kubra',
      summary: 'Huruf qalqalah di akhir ayat',
      note: 'Dal pada أَحَدٌ dibaca memantul karena berhenti di akhir ayat.',
      verseId: 'ikhlas-1',
    ),
  ];

  static List<String> surahsForJuz(int juz) {
    final List<String> result = <String>[];
    for (final QuranVerse verse in verses) {
      if (verse.juz == juz && !result.contains(verse.surah)) {
        result.add(verse.surah);
      }
    }
    return result;
  }

  static List<QuranVerse> versesFor({
    required int juz,
    required String surah,
    int? fromAyah,
    int? toAyah,
  }) {
    return verses
        .where(
          (QuranVerse verse) =>
              verse.juz == juz &&
              verse.surah == surah &&
              (fromAyah == null || verse.ayah >= fromAyah) &&
              (toAyah == null || verse.ayah <= toAyah),
        )
        .toList();
  }

  static QuranVerse? verseById(String id) {
    for (final QuranVerse verse in verses) {
      if (verse.id == id) {
        return verse;
      }
    }
    return null;
  }

  static List<QuranVerse> search(String query) {
    final String needle = query.trim().toLowerCase();
    if (needle.isEmpty) {
      return const <QuranVerse>[];
    }
    return verses.where((QuranVerse verse) {
      return verse.arabic.contains(query.trim()) ||
          verse.translation.toLowerCase().contains(needle) ||
          verse.reference.toLowerCase().contains(needle) ||
          verse.location.toLowerCase().contains(needle);
    }).toList();
  }
}
