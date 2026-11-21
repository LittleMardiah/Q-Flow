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
