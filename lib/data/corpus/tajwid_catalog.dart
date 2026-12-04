import '../../domain/entities/qflow_content.dart';
import 'tajwid_generated_batch.dart';
import 'tajwid_generated_batch_3.dart';
import 'tajwid_generated_batch_4.dart';
import 'tajwid_generated_batch_5.dart';
import 'tajwid_generated_batch_6.dart';
import 'tajwid_generated_batch_7.dart';
import 'tajwid_generated_batch_8.dart';
import 'tajwid_generated_batch_9.dart';
import 'tajwid_generated_batch_10.dart';

/// Anotasi tajwid terkurasi untuk sebagian ayat korpus penuh.
///
/// Setiap markup memakai id kanonik `surah:ayah` dan diverifikasi ulang
/// terhadap teks Arab aktif sebelum dipakai. Bila teks korpus berubah dan
/// markup tidak lagi merekonstruksi ayat secara persis, markup diabaikan dan
/// ayat tetap tampil bersih tanpa warna.
///
/// Cakupan sengaja bertahap: Al-Fatihah, Al-Baqarah 1-10, surah-surah pendek
/// Juz 30 yang dikurasi manual (Az-Zalzalah sampai An-Nas, Asy-Syarh, At-Tin,
/// Al-Qadr), batch generator An-Naba sampai Al-Infitar (78:1-82:3), batch
/// 1.000 ayat (82:4-5:84), batch 1.000 ayat (5:85-14:3) dengan Idgham
/// Bighunnah/Iqlab, batch 1.000 ayat (14:4-23:85) dengan Mad Badal/Mad
/// Munfasil, batch 1.000 ayat (23:86-36:53), dan batch terakhir 1.892 ayat
/// (36:54-87:10), batch audit 18 ayat (12 mad fatha + alef superscript,
/// 6 izhar halqi, 1 ikhfa syafawi), batch jembatan tanwin-alif 4 ayat, dan
/// batch audit manual 20 ayat (mad akhir kata, mad badal maddah hamza, serta
/// qalqalah sughra sad bersukun), serta batch audit akhir 1 ayat (qalqalah
/// kubra pada qaf akhir 84:18). Total 6.219 ayat / 114 surah. Sisanya 17 ayat
/// tidak memuat pola 12 hukum yang dapat dianotasi tanpa ambiguitas. Ini bukan
/// klaim anotasi seluruh 6.236 ayat.
class TajwidCatalog {
  TajwidCatalog._();

  static const Map<String, String> _summaries = <String, String>{
    'Mad Thabi’i': 'Huruf mad dibaca panjang dua harakat',
    'Mad Lazim': 'Huruf mad dibaca panjang sesuai kaidah mad lazim',
    'Mad Badal': 'Hamza bertemu huruf mad, dibaca panjang dua harakat',
    'Mad Munfasil':
        'Mad di akhir kata bertemu hamza awal kata berikutnya, dibaca panjang',
    'Ikhfa': 'Nun sukun bertemu huruf ikhfa, dibaca samar berdengung',
    'Izhar Halqi':
        'Nun sukun/tanwin bertemu huruf halqi, dibaca jelas tanpa dengung',
    'Ikhfa Syafawi': 'Mim sukun bertemu ba, dibaca samar berdengung',
    'Ghunnah': 'Nun atau mim bertasydid dibaca berdengung',
    'Idgham Bilaghunnah': 'Nun sukun bertemu lam/ra, dilebur tanpa dengung',
    'Idgham Bighunnah':
        'Nun sukun/tanwin bertemu ya/nun/mim/waw, dilebur berdengung',
    'Iqlab': 'Nun sukun/tanwin bertemu ba, dibaca menjadi mim berdengung',
    'Qalqalah': 'Huruf qalqalah dibaca memantul',
  };

  static const Map<String, String> _readingTips = <String, String>{
    'Mad Thabi’i': 'Baca dua harakat rata; jangan dipendekkan atau ditarik lebih dari dua.',
    'Mad Lazim':
        'Baca enam harakat penuh dan tahan napas sampai huruf berikutnya.',
    'Mad Badal':
        'Hamzah diikuti huruf mad dibaca dua harakat, bukan empat atau enam.',
    'Mad Munfasil': 'Panjangkan empat harakat karena mad bertemu hamzah di kata berikutnya.',
    'Ikhfa': 'Samarkan nun lalu dengungkan dua harakat tanpa menekan huruf berikutnya.',
    'Izhar Halqi':
        'Baca nun dengan jelas dari makhrajnya, tanpa dengung tambahan.',
    'Ikhfa Syafawi':
        'Rapatkan bibir untuk mim, lalu dengungkan samar sebelum huruf ba.',
    'Ghunnah': 'Tahan dengung dua harakat pada nun atau mim yang bertasydid.',
    'Idgham Bilaghunnah':
        'Leburkan nun ke lam atau ra tanpa dengung dan tanpa jeda.',
    'Idgham Bighunnah':
        'Leburkan nun ke huruf berikutnya sambil menjaga dengung dua harakat.',
    'Iqlab': 'Ubah nun menjadi mim samar berdengung ketika bertemu huruf ba.',
    'Qalqalah': 'Pantulkan huruf qalqalah dengan ringan, tanpa menambah vokal.',
  };

  static const Map<String, String> _markups = <String, String>{
    '1:1': 'بِسۡمِ ٱللَّهِ ٱلرَّحۡ[mad]مَٰ[/mad]نِ ٱلرَّحِ[mad]يمِ[/mad]',
    '1:2': 'ٱلۡحَمۡدُ لِلَّهِ رَبِّ ٱلۡ[mad]عَٰ[/mad]لَمِ[mad]ينَ[/mad]',
    '1:3': 'ٱلرَّحۡ[mad]مَٰ[/mad]نِ ٱلرَّحِ[mad]يمِ[/mad]',
    '1:4': '[mad]مَٰ[/mad]لِكِ يَوۡمِ ٱلدِّ[mad]ينِ[/mad]',
    '1:5': 'إِ[mad]يَّا[/mad]كَ نَعۡبُدُ وَإِ[mad]يَّا[/mad]كَ نَسۡتَعِ[mad]ينُ[/mad]',
    '1:6':
        'ٱهۡدِ[mad]نَا[/mad] ٱلصِّ[mad]رَٰ[/mad]طَ ٱلۡمُسۡتَقِ[mad]يمَ[/mad]',
    '1:7':
        'صِ[mad]رَٰ[/mad]طَ ٱلَّ[mad]ذِي[/mad]نَ أَنۡعَمۡتَ '
        'عَلَيۡهِمۡ غَيۡرِ ٱلۡمَغۡ[mad]ضُو[/mad]بِ '
        'عَلَيۡهِمۡ وَ[mad]لَا[/mad] ٱلضَّ[mad]آ[/mad]لِّ[mad]ينَ[/mad]',
    '2:1': '[mad]الٓمٓ[/mad]',
    '2:2': 'ذَٰلِكَ ٱلۡكِتَٰبُ لَا رَيۡبَۛ فِيهِۛ هُدٗى لِّلۡمُتَّقِ[mad]ينَ[/mad]',
    '2:3':
        'ٱلَّذِينَ يُؤۡمِنُونَ بِٱلۡغَيۡبِ وَيُقِيمُونَ ٱلصَّلَوٰةَ '
        'وَمِ[ghunnah]مَّا[/ghunnah] رَزَ[qalqalah]قۡ[/qalqalah]نَٰهُمۡ '
        'يُ[ikhfa]نفِ[/ikhfa]قُونَ',
    '2:4':
        'وَٱلَّذِينَ يُؤۡمِنُونَ بِمَآ أُ[ikhfa]نزِ[/ikhfa]لَ إِلَيۡكَ '
        'وَمَآ أُ[ikhfa]نزِ[/ikhfa]لَ مِ[ikhfa]ن قَ[/ikhfa]بۡلِكَ '
        'وَبِٱلۡأٓخِرَةِ هُمۡ يُوقِنُونَ',
    '2:5':
        'أُوْلَـٰٓئِكَ عَلَىٰ هُدٗى مِّ[idgham]ن رَّ[/idgham]بِّهِمۡۖ '
        'وَأُوْلَـٰٓئِكَ هُمُ ٱلۡمُفۡلِحُونَ',
    '103:2': 'إِ[ghunnah]نَّ[/ghunnah] ٱلۡإِ[ikhfa]نسَ[/ikhfa]ٰنَ لَفِي خُسۡرٍ',
    '105:1':
        'أَلَمۡ تَرَ كَيۡفَ فَعَلَ رَبُّكَ بِأَصۡحَٰبِ ٱلۡفِ[mad]يلِ[/mad]',
    '105:2': 'أَلَمۡ يَ[qalqalah]جۡ[/qalqalah]عَلۡ كَيۡدَهُمۡ فِي تَضۡلِيلٖ',
    '105:3': 'وَأَرۡسَلَ عَلَيۡهِمۡ طَيۡرًا أَبَابِ[mad]يلَ[/mad]',
    '105:4':
        'تَرۡمِيهِم بِحِجَارَةٖ [ghunnah]مِّ[/ghunnah]'
        '[ikhfa]ن سِ[/ikhfa]جِّيلٖ',
    '105:5': 'فَجَعَلَهُمۡ كَعَصۡفٖ [ghunnah]مَّ[/ghunnah]أۡكُولِۭ',
    '106:1': 'لِإِ[mad]يلَٰ[/mad]فِ قُرَيۡشٍ',
    '106:4':
        'ٱلَّذِيٓ أَطۡعَمَهُم [ghunnah]مِّ[/ghunnah]'
        '[ikhfa]ن جُ[/ikhfa]وعٖ وَءَامَنَهُم [ghunnah]مِّ[/ghunnah]'
        '[ikhfa]نۡ خَ[/ikhfa]وۡفِۭ',
    '107:1': 'أَرَءَيۡتَ ٱلَّذِي يُكَذِّبُ بِٱلدِّ[mad]ينِ[/mad]',
    '107:2': 'فَذَٰلِكَ ٱلَّذِي يَدُعُّ ٱلۡيَتِ[mad]يمَ[/mad]',
    '107:3': 'وَلَا يَحُضُّ عَلَىٰ طَعَامِ ٱلۡمِسۡكِ[mad]ينِ[/mad]',
    '107:4': 'فَوَيۡ[idgham]لٞ لّ[/idgham]ِلۡمُصَلِّ[mad]ينَ[/mad]',
    '107:5': 'ٱلَّذِينَ هُمۡ عَ[ikhfa]ن صَ[/ikhfa]لَاتِهِمۡ سَاهُونَ',
    '107:7': 'وَيَمۡنَعُ[mad]ونَ[/mad] ٱلۡمَاعُ[mad]ونَ[/mad]',
    '108:1':
        'إِ[ghunnah]نَّآ[/ghunnah] أَعۡطَيۡ[mad]نَٰ[/mad]كَ '
        'ٱلۡكَوۡثَرَ',
    '108:3': 'إِ[ghunnah]نَّ[/ghunnah] شَانِئَكَ هُوَ ٱلۡأَبۡتَرُ',
    '112:1': 'قُلۡ هُوَ ٱللَّهُ أَحَ[qalqalah]دٌ[/qalqalah]',
    '112:3':
        'لَمۡ يَلِ[qalqalah]دۡ[/qalqalah] وَلَمۡ يُولَ'
        '[qalqalah]دۡ[/qalqalah]',
    '112:4':
        'وَلَمۡ يَكُ[idgham]ن لَّ[/idgham]هُۥ كُفُوًا أَحَ'
        '[qalqalah]دُۢ[/qalqalah]',
    '113:1': 'قُلۡ أَعُوذُ بِرَبِّ ٱلۡفَلَ[qalqalah]قِ[/qalqalah]',
    '113:2': 'مِ[ikhfa]ن شَ[/ikhfa]رِّ مَا خَلَقَ',
    '113:3': 'وَمِ[ikhfa]ن شَ[/ikhfa]رِّ غَاسِقٍ إِذَا وَقَبَ',
    '113:4': 'وَمِن شَرِّ ٱل[ghunnah]نَّ[/ghunnah]فَّـٰثَٰتِ فِي ٱلۡعُقَدِ',
    '114:1': 'قُلۡ أَعُوذُ بِرَبِّ ٱل[ghunnah]نَّ[/ghunnah][mad]اسِ[/mad]',
    '114:4':
        'مِ[ikhfa]ن شَ[/ikhfa]رِّ ٱلۡوَسۡوَاسِ ٱلۡخَ'
        '[ghunnah]نَّا[/ghunnah]سِ',
    '114:6':
        'مِنَ ٱلۡجِ[ghunnah]نَّ[/ghunnah]ةِ وَٱل'
        '[ghunnah]نَّا[/ghunnah]سِ',
    '2:6':
        '[ghunnah]إِنَّ[/ghunnah] ٱلَّذِينَ كَفَرُواْ سَوَآءٌ عَلَيۡهِمۡ '
        '[ikhfa]ءَأَنذَرۡتَهُمۡ[/ikhfa] أَمۡ لَمۡ '
        '[ikhfa]تُنذِرۡهُمۡ[/ikhfa] لَا يُؤۡمِنُونَ',
    '2:7':
        'خَتَمَ ٱللَّهُ عَلَىٰ قُلُوبِهِمۡ وَعَلَىٰ سَمۡعِهِمۡۖ وَعَلَىٰٓ '
        'أَبۡصَٰرِهِمۡ [mad]غِشَٰوَةٞۖ[/mad] وَلَهُمۡ [mad]عَذَابٌ[/mad] '
        '[mad]عَظِيمٞ[/mad]',
    '2:8':
        'وَمِنَ [ghunnah]ٱلنَّاسِ[/ghunnah] مَن يَقُولُ '
        '[mad]ءَامَنَّا[/mad] بِٱللَّهِ وَبِٱلۡيَوۡمِ ٱلۡأٓخِرِ وَمَا هُم '
        'بِمُؤۡمِنِينَ',
    '2:9':
        'يُخَٰدِعُونَ ٱللَّهَ وَٱلَّذِينَ [mad]ءَامَنُواْ[/mad] وَمَا '
        'يَخۡدَعُونَ إِلَّآ [ikhfa]أَنفُسَهُمۡ[/ikhfa] وَمَا يَشۡعُرُونَ',
    '2:10':
        'فِي قُلُوبِهِم [ghunnah]مَّرَضٞ[/ghunnah] فَزَادَهُمُ ٱللَّهُ '
        'مَرَضٗاۖ وَلَهُمۡ [mad]عَذَابٌ[/mad] [mad]أَلِيمُۢ[/mad] بِمَا '
        'كَانُواْ يَكۡذِبُونَ',
    '101:7': 'فَهُوَ [mad]فِي[/mad] عِيشَةٖ [idgham]رَّاضِيَةٖ[/idgham]',
    '102:8':
        '[ghunnah]ثُمَّ[/ghunnah] [ghunnah]لَتُسۡـَٔلُنَّ[/ghunnah] '
        'يَوۡمَئِذٍ عَنِ [ghunnah]ٱلنَّعِيمِ[/ghunnah]',
    '103:3':
        'إِلَّا [mad]ٱلَّذِينَ[/mad] ءَامَنُواْ وَعَمِلُواْ '
        '[mad]ٱلصَّـٰلِحَٰتِ[/mad] وَتَوَاصَوۡاْ بِٱلۡحَقِّ وَتَوَاصَوۡاْ '
        'بِٱلصَّبۡرِ',
    '104:1':
        'وَيۡلٞ [idgham]لِّكُلِّ[/idgham] هُمَزَةٖ '
        '[idgham]لُّمَزَةٍ[/idgham]',
    '106:2':
        'إِۦلَٰفِهِمۡ رِحۡلَةَ [mad]ٱلشِّتَآءِ[/mad] [mad]وَٱلصَّيۡفِ[/mad]',
    '106:3': 'فَلۡيَعۡبُدُواْ رَبَّ [mad]هَٰذَا[/mad] [mad]ٱلۡبَيۡتِ[/mad]',
    '107:6': 'ٱلَّذِينَ هُمۡ [mad]يُرَآءُونَ[/mad]',
    '109:1': 'قُلۡ [mad]يَـٰٓأَيُّهَا[/mad] [mad]ٱلۡكَٰفِرُونَ[/mad]',
    '109:6': 'لَكُمۡ [mad]دِينُكُمۡ[/mad] وَلِيَ [mad]دِينِ[/mad]',
    '110:1': '[mad]إِذَا[/mad] [mad]جَآءَ[/mad] نَصۡرُ ٱللَّهِ وَٱلۡفَتۡحُ',
    '111:1': 'تَبَّتۡ [mad]يَدَآ[/mad] [mad]أَبِي[/mad] لَهَبٖ وَتَبَّ',
    '113:5': '[ikhfa]وَمِن[/ikhfa] [ikhfa]شَرِّ[/ikhfa] حَاسِدٍ إِذَا حَسَدَ',
    '114:2': 'مَلِكِ [ghunnah]ٱلنَّاسِ[/ghunnah]',
    '114:3': 'إِلَٰهِ [ghunnah]ٱلنَّاسِ[/ghunnah]',
    '114:5': 'ٱلَّذِي يُوَسۡوِسُ فِي صُدُورِ [ghunnah]ٱلنَّاسِ[/ghunnah]',
    // Batch Juz 30 lanjutan (2026-11-21): penyelesaian surah pendek.
    '101:1': 'ٱلۡ[mad]قَا[/mad]رِعَةُ',
    '101:2': '[mad]مَا[/mad] ٱلۡ[mad]قَا[/mad]رِعَةُ',
    '101:3': 'وَمَآ أَدۡرَىٰكَ [mad]مَا[/mad] ٱلۡ[mad]قَا[/mad]رِعَةُ',
    '101:4':
        'يَوۡمَ يَكُونُ [ghunnah]ٱلنَّاسُ[/ghunnah] كَٱلۡفَرَاشِ '
        'ٱلۡمَبۡ[mad]ثُو[/mad]ثِ',
    '101:5':
        'وَتَ[mad]كُو[/mad]نُ ٱلۡجِ[mad]بَا[/mad]لُ كَٱلۡعِهۡنِ '
        'ٱلۡ[ikhfa]مَنفُ[/ikhfa]وشِ',
    '101:6':
        'فَأَ[ghunnah]مَّا[/ghunnah] [ikhfa]مَن ثَ[/ikhfa]قُلَتۡ '
        'مَوَٰ[mad]زِي[/mad]نُهُۥ',
    '101:8':
        'وَأَ[ghunnah]مَّا[/ghunnah] [ikhfa]مَنۡ خَ[/ikhfa]فَّتۡ '
        'مَوَٰ[mad]زِي[/mad]نُهُۥ',
    '101:9': 'فَأُ[ghunnah]مُّ[/ghunnah]هُۥ [mad]هَا[/mad]وِيَةٞ',
    '101:10': 'وَمَآ أَدۡرَىٰكَ [mad]مَا[/mad] هِيَهۡ',
    '101:11': '[mad]نَا[/mad]رٌ [mad]حَا[/mad]مِيَةُۢ',
    '102:1': 'أَلۡ[mad]هَىٰ[/mad]كُمُ ٱلتَّ[mad]كَا[/mad]ثُرُ',
    '102:2': 'حَتَّ[mad]ىٰ[/mad] زُرۡتُمُ ٱلۡمَ[mad]قَا[/mad]بِرَ',
    '102:3': 'كَ[mad]لَّا[/mad] سَوۡفَ تَعۡلَ[mad]مُو[/mad]نَ',
    '102:4':
        '[ghunnah]ثُمَّ[/ghunnah] كَ[mad]لَّا[/mad] سَوۡفَ '
        'تَعۡلَ[mad]مُو[/mad]نَ',
    '102:5':
        'كَ[mad]لَّا[/mad] لَوۡ تَعۡلَ[mad]مُو[/mad]نَ عِلۡمَ '
        'ٱلۡيَ[mad]قِي[/mad]نِ',
    '102:6': 'لَتَرَوُ[ghunnah]نَّ[/ghunnah] ٱلۡجَ[mad]حِي[/mad]مَ',
    '102:7':
        '[ghunnah]ثُمَّ[/ghunnah] لَتَرَوُ[ghunnah]نَّهَا[/ghunnah] عَيۡنَ '
        'ٱلۡيَ[mad]قِي[/mad]نِ',
    '104:2': 'ٱلَّ[mad]ذِي[/mad] جَمَعَ [mad]مَا[/mad]لٗا وَعَدَّدَهُۥ',
    '104:3':
        'يَحۡسَبُ [ghunnah]أَنَّ[/ghunnah] [mad]مَا[/mad]لَهُۥٓ أَخۡلَدَهُۥ',
    '104:4':
        'كَ[mad]لَّا[/mad]ۖ لَيُنۢبَذَ[ghunnah]نَّ[/ghunnah] فِي '
        'ٱلۡحُطَمَةِ',
    '104:5': 'وَمَآ أَدۡرَىٰكَ [mad]مَا[/mad] ٱلۡحُطَمَةُ',
    '104:6': '[mad]نَا[/mad]رُ ٱللَّهِ ٱلۡ[mad]مُو[/mad]قَدَةُ',
    '104:7': 'ٱلَّ[mad]تِي[/mad] تَطَّلِعُ عَلَى ٱلۡأَفۡـِٔدَةِ',
    '104:8':
        '[ghunnah]إِنَّ[/ghunnah]هَا عَلَيۡهِم '
        '[ghunnah]مُّ[/ghunnah]ؤۡصَدَةٞ',
    '104:9': '[mad]فِي[/mad] عَمَدٖ [ghunnah]مُّمَ[/ghunnah]دَّدَةِۭ',
    '109:2': 'لَآ أَعۡبُدُ [mad]مَا[/mad] تَعۡبُ[mad]دُو[/mad]نَ',
    '109:3':
        'وَلَآ [ikhfa]أَنتُمۡ[/ikhfa] عَٰبِ[mad]دُو[/mad]نَ مَآ أَعۡبُدُ',
    '109:4':
        'وَلَآ أَ[mad]نَا۠[/mad] [mad]عَا[/mad]بِدٞ '
        '[ghunnah]مَّا[/ghunnah] عَبَدتُّمۡ',
    '109:5':
        'وَلَآ [ikhfa]أَنتُمۡ[/ikhfa] عَٰبِ[mad]دُو[/mad]نَ مَآ أَعۡبُدُ',
    '110:2':
        'وَرَأَيۡتَ [ghunnah]ٱلنَّاسَ[/ghunnah] يَدۡخُ[mad]لُو[/mad]نَ '
        '[mad]فِي[/mad] [mad]دِي[/mad]نِ ٱللَّهِ أَفۡ[mad]وَا[/mad]جٗا',
    '110:3':
        'فَسَبِّحۡ بِحَمۡدِ رَبِّكَ وَٱسۡتَغۡفِرۡهُۚ '
        '[ghunnah]إِنَّ[/ghunnah]هُۥ [mad]كَا[/mad]نَ تَ[mad]وَّا[/mad]بَۢا',
    '111:2': 'مَآ أَغۡنَىٰ عَنۡهُ [mad]مَا[/mad]لُهُۥ وَ[mad]مَا[/mad] كَسَبَ',
    '111:3': 'سَيَصۡلَىٰ [mad]نَا[/mad]رٗا [mad]ذَا[/mad]تَ لَهَبٖ',
    '111:4': 'وَٱمۡرَأَتُهُۥ حَ[ghunnah]مَّا[/ghunnah]لَةَ ٱلۡحَطَبِ',
    '111:5':
        '[mad]فِي[/mad] [mad]جِي[/mad]دِ[mad]هَا[/mad] حَبۡلٞ '
        '[ghunnah]مِّن[/ghunnah] [ghunnah]مَّسَ[/ghunnah]دِۭ',
    '112:2': 'ٱللَّهُ ٱلصَّمَ[qalqalah]دُ[/qalqalah]',
    '99:1': '[mad]إِذَا[/mad] زُلۡزِلَتِ ٱلۡأَرۡضُ [mad]زِلۡزَا[/mad]لَهَا',
    '99:2': 'وَأَخۡرَجَتِ ٱلۡأَرۡضُ [mad]أَثۡقَا[/mad]لَهَا',
    '99:3':
        '[mad]وَقَا[/mad]لَ ٱلۡ[ikhfa]إِنسَ[/ikhfa]ٰنُ [mad]مَا[/mad] لَهَا',
    '99:4': 'يَوۡمَئِذٖ تُحَدِّثُ [mad]أَخۡبَا[/mad]رَهَا',
    '99:5':
        'بِأَ[ghunnah]نَّ[/ghunnah] [ghunnah]رَبَّ[/ghunnah]كَ أَوۡحَىٰ لَهَا',
    '99:6':
        'يَوۡمَئِذٖ يَصۡدُرُ [ghunnah]ٱلنَّاسُ[/ghunnah] أَشۡتَاتٗا '
        '[idgham]لِّيُرَوۡاْ[/idgham] [mad]أَعۡمَٰ[/mad]لَهُمۡ',
    '99:7': 'فَمَ[ikhfa]ن يَ[/ikhfa]عۡمَلۡ [mad]مِثۡقَا[/mad]لَ ذَرَّةٍ خَيۡرٗا يَرَهُۥ',
    '99:8': 'وَمَ[ikhfa]ن يَ[/ikhfa]عۡمَلۡ [mad]مِثۡقَا[/mad]لَ ذَرَّةٖ شَرّٗا يَرَهُۥ',
    '100:1': 'وَٱلۡ[mad]عَٰ[/mad]دِيَٰتِ ضَ[qalqalah]بۡ[/qalqalah]حٗا',
    '100:2': 'فَٱلۡ[mad]مُو[/mad]رِيَٰتِ قَ[qalqalah]دۡ[/qalqalah]حٗا',
    '100:3': 'فَٱلۡمُ[mad]غِي[/mad]رَٰتِ صُ[qalqalah]بۡ[/qalqalah]حٗا',
    '100:4': 'فَأَثَرۡنَ بِهِۦ نَ[qalqalah]قۡ[/qalqalah]عٗا',
    '100:6': '[ghunnah]إِنَّ[/ghunnah] ٱلۡ[ikhfa]إِنسَ[/ikhfa]ٰنَ لِرَبِّهِۦ لَكَنُودٞ',
    '100:7':
        'وَ[ghunnah]إِنَّهُۥ[/ghunnah] عَلَىٰ [mad]ذَٰ[/mad]لِكَ لَشَهِيدٞ',
    '100:8':
        'وَ[ghunnah]إِنَّهُۥ[/ghunnah] لِحُبِّ ٱلۡخَيۡرِ لَشَ[mad]دِي[/mad]دٌ',
    '100:9':
        '۞[mad]أَفَلَا[/mad] يَعۡلَمُ [mad]إِذَا[/mad] بُعۡثِرَ [mad]مَا[/mad] '
        '[mad]فِي[/mad] ٱلۡقُبُورِ',
    '100:10': 'وَحُصِّلَ [mad]مَا[/mad] [mad]فِي[/mad] ٱلصُّ[mad]دُو[/mad]رِ',
    '100:11': '[ghunnah]إِنَّ[/ghunnah] رَبَّهُم بِهِمۡ يَوۡمَئِذٖ [idgham]لَّخَبِيرُۢ[/idgham]',
    '103:1': 'وَٱلۡعَ[qalqalah]صۡ[/qalqalah]رِ',
    '94:1': 'أَلَمۡ نَشۡرَحۡ لَكَ [qalqalah]صَدۡ[/qalqalah]رَكَ',
    '94:2': 'وَوَضَعۡ[mad]نَا[/mad] [ikhfa]عَنكَ[/ikhfa] وِزۡرَكَ',
    '94:3': 'ٱلَّ[mad]ذِيٓ[/mad] [ikhfa]أَنقَ[/ikhfa]ضَ ظَهۡرَكَ',
    '94:4': 'وَرَفَعۡ[mad]نَا[/mad] لَكَ ذِكۡرَكَ',
    '94:5': 'فَ[ghunnah]إِنَّ[/ghunnah] مَعَ ٱلۡعُسۡرِ يُسۡ[mad]رًا[/mad]',
    '94:6': '[ghunnah]إِنَّ[/ghunnah] مَعَ ٱلۡعُسۡرِ يُسۡ[mad]رٗا[/mad]',
    '94:7': 'فَإِ[mad]ذَا[/mad] فَرَغۡتَ فَٱ[ikhfa]نصَ[/ikhfa][qalqalah]بۡ[/qalqalah]',
    '94:8': 'وَإِلَ[mad]ىٰ[/mad] رَبِّكَ فَٱرۡغَب',
    '95:1': 'وَٱل[mad]تِّي[/mad]نِ وَٱل[mad]زَّيۡ[/mad][mad]تُو[/mad]نِ',
    '95:2': 'وَ[mad]طُو[/mad]رِ [mad]سِي[/mad][mad]نِي[/mad]نَ',
    '95:3': 'وَ[mad]هَٰ[/mad][mad]ذَا[/mad] ٱلۡبَلَدِ ٱلۡأَ[mad]مِي[/mad]نِ',
    '95:4': 'لَ[qalqalah]قَدۡ[/qalqalah] خَ[qalqalah]لَقۡ[/qalqalah][mad]نَا[/mad] ٱلۡإِ[ikhfa]نسَٰ[/ikhfa]نَ [mad]فِيٓ[/mad] أَحۡسَنِ تَ[qalqalah]قۡوِ[/qalqalah][mad]يمٖ[/mad]',
    '95:5': '[ghunnah]ثُمَّ[/ghunnah] رَ[qalqalah]دَدۡ[/qalqalah]نَٰهُ أَسۡفَلَ [mad]سَٰفِ[/mad][mad]لِي[/mad]نَ',
    '95:6': 'إِلَّا ٱلَّ[mad]ذِي[/mad]نَ ءَامَ[mad]نُو[/mad]اْ وَعَمِلُواْ ٱلصَّـٰلِ[mad]حَٰ[/mad]تِ فَلَهُمۡ أَ[qalqalah]جۡ[/qalqalah]رٌ [mad]غَيۡ[/mad]رُ مَمۡ[mad]نُو[/mad]نٖ',
    '95:7': 'فَ[mad]مَا[/mad] يُكَذِّبُكَ بَعۡدُ بِٱل[mad]دِّي[/mad]نِ',
    '95:8': 'أَ[mad]لَيۡ[/mad]سَ ٱللَّهُ بِأَحۡكَمِ ٱلۡ[mad]حَٰكِ[/mad][mad]مِي[/mad]نَ',
    '97:1': '[ghunnah]إِنَّ[/ghunnah]آ أَ[ikhfa]نزَ[/ikhfa]لۡنَٰهُ [mad]فِي[/mad] [mad]لَيۡ[/mad]لَةِ ٱلۡقَدۡرِ',
    '97:2': 'وَ[mad]مَآ[/mad] أَدۡ[mad]رَىٰ[/mad]كَ [mad]مَا[/mad] [mad]لَيۡ[/mad]لَةُ ٱلۡقَدۡرِ',
    '97:3': '[mad]لَيۡ[/mad]لَةُ ٱلۡقَدۡرِ [mad]خَيۡ[/mad]رٞ [ghunnah]مِّ[/ghunnah]نۡ أَلۡفِ شَهۡرٖ',
    '97:4': 'تَنَزَّلُ ٱلۡمَلَـٰٓئِكَةُ وَٱلرُّوحُ [mad]فِي[/mad][mad]هَا[/mad] بِإِذۡنِ رَبِّهِم [ghunnah]مِّ[/ghunnah][ikhfa]ن كُ[/ikhfa]لِّ أَمۡرٖ',
    '97:5': '[mad]سَلَٰ[/mad]مٌ هِيَ حَ[mad]تَّىٰ[/mad] مَ[qalqalah]طۡ[/qalqalah]لَعِ ٱلۡفَ[qalqalah]جۡ[/qalqalah]رِ',
    '78:1': 'عَ[ghunnah]مَّ[/ghunnah] يَتَسَآءَلُ[mad]و[/mad]نَ',
    '78:2': 'عَنِ ٱل[ghunnah]نَّ[/ghunnah]بَإِ ٱلۡعَظِ[mad]ي[/mad]مِ',
    '78:3': 'ٱلَّذِ[mad]ي[/mad] هُمۡ فِ[mad]ي[/mad]هِ مُخۡتَلِفُ[mad]و[/mad]نَ',
    '78:4': 'كَلَّ[mad]ا[/mad] سَيَعۡلَمُ[mad]و[/mad]نَ',
    '78:5':
        'ثُ[ghunnah]مَّ[/ghunnah] كَلَّ[mad]ا[/mad] سَيَعۡلَمُ[mad]و[/mad]نَ',
    '78:6': 'أَلَمۡ نَ[qalqalah]جۡ[/qalqalah]عَلِ ٱلۡأَرۡضَ مِهَٰدٗا',
    '78:7': 'وَٱلۡجِبَ[mad]ا[/mad]لَ أَوۡتَ[mad]ا[/mad]دٗا',
    '78:8': 'وَخَلَ[qalqalah]قۡ[/qalqalah]نَٰكُمۡ أَزۡوَٰجٗا',
    '78:9': 'وَجَعَلۡنَ[mad]ا[/mad] نَوۡمَكُمۡ سُبَ[mad]ا[/mad]تٗا',
    '78:10': 'وَجَعَلۡنَ[mad]ا[/mad] ٱلَّيۡلَ لِبَ[mad]ا[/mad]سٗا',
    '78:11': 'وَجَعَلۡنَ[mad]ا[/mad] ٱل[ghunnah]نَّ[/ghunnah]هَ[mad]ا[/mad]رَ مَعَ[mad]ا[/mad]شٗا',
    '78:12': 'وَبَنَيۡنَ[mad]ا[/mad] فَوۡقَكُمۡ سَ[qalqalah]بۡ[/qalqalah]عٗا شِدَ[mad]ا[/mad]دٗا',
    '78:13': 'وَجَعَلۡنَ[mad]ا[/mad] سِرَ[mad]ا[/mad]جٗا وَهَّ[mad]ا[/mad]جٗا',
    '78:14': 'وَأَ[ikhfa]نزَ[/ikhfa]لۡنَ[mad]ا[/mad] مِنَ ٱلۡمُعۡصِرَٰتِ مَآءٗ ثَجَّ[mad]ا[/mad]جٗا',
    '78:15': 'لِّنُخۡرِجَ بِهِۦ حَبّٗا وَنَبَ[mad]ا[/mad]تٗا',
    '78:16': 'وَجَ[ghunnah]نَّ[/ghunnah][mad]ـٰ[/mad]تٍ أَلۡفَ[mad]ا[/mad]فًا',
    '78:17': 'إِ[ghunnah]نَّ[/ghunnah] يَوۡمَ ٱلۡفَصۡلِ كَ[mad]ا[/mad]نَ مِ[mad]ي[/mad]قَٰتٗا',
    '78:18': 'يَوۡمَ يُ[ikhfa]نفَ[/ikhfa]خُ فِ[mad]ي[/mad] ٱلصُّ[mad]و[/mad]رِ فَتَأۡتُ[mad]و[/mad]نَ أَفۡوَ[mad]ا[/mad]جٗا',
    '78:19': 'وَفُتِحَتِ ٱلسَّمَآءُ فَكَ[mad]ا[/mad]نَتۡ أَ[qalqalah]بۡ[/qalqalah]وَٰبٗا',
    '78:20': 'وَسُيِّرَتِ ٱلۡجِبَ[mad]ا[/mad]لُ فَكَ[mad]ا[/mad]نَتۡ سَرَ[mad]ا[/mad]بًا',
    '78:21': 'إِ[ghunnah]نَّ[/ghunnah] جَهَ[ghunnah]نَّ[/ghunnah]مَ كَ[mad]ا[/mad]نَتۡ مِرۡصَ[mad]ا[/mad]دٗا',
    '78:22': 'لِّلطَّ[mad]ـٰ[/mad]غِ[mad]ي[/mad]نَ مَـَٔ[mad]ا[/mad]بٗا',
    '78:23': 'لَّ[mad]ـٰ[/mad]بِثِ[mad]ي[/mad]نَ فِ[mad]ي[/mad]هَآ أَحۡقَ[mad]ا[/mad]بٗا',
    '78:24': 'لَّ[mad]ا[/mad] يَذُ[mad]و[/mad]قُ[mad]و[/mad]نَ فِ[mad]ي[/mad]هَ[mad]ا[/mad] بَرۡدٗا وَلَ[mad]ا[/mad] شَرَ[mad]ا[/mad]بًا',
    '78:25': 'إِلَّ[mad]ا[/mad] حَمِ[mad]ي[/mad]مٗا وَغَسَّ[mad]ا[/mad]قٗا',
    '78:26': 'جَزَآءٗ وِفَ[mad]ا[/mad]قًا',
    '78:27': 'إِ[ghunnah]نَّ[/ghunnah]هُمۡ كَ[mad]ا[/mad]نُواْ لَ[mad]ا[/mad] يَرۡجُ[mad]و[/mad]نَ حِسَ[mad]ا[/mad]بٗا',
    '78:28': 'وَكَذَّبُواْ بِـَٔ[mad]ا[/mad]يَٰتِنَ[mad]ا[/mad] كِذَّ[mad]ا[/mad]بٗا',
    '78:30': 'فَذُ[mad]و[/mad]قُواْ فَلَن [ghunnah]نَّ[/ghunnah]زِ[mad]ي[/mad]دَكُمۡ إِلَّ[mad]ا[/mad] عَذَ[mad]ا[/mad]بًا',
    '78:31': 'إِ[ghunnah]نَّ[/ghunnah] لِلۡمُتَّقِ[mad]ي[/mad]نَ مَفَ[mad]ا[/mad]زًا',
    '78:33': 'وَكَوَ[mad]ا[/mad]عِبَ أَتۡرَ[mad]ا[/mad]بٗا',
    '78:34': 'وَكَأۡسٗا دِهَ[mad]ا[/mad]قٗا',
    '78:35': 'لَّ[mad]ا[/mad] يَسۡمَعُ[mad]و[/mad]نَ فِ[mad]ي[/mad]هَ[mad]ا[/mad] لَغۡوٗا وَلَ[mad]ا[/mad] كِذَّ[mad]ـٰ[/mad]بٗا',
    '78:36': 'جَزَآءٗ [ghunnah]مِّ[/ghunnah][idgham]ن رَّ[/idgham]بِّكَ عَطَآءً حِسَ[mad]ا[/mad]بٗا',
    '78:37': 'رَّبِّ ٱلسَّ[mad]مَٰ[/mad][mad]وَٰ[/mad]تِ وَٱلۡأَرۡضِ وَمَ[mad]ا[/mad] بَيۡنَهُمَ[mad]ا[/mad] ٱلرَّحۡمَٰنِۖ لَ[mad]ا[/mad] يَمۡلِكُ[mad]و[/mad]نَ مِنۡهُ خِطَ[mad]ا[/mad]بٗا',
    '78:38': 'يَوۡمَ يَقُ[mad]و[/mad]مُ ٱلرُّ[mad]و[/mad]حُ وَٱلۡمَلَـٰٓئِكَةُ صَفّٗاۖ لَّ[mad]ا[/mad] يَتَكَلَّمُ[mad]و[/mad]نَ إِلَّ[mad]ا[/mad] مَنۡ أَذِنَ لَهُ ٱلرَّحۡمَٰنُ وَقَ[mad]ا[/mad]لَ صَوَ[mad]ا[/mad]بٗا',
    '78:39': 'ذَٰلِكَ ٱلۡيَوۡمُ ٱلۡحَقُّۖ فَمَ[ikhfa]ن شَ[/ikhfa]آءَ ٱتَّخَذَ إِلَ[mad]ىٰ[/mad] رَبِّهِۦ مَـَٔ[mad]ا[/mad]بًا',
    '78:40': 'إِ[ghunnah]نَّ[/ghunnah]آ أَ[ikhfa]نذَ[/ikhfa]رۡنَٰكُمۡ عَذَ[mad]ا[/mad]بٗا قَرِ[mad]ي[/mad]بٗا يَوۡمَ يَ[ikhfa]نظُ[/ikhfa]رُ ٱلۡمَرۡءُ مَ[mad]ا[/mad] قَدَّمَتۡ يَدَ[mad]ا[/mad]هُ وَيَقُ[mad]و[/mad]لُ ٱلۡكَ[mad]ا[/mad]فِرُ يَٰلَيۡتَنِ[mad]ي[/mad] كُ[ikhfa]نتُ[/ikhfa] تُرَٰبَۢا',
    '79:1': 'وَٱل[ghunnah]نَّ[/ghunnah][mad]ـٰ[/mad]زِعَٰتِ غَرۡقٗا',
    '79:2': 'وَٱل[ghunnah]نَّ[/ghunnah][mad]ـٰ[/mad]شِطَٰتِ نَشۡطٗا',
    '79:3': 'وَٱلسَّ[mad]ـٰ[/mad]بِحَٰتِ سَ[qalqalah]بۡ[/qalqalah]حٗا',
    '79:4': 'فَٱلسَّ[mad]ـٰ[/mad]بِقَٰتِ سَ[qalqalah]بۡ[/qalqalah]قٗا',
    '79:6': 'يَوۡمَ تَرۡجُفُ ٱلرَّ[mad]ا[/mad]جِفَةُ',
    '79:7': 'تَتۡبَعُهَ[mad]ا[/mad] ٱلرَّ[mad]ا[/mad]دِفَةُ',
    '79:8': 'قُلُ[mad]و[/mad]بٞ يَوۡمَئِذٖ وَ[mad]ا[/mad]جِفَةٌ',
    '79:9': 'أَ[qalqalah]بۡ[/qalqalah]صَٰرُهَ[mad]ا[/mad] خَٰشِعَةٞ',
    '79:10': 'يَقُ[mad]و[/mad]لُ[mad]و[/mad]نَ أَءِ[ghunnah]نَّ[/ghunnah][mad]ا[/mad] لَمَرۡدُ[mad]و[/mad]دُ[mad]و[/mad]نَ فِ[mad]ي[/mad] ٱلۡحَ[mad]ا[/mad]فِرَةِ',
    '79:11': 'أَءِذَ[mad]ا[/mad] كُ[ghunnah]نَّ[/ghunnah][mad]ا[/mad] عِظَٰمٗا [ghunnah]نَّ[/ghunnah]خِرَةٗ',
    '79:12': 'قَ[mad]ا[/mad]لُواْ تِلۡكَ إِذٗا كَرَّةٌ خَ[mad]ا[/mad]سِرَةٞ',
    '79:13': 'فَإِ[ghunnah]نَّ[/ghunnah]مَ[mad]ا[/mad] هِيَ زَ[qalqalah]جۡ[/qalqalah]رَةٞ وَٰحِدَةٞ',
    '79:14': 'فَإِذَ[mad]ا[/mad] هُم بِٱلسَّ[mad]ا[/mad]هِرَةِ',
    '79:15': 'هَلۡ أَتَ[mad]ىٰ[/mad]كَ حَدِ[mad]ي[/mad]ثُ مُ[mad]و[/mad]سَىٰٓ',
    '79:16': 'إِذۡ نَ[mad]ا[/mad]دَ[mad]ىٰ[/mad]هُ رَبُّهُۥ بِٱلۡوَ[mad]ا[/mad]دِ ٱلۡمُقَدَّسِ طُوًى',
    '79:17': 'ٱذۡهَ[qalqalah]بۡ[/qalqalah] إِلَ[mad]ىٰ[/mad] فِرۡعَوۡنَ إِ[ghunnah]نَّ[/ghunnah]هُۥ طَغَىٰ',
    '79:18': 'فَقُلۡ هَل لَّكَ إِلَىٰٓ أَ[ikhfa]ن تَ[/ikhfa]زَكَّىٰ',
    '79:19': 'وَأَهۡدِيَكَ إِلَ[mad]ىٰ[/mad] رَبِّكَ فَتَخۡشَىٰ',
    '79:20': 'فَأَرَ[mad]ىٰ[/mad]هُ ٱلۡأٓيَةَ ٱلۡكُ[qalqalah]بۡ[/qalqalah]رَىٰ',
    '79:22': 'ثُ[ghunnah]مَّ[/ghunnah] أَ[qalqalah]دۡ[/qalqalah]بَرَ يَسۡعَىٰ',
    '79:23': 'فَحَشَرَ فَنَ[mad]ا[/mad]دَىٰ',
    '79:24': 'فَقَ[mad]ا[/mad]لَ أَنَ[mad]ا۠[/mad] رَبُّكُمُ ٱلۡأَعۡلَىٰ',
    '79:25': 'فَأَخَذَهُ ٱللَّهُ نَكَ[mad]ا[/mad]لَ ٱلۡأٓخِرَةِ وَٱلۡأُ[mad]و[/mad]لَىٰٓ',
    '79:26': 'إِ[ghunnah]نَّ[/ghunnah] فِ[mad]ي[/mad] ذَٰلِكَ لَعِ[qalqalah]بۡ[/qalqalah]رَةٗ لِّمَن يَخۡشَىٰٓ',
    '79:27': 'ءَأَ[ikhfa]نتُ[/ikhfa]مۡ أَشَدُّ خَلۡقًا أَمِ ٱلسَّمَآءُۚ بَنَ[mad]ىٰ[/mad]هَا',
    '79:28': 'رَفَعَ سَمۡكَهَ[mad]ا[/mad] فَسَوَّ[mad]ىٰ[/mad]هَا',
    '79:29': 'وَأَغۡطَشَ لَيۡلَهَ[mad]ا[/mad] وَأَخۡرَجَ ضُحَ[mad]ىٰ[/mad]هَا',
    '79:30': 'وَٱلۡأَرۡضَ بَعۡدَ ذَٰلِكَ دَحَ[mad]ىٰ[/mad]هَآ',
    '79:31': 'أَخۡرَجَ مِنۡهَ[mad]ا[/mad] مَآءَهَ[mad]ا[/mad] وَمَرۡعَ[mad]ىٰ[/mad]هَا',
    '79:32': 'وَٱلۡجِبَ[mad]ا[/mad]لَ أَرۡسَ[mad]ىٰ[/mad]هَا',
    '79:33': 'مَ[mad]تَٰ[/mad]عٗا لَّكُمۡ وَلِأَنۡعَٰمِكُمۡ',
    '79:34': 'فَإِذَ[mad]ا[/mad] جَآءَتِ ٱلطَّ[mad]آ[/mad][ghunnah]مَّ[/ghunnah]ةُ ٱلۡكُ[qalqalah]بۡ[/qalqalah]رَىٰ',
    '79:35':
        'يَوۡمَ يَتَذَكَّرُ ٱلۡإِ[ikhfa]نسَٰ[/ikhfa]نُ مَ[mad]ا[/mad] سَعَىٰ',
    '79:36': 'وَبُرِّزَتِ ٱلۡجَحِ[mad]ي[/mad]مُ لِمَن يَرَىٰ',
    '79:37': 'فَأَ[ghunnah]مَّ[/ghunnah][mad]ا[/mad] مَ[ikhfa]ن طَ[/ikhfa]غَىٰ',
    '79:38': 'وَءَاثَرَ ٱلۡحَيَ[mad]وٰ[/mad]ةَ ٱلدُّنۡيَا',
    '79:39':
        'فَإِ[ghunnah]نَّ[/ghunnah] ٱلۡجَحِ[mad]ي[/mad]مَ هِيَ ٱلۡمَأۡوَىٰ',
    '79:40': 'وَأَ[ghunnah]مَّ[/ghunnah][mad]ا[/mad] مَنۡ خَ[mad]ا[/mad]فَ مَقَ[mad]ا[/mad]مَ رَبِّهِۦ وَنَهَى ٱل[ghunnah]نَّ[/ghunnah]فۡسَ عَنِ ٱلۡهَوَىٰ',
    '79:41': 'فَإِ[ghunnah]نَّ[/ghunnah] ٱلۡجَ[ghunnah]نَّ[/ghunnah]ةَ هِيَ ٱلۡمَأۡوَىٰ',
    '79:42': 'يَسۡـَٔلُ[mad]و[/mad]نَكَ عَنِ ٱلسَّ[mad]ا[/mad]عَةِ أَيَّ[mad]ا[/mad]نَ مُرۡسَ[mad]ىٰ[/mad]هَا',
    '79:43': 'فِ[mad]ي[/mad]مَ أَ[ikhfa]نتَ[/ikhfa] مِ[ikhfa]ن ذِ[/ikhfa]كۡرَ[mad]ىٰ[/mad]هَآ',
    '79:44':
        'إِلَ[mad]ىٰ[/mad] رَبِّكَ مُ[ikhfa]نتَ[/ikhfa]هَ[mad]ىٰ[/mad]هَآ',
    '79:45': 'إِ[ghunnah]نَّ[/ghunnah]مَآ أَ[ikhfa]نتَ[/ikhfa] مُ[ikhfa]نذِ[/ikhfa]رُ مَن يَخۡشَ[mad]ىٰ[/mad]هَا',
    '79:46': 'كَأَ[ghunnah]نَّ[/ghunnah]هُمۡ يَوۡمَ يَرَوۡنَهَ[mad]ا[/mad] لَمۡ يَلۡبَثُوٓاْ إِلَّ[mad]ا[/mad] عَشِيَّةً أَوۡ ضُحَ[mad]ىٰ[/mad]هَا',
    '80:2': 'أَ[ikhfa]ن جَ[/ikhfa]آءَهُ ٱلۡأَعۡمَىٰ',
    '80:3': 'وَمَ[mad]ا[/mad] يُ[qalqalah]دۡ[/qalqalah]رِ[mad]ي[/mad]كَ لَعَلَّهُۥ يَزَّكَّىٰٓ',
    '80:4': 'أَوۡ يَذَّكَّرُ فَتَ[ikhfa]نفَ[/ikhfa]عَهُ ٱلذِّكۡرَىٰٓ',
    '80:5': 'أَ[ghunnah]مَّ[/ghunnah][mad]ا[/mad] مَنِ ٱسۡتَغۡنَىٰ',
    '80:6': 'فَأَ[ikhfa]نتَ[/ikhfa] لَهُۥ تَصَدَّىٰ',
    '80:7': 'وَمَ[mad]ا[/mad] عَلَيۡكَ أَلَّ[mad]ا[/mad] يَزَّكَّىٰ',
    '80:8': 'وَأَ[ghunnah]مَّ[/ghunnah][mad]ا[/mad] مَ[ikhfa]ن جَ[/ikhfa]آءَكَ يَسۡعَىٰ',
    '80:10': 'فَأَ[ikhfa]نتَ[/ikhfa] عَنۡهُ تَلَهَّىٰ',
    '80:11': 'كَلَّآ إِ[ghunnah]نَّ[/ghunnah]هَ[mad]ا[/mad] تَذۡكِرَةٞ',
    '80:12': 'فَمَ[ikhfa]ن شَ[/ikhfa]آءَ ذَكَرَهُۥ',
    '80:13': 'فِ[mad]ي[/mad] صُحُفٖ [ghunnah]مُّ[/ghunnah]كَرَّمَةٖ',
    '80:14': '[ghunnah]مَّ[/ghunnah]رۡفُ[mad]و[/mad]عَةٖ [ghunnah]مُّ[/ghunnah]طَهَّرَةِۭ',
    '80:15': 'بِأَيۡدِ[mad]ي[/mad] سَفَرَةٖ',
    '80:16': 'كِرَ[mad]ا[/mad]مِۭ بَرَرَةٖ',
    '80:17': 'قُتِلَ ٱلۡإِ[ikhfa]نسَٰ[/ikhfa]نُ مَآ أَكۡفَرَهُۥ',
    '80:19': 'مِن [ghunnah]نُّ[/ghunnah][qalqalah]طۡ[/qalqalah]فَةٍ خَلَقَهُۥ فَقَدَّرَهُۥ',
    '80:20': 'ثُ[ghunnah]مَّ[/ghunnah] ٱلسَّبِ[mad]ي[/mad]لَ يَسَّرَهُۥ',
    '80:21': 'ثُ[ghunnah]مَّ[/ghunnah] أَمَ[mad]ا[/mad]تَهُۥ فَأَ[qalqalah]قۡ[/qalqalah]بَرَهُۥ',
    '80:22': 'ثُ[ghunnah]مَّ[/ghunnah] إِذَ[mad]ا[/mad] شَآءَ أَ[ikhfa]نشَ[/ikhfa]رَهُۥ',
    '80:23': 'كَلَّ[mad]ا[/mad] لَ[ghunnah]مَّ[/ghunnah][mad]ا[/mad] يَ[qalqalah]قۡ[/qalqalah]ضِ مَآ أَمَرَهُۥ',
    '80:24': 'فَلۡيَ[ikhfa]نظُ[/ikhfa]رِ ٱلۡإِ[ikhfa]نسَٰ[/ikhfa]نُ إِلَ[mad]ىٰ[/mad] طَعَ[mad]ا[/mad]مِهِۦٓ',
    '80:25': 'أَ[ghunnah]نَّ[/ghunnah][mad]ا[/mad] صَبَ[qalqalah]بۡ[/qalqalah]نَ[mad]ا[/mad] ٱلۡمَآءَ صَبّٗا',
    '80:26': 'ثُ[ghunnah]مَّ[/ghunnah] شَقَ[qalqalah]قۡ[/qalqalah]نَ[mad]ا[/mad] ٱلۡأَرۡضَ شَقّٗا',
    '80:27': 'فَأَنۢبَتۡنَ[mad]ا[/mad] فِ[mad]ي[/mad]هَ[mad]ا[/mad] حَبّٗا',
    '80:29': 'وَزَيۡتُ[mad]و[/mad]نٗا وَنَخۡلٗا',
    '80:31': 'وَ[mad]فَٰ[/mad]كِهَةٗ وَأَبّٗا',
    '80:32':
        '[ghunnah]مَّ[/ghunnah][mad]تَٰ[/mad]عٗا لَّكُمۡ وَلِأَنۡعَٰمِكُمۡ',
    '80:33': 'فَإِذَ[mad]ا[/mad] جَآءَتِ ٱلصَّ[mad]آ[/mad]خَّةُ',
    '80:34': 'يَوۡمَ يَفِرُّ ٱلۡمَرۡءُ مِنۡ أَخِ[mad]ي[/mad]هِ',
    '80:35': 'وَأُ[ghunnah]مِّ[/ghunnah]هِۦ وَأَبِ[mad]ي[/mad]هِ',
    '80:36': 'وَ[mad]صَٰ[/mad]حِبَتِهِۦ وَبَنِ[mad]ي[/mad]هِ',
    '80:37': 'لِكُلِّ ٱمۡرِ[mad]يٕٖ[/mad] [ghunnah]مِّ[/ghunnah]نۡهُمۡ يَوۡمَئِذٖ شَأۡنٞ يُغۡنِ[mad]ي[/mad]هِ',
    '80:38': 'وُجُ[mad]و[/mad]هٞ يَوۡمَئِذٖ [ghunnah]مُّ[/ghunnah]سۡفِرَةٞ',
    '80:39': 'ضَ[mad]ا[/mad]حِكَةٞ [ghunnah]مُّ[/ghunnah]سۡتَ[qalqalah]بۡ[/qalqalah]شِرَةٞ',
    '80:40': 'وَوُجُ[mad]و[/mad]هٞ يَوۡمَئِذٍ عَلَيۡهَ[mad]ا[/mad] غَبَرَةٞ',
    '80:41': 'تَرۡهَقُهَ[mad]ا[/mad] قَتَرَةٌ',
    '80:42': 'أُ[mad]وْ[/mad]لَـٰٓئِكَ هُمُ ٱلۡكَفَرَةُ ٱلۡفَجَرَةُ',
    '81:1': 'إِذَ[mad]ا[/mad] ٱلشَّمۡسُ كُوِّرَتۡ',
    '81:2': 'وَإِذَ[mad]ا[/mad] ٱل[ghunnah]نُّ[/ghunnah]جُ[mad]و[/mad]مُ ٱ[ikhfa]نكَ[/ikhfa]دَرَتۡ',
    '81:3': 'وَإِذَ[mad]ا[/mad] ٱلۡجِبَ[mad]ا[/mad]لُ سُيِّرَتۡ',
    '81:4': 'وَإِذَ[mad]ا[/mad] ٱلۡعِشَ[mad]ا[/mad]رُ عُطِّلَتۡ',
    '81:5': 'وَإِذَ[mad]ا[/mad] ٱلۡوُحُ[mad]و[/mad]شُ حُشِرَتۡ',
    '81:6': 'وَإِذَ[mad]ا[/mad] ٱلۡبِحَ[mad]ا[/mad]رُ سُجِّرَتۡ',
    '81:7':
        'وَإِذَ[mad]ا[/mad] ٱل[ghunnah]نُّ[/ghunnah]فُ[mad]و[/mad]سُ زُوِّجَتۡ',
    '81:8': 'وَإِذَ[mad]ا[/mad] ٱلۡمَوۡءُۥدَةُ سُئِلَتۡ',
    '81:10': 'وَإِذَ[mad]ا[/mad] ٱلصُّحُفُ نُشِرَتۡ',
    '81:11': 'وَإِذَ[mad]ا[/mad] ٱلسَّمَآءُ كُشِطَتۡ',
    '81:12': 'وَإِذَ[mad]ا[/mad] ٱلۡجَحِ[mad]ي[/mad]مُ سُعِّرَتۡ',
    '81:13': 'وَإِذَ[mad]ا[/mad] ٱلۡجَ[ghunnah]نَّ[/ghunnah]ةُ أُزۡلِفَتۡ',
    '81:14': 'عَلِمَتۡ نَفۡسٞ [ghunnah]مَّ[/ghunnah]آ أَحۡضَرَتۡ',
    '81:15':
        'فَلَآ أُ[qalqalah]قۡ[/qalqalah]سِمُ بِٱلۡخُ[ghunnah]نَّ[/ghunnah]سِ',
    '81:16': 'ٱلۡجَوَ[mad]ا[/mad]رِ ٱلۡكُ[ghunnah]نَّ[/ghunnah]سِ',
    '81:17': 'وَٱلَّيۡلِ إِذَ[mad]ا[/mad] عَسۡعَسَ',
    '81:18': 'وَٱلصُّ[qalqalah]بۡ[/qalqalah]حِ إِذَ[mad]ا[/mad] تَنَفَّسَ',
    '81:19': 'إِ[ghunnah]نَّ[/ghunnah]هُۥ لَقَوۡلُ رَسُ[mad]و[/mad]لٖ كَرِ[mad]ي[/mad]مٖ',
    '81:20': 'ذِ[mad]ي[/mad] قُوَّةٍ عِ[ikhfa]ندَ[/ikhfa] ذِ[mad]ي[/mad] ٱلۡعَرۡشِ مَكِ[mad]ي[/mad]نٖ',
    '81:21': '[ghunnah]مُّ[/ghunnah]طَ[mad]ا[/mad]عٖ ثَ[ghunnah]مَّ[/ghunnah] أَمِ[mad]ي[/mad]نٖ',
    '81:22': 'وَمَ[mad]ا[/mad] صَ[mad]ا[/mad]حِبُكُم بِمَ[qalqalah]جۡ[/qalqalah]نُ[mad]و[/mad]نٖ',
    '81:23': 'وَلَقَ[qalqalah]دۡ[/qalqalah] رَءَاهُ بِٱلۡأُفُقِ ٱلۡمُبِ[mad]ي[/mad]نِ',
    '81:24': 'وَمَ[mad]ا[/mad] هُوَ عَلَى ٱلۡغَيۡبِ بِضَنِ[mad]ي[/mad]نٖ',
    '81:25': 'وَمَ[mad]ا[/mad] هُوَ بِقَوۡلِ شَيۡطَٰ[idgham]نٖ رَّ[/idgham]جِ[mad]ي[/mad]مٖ',
    '81:26': 'فَأَيۡنَ تَذۡهَبُ[mad]و[/mad]نَ',
    '81:27': 'إِنۡ هُوَ إِلَّ[mad]ا[/mad] ذِكۡرٞ لِّلۡعَٰلَمِ[mad]ي[/mad]نَ',
    '81:28': 'لِمَ[ikhfa]ن شَ[/ikhfa]آءَ مِ[ikhfa]نكُ[/ikhfa]مۡ أَن يَسۡتَقِ[mad]ي[/mad]مَ',
    '81:29': 'وَمَ[mad]ا[/mad] تَشَآءُ[mad]و[/mad]نَ إِلَّآ أَن يَشَآءَ ٱللَّهُ رَبُّ ٱلۡعَٰلَمِ[mad]ي[/mad]نَ',
    '82:1': 'إِذَ[mad]ا[/mad] ٱلسَّمَآءُ ٱ[ikhfa]نفَ[/ikhfa]طَرَتۡ',
    '82:2':
        'وَإِذَ[mad]ا[/mad] ٱلۡكَوَ[mad]ا[/mad]كِبُ ٱ[ikhfa]نتَ[/ikhfa]ثَرَتۡ',
    '82:3': 'وَإِذَ[mad]ا[/mad] ٱلۡبِحَ[mad]ا[/mad]رُ فُجِّرَتۡ',
  };

  static final List<TajwidItem> items = <TajwidItem>[
    _lesson(
      '1:1',
      'Mad Thabi’i',
      'Panjangkan مَٰ pada ٱلرَّحۡمَٰنِ dan يمِ pada ٱلرَّحِيمِ dua harakat.',
    ),
    _lesson(
      '1:2',
      'Mad Thabi’i',
      'Panjangkan ya pada ٱلۡعَٰلَمِينَ dua harakat.',
    ),
    _lesson(
      '1:3',
      'Mad Thabi’i',
      'Panjangkan مَٰ pada ٱلرَّحۡمَٰنِ dan يمِ pada ٱلرَّحِيمِ dua harakat.',
    ),
    _lesson('1:4', 'Mad Thabi’i', 'Panjangkan ya pada ٱلدِّينِ dua harakat.'),
    _lesson(
      '1:5',
      'Mad Thabi’i',
      'Panjangkan ya pada نَسۡتَعِينُ dua harakat.',
    ),
    _lesson(
      '1:6',
      'Mad Thabi’i',
      'Panjangkan ya pada ٱلۡمُسۡتَقِيمَ dua harakat.',
    ),
    _lesson('1:7', 'Mad Lazim', 'Mad lazim pada ٱلضَّآلِّينَ dibaca panjang.'),
    _lesson('2:1', 'Mad Lazim', 'Huruf muqattaah الٓمٓ dibaca mad lazim.'),
    _lesson(
      '2:2',
      'Mad Thabi’i',
      'Panjangkan ya pada لِّلۡمُتَّقِينَ dua harakat.',
    ),
    _lesson(
      '2:3',
      'Ikhfa',
      'Nun sukun pada يُنفِقُونَ bertemu fa (ikhfa). Mim bertasydid pada '
          'وَمِمَّا dan qaf sukun pada رَزَقۡنَٰهُمۡ juga ditandai.',
    ),
    _lesson(
      '2:4',
      'Ikhfa',
      'Nun sukun pada أُنزِلَ (dua kali) dan مِن قَبۡلِكَ bertemu huruf '
          'ikhfa.',
    ),
    _lesson(
      '2:5',
      'Idgham Bilaghunnah',
      'Nun sukun pada مِّن رَّبِّهِمۡ melebur ke ra tanpa dengung.',
    ),
    _lesson(
      '103:2',
      'Ghunnah',
      'Nun bertasydid pada إِنَّ dibaca ghunnah; nun sukun pada ٱلۡإِنسَٰنَ '
          'bertemu sin dibaca ikhfa.',
    ),
    _lesson('105:1', 'Mad Thabi’i', 'Panjangkan ya pada ٱلۡفِيلِ dua harakat.'),
    _lesson('105:2', 'Qalqalah', 'Jeem sukun pada يَجۡعَلۡ dibaca qalqalah.'),
    _lesson(
      '105:3',
      'Mad Thabi’i',
      'Panjangkan ya pada أَبَابِيلَ dua harakat.',
    ),
    _lesson(
      '105:4',
      'Ikhfa',
      'Meem bertasydid pada مِّن dibaca ghunnah; nun sukun bertemu sin '
          'dibaca ikhfa.',
    ),
    _lesson(
      '105:5',
      'Ghunnah',
      'Meem bertasydid pada مَّأۡكُولِۭ dibaca ghunnah.',
    ),
    _lesson(
      '106:1',
      'Mad Thabi’i',
      'Panjangkan ya pada لِإِيلَٰفِ dua harakat.',
    ),
    _lesson(
      '106:4',
      'Ikhfa',
      'Meem bertasydid pada مِّن (dua kali) dibaca ghunnah; nun sukun '
          'bertemu jeem dan kha dibaca ikhfa.',
    ),
    _lesson(
      '107:1',
      'Mad Thabi’i',
      'Panjangkan ya pada بِٱلدِّينِ dua harakat.',
    ),
    _lesson(
      '107:2',
      'Mad Thabi’i',
      'Panjangkan ya pada ٱلۡيَتِيمَ dua harakat.',
    ),
    _lesson(
      '107:3',
      'Mad Thabi’i',
      'Panjangkan ya pada ٱلۡمِسۡكِينِ dua harakat.',
    ),
    _lesson(
      '107:4',
      'Idgham Bilaghunnah',
      'Tanwin pada فَوَيۡلٞ melebur ke lam tanpa dengung; ya pada '
          'ٱلۡمُصَلِّينَ juga ditandai sebagai mad.',
    ),
    _lesson('107:5', 'Ikhfa', 'Nun sukun pada عَن bertemu sad dibaca ikhfa.'),
    _lesson(
      '107:7',
      'Mad Thabi’i',
      'Panjangkan waw mad pada يَمۡنَعُونَ dan ٱلۡمَاعُونَ.',
    ),
    _lesson(
      '108:1',
      'Ghunnah',
      'Nun bertasydid pada إِنَّآ dibaca ghunnah; mad pada نَٰكَ juga '
          'ditandai.',
    ),
    _lesson(
      '108:3',
      'Ghunnah',
      'Nun bertasydid pada إِنَّ dibaca ghunnah dua harakat.',
    ),
    _lesson(
      '112:1',
      'Qalqalah',
      'Dal pada أَحَدٌ dibaca memantul karena waqf di akhir ayat.',
    ),
    _lesson(
      '112:3',
      'Qalqalah',
      'Dal sukun pada يَلِدۡ dan يُولَدۡ dibaca qalqalah.',
    ),
    _lesson(
      '112:4',
      'Idgham Bilaghunnah',
      'Nun sukun pada يَكُن لَّهُۥ melebur ke lam tanpa dengung; dal pada '
          'أَحَدُۢ memantul.',
    ),
    _lesson(
      '113:1',
      'Qalqalah',
      'Qaf pada ٱلۡفَلَقِ dibaca memantul saat waqf.',
    ),
    _lesson(
      '113:2',
      'Ikhfa',
      'Nun sukun pada مِن شَرِّ bertemu syin, dibaca ikhfa.',
    ),
    _lesson(
      '113:3',
      'Ikhfa',
      'Nun sukun pada مِن شَرِّ bertemu syin, dibaca ikhfa.',
    ),
    _lesson(
      '113:4',
      'Ghunnah',
      'Nun bertasydid pada ٱلنَّفَّـٰثَٰتِ dibaca ghunnah.',
    ),
    _lesson(
      '114:1',
      'Ghunnah',
      'Nun bertasydid pada ٱلنَّاسِ dibaca ghunnah; alif setelahnya mad '
          'thabi’i.',
    ),
    _lesson(
      '114:4',
      'Ikhfa',
      'Nun sukun pada مِن شَرِّ dibaca ikhfa; nun bertasydid pada '
          'ٱلۡخَنَّاسِ dibaca ghunnah.',
    ),
    _lesson(
      '114:6',
      'Ghunnah',
      'Nun bertasydid pada ٱلۡجِنَّةِ dan ٱلنَّاسِ dibaca ghunnah.',
    ),
    _lesson(
      '2:6',
      'Ikhfa',
      'Nun sukun pada أَنذَرۡ dan تُنذِرۡ bertemu dhal dibaca ikhfa; '
          'ghunnah pada إِنَّ juga ditandai.',
    ),
    _lesson(
      '2:7',
      'Mad Thabi’i',
      'Mad pada غِشَٰوَة, عَذَاب, dan عَظِيم dibaca dua harakat.',
    ),
    _lesson(
      '2:8',
      'Ghunnah',
      'Nun bertasydid pada ٱلنَّاسِ dibaca ghunnah; mad pada ءَامَنَّا juga '
          'ditandai.',
    ),
    _lesson(
      '2:9',
      'Ikhfa',
      'Nun sukun pada أَنفُسَهُمۡ bertemu fa dibaca ikhfa; mad pada '
          'ءَامَنُواْ juga ditandai.',
    ),
    _lesson(
      '2:10',
      'Ghunnah',
      'Mim bertasydid pada مَّرَضٗا dibaca ghunnah; mad pada عَذَاب dan '
          'أَلِيم juga ditandai.',
    ),
    _lesson(
      '101:7',
      'Idgham Bilaghunnah',
      'Tanwin pada عِيشَةٖ melebur ke ra tanpa dengung; mad pada فِي juga '
          'ditandai.',
    ),
    _lesson(
      '102:8',
      'Ghunnah',
      'Mim bertasydid pada ثُمَّ dan nun bertasydid pada لَتُسۡـَٔلُنَّ '
          'serta ٱلنَّعِيمِ dibaca ghunnah.',
    ),
    _lesson(
      '103:3',
      'Mad Thabi’i',
      'Mad pada ٱلَّذِينَ dan ٱلصَّـٰلِحَٰتِ dibaca dua harakat.',
    ),
    _lesson(
      '104:1',
      'Idgham Bilaghunnah',
      'Tanwin pada وَيۡلٞ dan هُمَزَةٖ melebur ke lam tanpa dengung.',
    ),
    _lesson(
      '106:2',
      'Mad Thabi’i',
      'Mad pada ٱلشِّتَآءِ dan ٱلصَّيۡفِ dibaca dua harakat.',
    ),
    _lesson(
      '106:3',
      'Mad Thabi’i',
      'Mad pada هَٰذَا dan ٱلۡبَيۡتِ dibaca dua harakat.',
    ),
    _lesson('107:6', 'Mad Thabi’i', 'Mad pada يُرَآءُونَ dibaca dua harakat.'),
    _lesson(
      '109:1',
      'Mad Thabi’i',
      'Mad pada يَـٰٓأَيُّهَا dan ٱلۡكَٰفِرُونَ dibaca dua harakat.',
    ),
    _lesson(
      '109:6',
      'Mad Thabi’i',
      'Mad pada دِينُكُمۡ dan دِينِ dibaca dua harakat.',
    ),
    _lesson(
      '110:1',
      'Mad Thabi’i',
      'Mad pada إِذَا dan جَآءَ dibaca dua harakat.',
    ),
    _lesson(
      '111:1',
      'Mad Thabi’i',
      'Mad pada يَدَآ dan أَبِي dibaca dua harakat.',
    ),
    _lesson(
      '113:5',
      'Ikhfa',
      'Nun sukun pada مِن شَرِّ bertemu syin dibaca ikhfa.',
    ),
    _lesson('114:2', 'Ghunnah', 'Nun bertasydid pada ٱلنَّاسِ dibaca ghunnah.'),
    _lesson('114:3', 'Ghunnah', 'Nun bertasydid pada ٱلنَّاسِ dibaca ghunnah.'),
    _lesson('114:5', 'Ghunnah', 'Nun bertasydid pada ٱلنَّاسِ dibaca ghunnah.'),
    // Batch Juz 30 lanjutan (2026-11-21): penyelesaian surah pendek.
    _lesson(
      '101:1',
      'Mad Thabi’i',
      'Mad pada قَا dalam ٱلۡقَارِعَةُ dibaca dua harakat.',
    ),
    _lesson(
      '101:2',
      'Mad Thabi’i',
      'Mad pada مَا dan قَا dalam ٱلۡقَارِعَةُ dibaca dua harakat.',
    ),
    _lesson(
      '101:3',
      'Mad Thabi’i',
      'Mad pada مَا pada klausa kedua dan قَا dalam ٱلۡقَارِعَةُ dibaca dua harakat.',
    ),
    _lesson(
      '101:4',
      'Ghunnah',
      'Nun bertasydid pada ٱلنَّاسُ dibaca ghunnah; mad pada ثُو juga ditandai.',
    ),
    _lesson(
      '101:5',
      'Ikhfa',
      'Nun sukun pada ٱلۡمَنفُوشِ bertemu fa dibaca ikhfa; mad pada كُو dan بَا juga ditandai.',
    ),
    _lesson(
      '101:6',
      'Ghunnah',
      'Mim bertasydid pada أَمَّا dibaca ghunnah; nun sukun pada مَن ثَقُلَتۡ bertemu tha dibaca ikhfa; mad pada زِي juga ditandai.',
    ),
    _lesson(
      '101:8',
      'Ghunnah',
      'Mim bertasydid pada أَمَّا dibaca ghunnah; nun sukun pada مَنۡ خَفَّتۡ bertemu kha dibaca ikhfa; mad pada زِي juga ditandai.',
    ),
    _lesson(
      '101:9',
      'Ghunnah',
      'Mim bertasydid pada أُمُّهُۥ dibaca ghunnah; mad pada هَا dalam هَاوِيَة juga ditandai.',
    ),
    _lesson(
      '101:10',
      'Mad Thabi’i',
      'Mad pada مَا sebelum هِيَهۡ dibaca dua harakat.',
    ),
    _lesson(
      '101:11',
      'Mad Thabi’i',
      'Mad pada نَا dan حَا dalam نَارٌ حَامِيَة dibaca dua harakat.',
    ),
    _lesson(
      '102:1',
      'Mad Thabi’i',
      'Mad pada هَىٰ dan كَا dalam أَلۡهَىٰكُمُ ٱلتَّكَاثُرُ dibaca dua harakat.',
    ),
    _lesson(
      '102:2',
      'Mad Thabi’i',
      'Mad pada ىٰ dalam حَتَّىٰ dan قَا dalam ٱلۡمَقَابِرَ dibaca dua harakat.',
    ),
    _lesson(
      '102:3',
      'Mad Thabi’i',
      'Mad pada لَّا dan مُو dalam تَعۡلَمُونَ dibaca dua harakat.',
    ),
    _lesson(
      '102:4',
      'Ghunnah',
      'Mim bertasydid pada ثُمَّ dibaca ghunnah; mad pada لَّا dan مُو juga ditandai.',
    ),
    _lesson(
      '102:5',
      'Mad Thabi’i',
      'Mad pada لَّا, مُو, dan قِي dalam ٱلۡيَقِينِ dibaca dua harakat.',
    ),
    _lesson(
      '102:6',
      'Ghunnah',
      'Nun bertasydid pada لَتَرَوُنَّ dibaca ghunnah; mad pada حِي juga ditandai.',
    ),
    _lesson(
      '102:7',
      'Ghunnah',
      'Mim bertasydid pada ثُمَّ dan nun bertasydid pada لَتَرَوُنَّهَا dibaca ghunnah; mad pada قِي juga ditandai.',
    ),
    _lesson(
      '104:2',
      'Mad Thabi’i',
      'Mad pada ذِي dan مَا dalam مَالًا dibaca dua harakat.',
    ),
    _lesson(
      '104:3',
      'Ghunnah',
      'Nun bertasydid pada أَنَّ dibaca ghunnah; mad pada مَا juga ditandai.',
    ),
    _lesson(
      '104:4',
      'Ghunnah',
      'Mad pada لَّا; nun bertasydid pada لَيُنۢبَذَنَّ dibaca ghunnah. Iqlab pada يُنۢبَ belum ditandai pada anotasi manual ini; hukum Iqlab kini didukung generator.',
    ),
    _lesson(
      '104:5',
      'Mad Thabi’i',
      'Mad pada مَا sebelum ٱلۡحُطَمَةُ dibaca dua harakat.',
    ),
    _lesson(
      '104:6',
      'Mad Thabi’i',
      'Mad pada نَا dan مُو dalam ٱلۡمُوقَدَةُ dibaca dua harakat.',
    ),
    _lesson(
      '104:7',
      'Mad Thabi’i',
      'Mad pada تِي dalam ٱلَّتِي dibaca dua harakat.',
    ),
    _lesson(
      '104:8',
      'Ghunnah',
      'Nun bertasydid pada إِنَّ dan mim bertasydid pada مُّؤۡصَدَةٞ dibaca ghunnah.',
    ),
    _lesson(
      '104:9',
      'Ghunnah',
      'Mad pada فِي; mim bertasydid pada مُّمَدَّدَةِ dibaca ghunnah.',
    ),
    _lesson(
      '109:2',
      'Mad Thabi’i',
      'Mad pada مَا dan دُو dalam تَعۡبُدُونَ dibaca dua harakat.',
    ),
    _lesson(
      '109:3',
      'Ikhfa',
      'Nun sukun pada أَنتُمۡ bertemu ta dibaca ikhfa; mad pada دُو juga ditandai.',
    ),
    _lesson(
      '109:4',
      'Ghunnah',
      'Mim bertasydid pada مَّا dibaca ghunnah; mad pada نَا dan عَا juga ditandai.',
    ),
    _lesson(
      '109:5',
      'Ikhfa',
      'Nun sukun pada أَنتُمۡ bertemu ta dibaca ikhfa; mad pada دُو juga ditandai.',
    ),
    _lesson(
      '110:2',
      'Ghunnah',
      'Nun bertasydid pada ٱلنَّاسَ dibaca ghunnah; mad pada لُو, فِي, دِي, dan وَا juga ditandai.',
    ),
    _lesson(
      '110:3',
      'Ghunnah',
      'Nun bertasydid pada إِنَّ dibaca ghunnah; mad pada كَا dan وَّا juga ditandai.',
    ),
    _lesson(
      '111:2',
      'Mad Thabi’i',
      'Mad pada مَا dalam مَالُهُ dan مَا di akhir ayat dibaca dua harakat.',
    ),
    _lesson(
      '111:3',
      'Mad Thabi’i',
      'Mad pada نَا dalam نَارًا dan ذَا dalam ذَاتَ dibaca dua harakat.',
    ),
    _lesson(
      '111:4',
      'Ghunnah',
      'Mim bertasydid pada حَمَّالَةَ dibaca ghunnah.',
    ),
    _lesson(
      '111:5',
      'Ghunnah',
      'Mad pada فِي, جِي, dan هَا; mim bertasydid pada مِّن dan مَّسَدِ dibaca ghunnah.',
    ),
    _lesson(
      '112:2',
      'Qalqalah',
      'Dal pada ٱلصَّمَدُ dibaca qalqalah saat waqf di akhir ayat.',
    ),
    // Batch Juz 30 lanjutan (2026-11-21): Az-Zalzalah, Al-'Adiyat, Al-'Ashr.
    _lesson(
      '99:1',
      'Mad Thabi’i',
      'Mad pada إِذَا, زِلۡزَا, dan لَهَا dibaca dua harakat.',
    ),
    _lesson(
      '99:2',
      'Mad Thabi’i',
      'Mad pada أَثۡقَا dan لَهَا dibaca dua harakat.',
    ),
    _lesson(
      '99:3',
      'Ikhfa',
      'Nun sukun pada ٱلۡإِنسَٰنُ bertemu sin dibaca ikhfa; mad pada وَقَا dan مَا juga ditandai.',
    ),
    _lesson(
      '99:4',
      'Mad Thabi’i',
      'Mad pada أَخۡبَا dan رَهَا dibaca dua harakat.',
    ),
    _lesson(
      '99:5',
      'Ghunnah',
      'Nun bertasydid pada أَنَّ dan رَبَّكَ dibaca ghunnah.',
    ),
    _lesson(
      '99:6',
      'Ghunnah',
      'Nun bertasydid pada ٱلنَّاسُ dibaca ghunnah; nun sukun pada لِّيُرَوۡاْ bertemu lam dibaca idgham bilaghunnah; mad pada أَعۡمَٰ dan لَهُمۡ juga ditandai.',
    ),
    _lesson(
      '99:7',
      'Ikhfa',
      'Nun sukun pada مَن يَعۡمَلۡ bertemu ya dibaca ikhfa; mad pada مِثۡقَا juga ditandai.',
    ),
    _lesson(
      '99:8',
      'Ikhfa',
      'Nun sukun pada مَن يَعۡمَلۡ bertemu ya dibaca ikhfa; mad pada مِثۡقَا juga ditandai.',
    ),
    _lesson(
      '100:1',
      'Qalqalah',
      'Ba sukun pada ضَبۡحٗا dibaca qalqalah; mad pada عَٰ juga ditandai.',
    ),
    _lesson(
      '100:2',
      'Qalqalah',
      'Dal sukun pada قَدۡحٗا dibaca qalqalah; mad pada مُو juga ditandai.',
    ),
    _lesson(
      '100:3',
      'Qalqalah',
      'Ba sukun pada صُبۡحٗا dibaca qalqalah; mad pada غِي juga ditandai.',
    ),
    _lesson('100:4', 'Qalqalah', 'Qaf sukun pada نَقۡعٗا dibaca qalqalah.'),
    _lesson(
      '100:6',
      'Ghunnah',
      'Nun bertasydid pada إِنَّ dibaca ghunnah; nun sukun pada ٱلۡإِنسَٰنَ bertemu sin dibaca ikhfa.',
    ),
    _lesson(
      '100:7',
      'Ghunnah',
      'Nun bertasydid pada وَإِنَّهُۥ dibaca ghunnah; mad pada ذَٰ juga ditandai.',
    ),
    _lesson(
      '100:8',
      'Ghunnah',
      'Nun bertasydid pada وَإِنَّهُۥ dibaca ghunnah; mad pada دِي juga ditandai.',
    ),
    _lesson(
      '100:9',
      'Mad Thabi’i',
      'Mad pada أَفَلَا, إِذَا, مَا, dan فِي dibaca dua harakat.',
    ),
    _lesson(
      '100:10',
      'Mad Thabi’i',
      'Mad pada مَا, فِي, dan دُو dibaca dua harakat.',
    ),
    _lesson(
      '100:11',
      'Ghunnah',
      'Nun bertasydid pada إِنَّ dibaca ghunnah; nun sukun pada لَّخَبِيرُ bertemu lam dibaca idgham bilaghunnah.',
    ),
    _lesson('103:1', 'Qalqalah', 'Sad sukun pada وَٱلۡعَصۡرِ dibaca qalqalah.'),
    // Batch Juz 30 lanjutan (2026-11-21): Asy-Syarh, At-Tin, Al-Qadr, Al-Kausar.
    _lesson('94:1', 'Qalqalah', 'Dal sukun pada صَدۡرَكَ dibaca qalqalah.'),
    _lesson(
      '94:2',
      'Ikhfa',
      'Nun sukun pada عَنكَ bertemu kaf dibaca ikhfa; mad pada نَا juga ditandai.',
    ),
    _lesson(
      '94:3',
      'Ikhfa',
      'Nun sukun pada أَنقَضَ bertemu qaf dibaca ikhfa; mad pada ذِي juga ditandai.',
    ),
    _lesson(
      '94:4',
      'Mad Thabi’i',
      'Mad pada نَا dalam وَرَفَعۡنَا dibaca dua harakat.',
    ),
    _lesson(
      '94:5',
      'Ghunnah',
      'Nun bertasydid pada إِنَّ dibaca ghunnah; mad pada رًا juga ditandai.',
    ),
    _lesson(
      '94:6',
      'Ghunnah',
      'Nun bertasydid pada إِنَّ dibaca ghunnah; mad pada رٗا juga ditandai.',
    ),
    _lesson(
      '94:7',
      'Ikhfa',
      'Nun sukun pada فَٱنصَبۡ bertemu sad dibaca ikhfa; ba sukun qalqalah dan mad pada ذَا juga ditandai.',
    ),
    _lesson(
      '94:8',
      'Mad Thabi’i',
      'Mad pada ىٰ dalam وَإِلَىٰ dibaca dua harakat.',
    ),
    _lesson(
      '95:1',
      'Mad Thabi’i',
      'Mad pada تِّي, زَّيۡ, dan تُو dibaca dua harakat.',
    ),
    _lesson(
      '95:2',
      'Mad Thabi’i',
      'Mad pada طُو, سِي, dan نِي dibaca dua harakat.',
    ),
    _lesson(
      '95:3',
      'Mad Thabi’i',
      'Mad pada هَٰ, ذَا, dan مِي dibaca dua harakat.',
    ),
    _lesson(
      '95:4',
      'Qalqalah',
      'Qaf dan dal sukun pada لَقَدۡ, خَلَقۡنَا, dan تَقۡوِيم dibaca qalqalah; nun sukun pada ٱلۡإِنسَٰنَ ikhfa; mad pada نَا, فِيٓ, dan يمٖ juga ditandai.',
    ),
    _lesson(
      '95:5',
      'Ghunnah',
      'Mim bertasydid pada ثُمَّ dibaca ghunnah; dal sukun pada رَدَدۡنَٰهُ qalqalah; mad pada سَٰفِ dan لِي juga ditandai.',
    ),
    _lesson(
      '95:6',
      'Mad Thabi’i',
      'Mad pada ذِي, نُو, حَٰ, غَيۡ, dan نُو; jim sukun pada أَجۡرٌ qalqalah.',
    ),
    _lesson('95:7', 'Mad Thabi’i', 'Mad pada مَا dan دِّي dibaca dua harakat.'),
    _lesson(
      '95:8',
      'Mad Thabi’i',
      'Mad pada لَيۡ, حَٰكِ, dan مِي dibaca dua harakat.',
    ),
    _lesson(
      '97:1',
      'Ikhfa',
      'Nun sukun pada أَنزَلَ bertemu zay dibaca ikhfa; ghunnah pada إِنَّ; mad pada فِي dan لَيۡ juga ditandai.',
    ),
    _lesson(
      '97:2',
      'Mad Thabi’i',
      'Mad pada مَآ, رَىٰ, مَا, dan لَيۡ dibaca dua harakat.',
    ),
    _lesson(
      '97:3',
      'Ghunnah',
      'Mim bertasydid pada مِّنۡ dibaca ghunnah; mad pada لَيۡ dan خَيۡ juga ditandai.',
    ),
    _lesson(
      '97:4',
      'Ghunnah',
      'Mim bertasydid pada مِّنۡ dibaca ghunnah; nun sukun pada مِّن كُلِّ bertemu kaf ikhfa; mad pada فِي dan هَا juga ditandai.',
    ),
    _lesson(
      '97:5',
      'Qalqalah',
      'Ta dan jim sukun pada مَطۡلَعِ dan ٱلۡفَجۡرِ dibaca qalqalah; mad pada سَلَٰ dan تَّىٰ juga ditandai.',
    ),
    _lesson(
      '78:1',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:2',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:3',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:4',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:5',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:6',
      'Qalqalah',
      'Anotasi otomatis tervalidasi (Qalqalah). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:7',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:8',
      'Qalqalah',
      'Anotasi otomatis tervalidasi (Qalqalah). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:9',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:10',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:11',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:12',
      'Qalqalah',
      'Anotasi otomatis tervalidasi (Qalqalah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:13',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:14',
      'Ikhfa',
      'Anotasi otomatis tervalidasi (Ikhfa, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:15',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:16',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:17',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:18',
      'Ikhfa',
      'Anotasi otomatis tervalidasi (Ikhfa, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:19',
      'Qalqalah',
      'Anotasi otomatis tervalidasi (Qalqalah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:20',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:21',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:22',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:23',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:24',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:25',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:26',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:27',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:28',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:30',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:31',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:33',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:34',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:35',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:36',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Idgham Bilaghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:37',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:38',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:39',
      'Ikhfa',
      'Anotasi otomatis tervalidasi (Ikhfa, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '78:40',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Ikhfa, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:1',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:2',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:3',
      'Qalqalah',
      'Anotasi otomatis tervalidasi (Qalqalah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:4',
      'Qalqalah',
      'Anotasi otomatis tervalidasi (Qalqalah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:6',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:7',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:8',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:9',
      'Qalqalah',
      'Anotasi otomatis tervalidasi (Qalqalah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:10',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:11',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:12',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:13',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Qalqalah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:14',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:15',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:16',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:17',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Qalqalah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:18',
      'Ikhfa',
      'Anotasi otomatis tervalidasi (Ikhfa). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:19',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:20',
      'Qalqalah',
      'Anotasi otomatis tervalidasi (Qalqalah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:22',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Qalqalah). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:23',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:24',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:25',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:26',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Qalqalah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:27',
      'Ikhfa',
      'Anotasi otomatis tervalidasi (Ikhfa, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:28',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:29',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:30',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:31',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:32',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:33',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:34',
      'Mad Lazim',
      'Anotasi otomatis tervalidasi (Mad Lazim, Ghunnah, Qalqalah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:35',
      'Ikhfa',
      'Anotasi otomatis tervalidasi (Ikhfa, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:36',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:37',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Ikhfa, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:38',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:39',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:40',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:41',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:42',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:43',
      'Ikhfa',
      'Anotasi otomatis tervalidasi (Ikhfa, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:44',
      'Ikhfa',
      'Anotasi otomatis tervalidasi (Ikhfa, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:45',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Ikhfa, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '79:46',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:2',
      'Ikhfa',
      'Anotasi otomatis tervalidasi (Ikhfa). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:3',
      'Qalqalah',
      'Anotasi otomatis tervalidasi (Qalqalah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:4',
      'Ikhfa',
      'Anotasi otomatis tervalidasi (Ikhfa). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:5',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:6',
      'Ikhfa',
      'Anotasi otomatis tervalidasi (Ikhfa). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:7',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:8',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Ikhfa, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:10',
      'Ikhfa',
      'Anotasi otomatis tervalidasi (Ikhfa). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:11',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:12',
      'Ikhfa',
      'Anotasi otomatis tervalidasi (Ikhfa). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:13',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:14',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:15',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:16',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:17',
      'Ikhfa',
      'Anotasi otomatis tervalidasi (Ikhfa). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:19',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Qalqalah). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:20',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:21',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Qalqalah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:22',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Ikhfa, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:23',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Qalqalah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:24',
      'Ikhfa',
      'Anotasi otomatis tervalidasi (Ikhfa, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:25',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Qalqalah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:26',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Qalqalah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:27',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:29',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:31',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:32',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:33',
      'Mad Lazim',
      'Anotasi otomatis tervalidasi (Mad Lazim, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:34',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:35',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:36',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:37',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:38',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:39',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Qalqalah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:40',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:41',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '80:42',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '81:1',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '81:2',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Ikhfa, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '81:3',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '81:4',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '81:5',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '81:6',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '81:7',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '81:8',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '81:10',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '81:11',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '81:12',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '81:13',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '81:14',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '81:15',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Qalqalah). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '81:16',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '81:17',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '81:18',
      'Qalqalah',
      'Anotasi otomatis tervalidasi (Qalqalah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '81:19',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '81:20',
      'Ikhfa',
      'Anotasi otomatis tervalidasi (Ikhfa, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '81:21',
      'Ghunnah',
      'Anotasi otomatis tervalidasi (Ghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '81:22',
      'Qalqalah',
      'Anotasi otomatis tervalidasi (Qalqalah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '81:23',
      'Qalqalah',
      'Anotasi otomatis tervalidasi (Qalqalah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '81:24',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '81:25',
      'Idgham Bilaghunnah',
      'Anotasi otomatis tervalidasi (Idgham Bilaghunnah, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '81:26',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '81:27',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '81:28',
      'Ikhfa',
      'Anotasi otomatis tervalidasi (Ikhfa, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '81:29',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '82:1',
      'Ikhfa',
      'Anotasi otomatis tervalidasi (Ikhfa, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '82:2',
      'Ikhfa',
      'Anotasi otomatis tervalidasi (Ikhfa, Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    _lesson(
      '82:3',
      'Mad Thabi’i',
      'Anotasi otomatis tervalidasi (Mad Thabi’i). Tinjau ulang sebelum rilis.',
    ),
    for (final MapEntry<String, String> entry
        in tajwidGeneratedBatchPrimaryLaw.entries)
      _lesson(
        entry.key,
        entry.value,
        'Anotasi otomatis batch 1.000 ayat (${entry.value}). '
        'Tinjau ulang sebelum rilis.',
      ),
    for (final MapEntry<String, String> entry
        in tajwidGeneratedBatch3PrimaryLaw.entries)
      _lesson(
        entry.key,
        entry.value,
        'Anotasi otomatis batch 1.000 ayat kedua (${entry.value}). '
        'Tinjau ulang sebelum rilis.',
      ),
    for (final MapEntry<String, String> entry
        in tajwidGeneratedBatch4PrimaryLaw.entries)
      _lesson(
        entry.key,
        entry.value,
        'Anotasi otomatis batch 1.000 ayat ketiga (${entry.value}). '
        'Tinjau ulang sebelum rilis.',
      ),
    for (final MapEntry<String, String> entry
        in tajwidGeneratedBatch5PrimaryLaw.entries)
      _lesson(
        entry.key,
        entry.value,
        'Anotasi otomatis batch 1.000 ayat keempat (${entry.value}). '
        'Tinjau ulang sebelum rilis.',
      ),
    for (final MapEntry<String, String> entry
        in tajwidGeneratedBatch6PrimaryLaw.entries)
      _lesson(
        entry.key,
        entry.value,
        'Anotasi otomatis batch terakhir 1.892 ayat (${entry.value}). '
        'Tinjau ulang sebelum rilis.',
      ),
    for (final MapEntry<String, String> entry
        in tajwidGeneratedBatch7PrimaryLaw.entries)
      _lesson(
        entry.key,
        entry.value,
        'Anotasi audit hukum tambahan (${entry.value}). '
        'Tinjau ulang sebelum rilis.',
      ),
    for (final MapEntry<String, String> entry
        in tajwidGeneratedBatch8PrimaryLaw.entries)
      _lesson(
        entry.key,
        entry.value,
        'Anotasi jembatan tanwin-alif (${entry.value}). '
        'Tinjau ulang sebelum rilis.',
      ),
    for (final MapEntry<String, String> entry
        in tajwidGeneratedBatch9PrimaryLaw.entries)
      _lesson(
        entry.key,
        entry.value,
        'Anotasi audit manual 38 ayat bersih (${entry.value}). '
        'Tinjau ulang sebelum rilis.',
      ),
    for (final MapEntry<String, String> entry
        in tajwidGeneratedBatch10PrimaryLaw.entries)
      _lesson(
        entry.key,
        entry.value,
        'Anotasi audit akhir ayat bersih (${entry.value}). '
        'Tinjau ulang sebelum rilis.',
      ),
  ];

  static const Map<String, String> _lawByTag = <String, String>{
    'mad': 'Mad Thabi’i',
    'mad_badal': 'Mad Badal',
    'mad_munfasil': 'Mad Munfasil',
    'ghunnah': 'Ghunnah',
    'ikhfa': 'Ikhfa',
    'izhar_halqi': 'Izhar Halqi',
    'ikhfa_syafawi': 'Ikhfa Syafawi',
    'qalqalah': 'Qalqalah',
    'idgham': 'Idgham Bilaghunnah',
    'idgham_bighunnah': 'Idgham Bighunnah',
    'iqlab': 'Iqlab',
  };

  static final Map<String, String> _allMarkups = <String, String>{
    ..._markups,
    ...tajwidGeneratedBatchMarkups,
    ...tajwidGeneratedBatch3Markups,
    ...tajwidGeneratedBatch4Markups,
    ...tajwidGeneratedBatch5Markups,
    ...tajwidGeneratedBatch6Markups,
    ...tajwidGeneratedBatch7Markups,
    ...tajwidGeneratedBatch8Markups,
    ...tajwidGeneratedBatch9Markups,
    ...tajwidGeneratedBatch10Markups,
  };

  /// Semua hukum yang muncul pada satu ayat, bukan hanya hukum utama.
  static final Map<String, List<String>> _lawsByVerse = <String, List<String>>{
    for (final TajwidItem item in items) item.verseId: _deriveLaws(item),
  };

  static List<String> _deriveLaws(TajwidItem item) {
    final List<String> result = <String>[item.law];
    final String markup = _allMarkups[item.verseId] ?? '';
    final RegExp tags = RegExp(
      r'\[(mad_badal|mad_munfasil|mad|ghunnah|ikhfa|izhar_halqi|ikhfa_syafawi|qalqalah|idgham|idgham_bighunnah|iqlab)\]',
    );
    for (final RegExpMatch match in tags.allMatches(markup)) {
      final String? law = _lawByTag[match.group(1)];
      if (law == null || result.contains(law)) {
        continue;
      }
      // Tag `mad` pada contoh mad lazim tidak boleh menurunkan statusnya
      // menjadi Mad Thabi'i.
      if (law == 'Mad Thabi’i' && item.law == 'Mad Lazim') {
        continue;
      }
      result.add(law);
    }
    return List<String>.unmodifiable(result);
  }

  /// Id ayat yang sudah memiliki markup tervalidasi (dipakai generator).
  static Set<String> get annotatedVerseIds =>
      Set<String>.unmodifiable(_allMarkups.keys);

  static List<String> lawsForVerse(String verseId) {
    return _lawsByVerse[verseId] ?? const <String>[];
  }

  /// Jumlah segmen tiap hukum pada markup yang sudah lolos validasi teks.
  ///
  /// [primaryLaw] mengikuti hukum utama item katalog agar tag `mad` pada
  /// contoh Mad Lazim tidak dilaporkan sebagai Mad Thabi'i. Hukum utama
  /// ditempatkan lebih dulu, sisanya mengikuti urutan kemunculan tag.
  static List<TajwidLawCount> lawCountsForMarkup({
    required String markup,
    required String arabic,
    String? primaryLaw,
  }) {
    if (!QuranVerse.isValidTajwidMarkup(markup, arabic)) {
      return const <TajwidLawCount>[];
    }
    final RegExp tags = RegExp(
      r'\[(mad_badal|mad_munfasil|mad|ghunnah|ikhfa|izhar_halqi|ikhfa_syafawi|qalqalah|idgham|idgham_bighunnah|iqlab)\]',
    );
    final Map<String, int> counts = <String, int>{};
    for (final RegExpMatch match in tags.allMatches(markup)) {
      String? law = _lawByTag[match.group(1)];
      if (law == null) {
        continue;
      }
      if (law == 'Mad Thabi’i' && primaryLaw == 'Mad Lazim') {
        law = 'Mad Lazim';
      }
      counts[law] = (counts[law] ?? 0) + 1;
    }
    final List<String> order = counts.keys.toList(growable: true);
    if (primaryLaw != null && order.remove(primaryLaw)) {
      order.insert(0, primaryLaw);
    }
    return List<TajwidLawCount>.unmodifiable(<TajwidLawCount>[
      for (final String law in order)
        TajwidLawCount(law: law, segments: counts[law]!),
    ]);
  }

  static List<TajwidLawCount> lawCountsForVerse(
    String verseId,
    String arabic, {
    String? primaryLaw,
  }) {
    return lawCountsForMarkup(
      markup: markupFor(verseId, arabic),
      arabic: arabic,
      primaryLaw: primaryLaw,
    );
  }

  /// Hukum yang aman ditampilkan untuk teks Arab aktif. Markup harus lolos
  /// rekonstruksi persis terlebih dahulu; dengan begitu ringkasan tidak pernah
  /// memakai anotasi yang sudah bergeser dari korpus.
  static List<String> verifiedLawsForVerse(String verseId, String arabic) {
    if (markupFor(verseId, arabic).isEmpty) {
      return const <String>[];
    }
    return lawsForVerse(verseId);
  }

  /// Ayat contoh pertama untuk sebuah hukum, dipakai deep-link lintas deck.
  static final Map<String, String> _exampleVerseByLaw =
      _buildExampleVerseByLaw();

  static Map<String, String> _buildExampleVerseByLaw() {
    final Map<String, String> result = <String, String>{};
    for (final TajwidItem item in items) {
      result.putIfAbsent(item.law, () => item.verseId);
      for (final String law in lawsForVerse(item.verseId)) {
        result.putIfAbsent(law, () => item.verseId);
      }
    }
    return Map<String, String>.unmodifiable(result);
  }

  static String? exampleVerseFor(String law) => _exampleVerseByLaw[law];

  /// Sampai tiga ayat contoh terverifikasi per hukum, dipakai panel
  /// "Contoh lain" di Deck Tajwid agar pembelajar dapat membandingkan
  /// penerapan satu hukum pada ayat berbeda.
  static final Map<String, List<String>> _exampleVersesByLaw =
      _buildExampleVersesByLaw();

  static Map<String, List<String>> _buildExampleVersesByLaw() {
    const int maxExamples = 3;
    final Map<String, List<String>> result = <String, List<String>>{};
    for (final TajwidItem item in items) {
      final Set<String> laws = <String>{
        item.law,
        ...lawsForVerse(item.verseId),
      };
      for (final String law in laws) {
        final List<String> examples = result.putIfAbsent(law, () => <String>[]);
        if (examples.length < maxExamples && !examples.contains(item.verseId)) {
          examples.add(item.verseId);
        }
      }
    }
    return Map<String, List<String>>.unmodifiable(
      result.map(
        (String law, List<String> examples) => MapEntry<String, List<String>>(
          law,
          List<String>.unmodifiable(examples),
        ),
      ),
    );
  }

  static List<String> examplesFor(String law) =>
      _exampleVersesByLaw[law] ?? const <String>[];

  /// Seluruh hukum yang memiliki ringkasan dan panduan baca (12 hukum).
  static List<String> get supportedLaws =>
      List<String>.unmodifiable(_summaries.keys);

  /// Label gabungan pada bahan anotasi sampel (`QFlowCorpus.tajwidItems`)
  /// dipetakan ke hukum kanonik agar ringkasan dan panduan baca tetap tampil
  /// konsisten dengan Deck Tajwid korpus penuh.
  static const Map<String, String> _lawAliases = <String, String>{
    'Qalqalah Kubra': 'Qalqalah',
    'Qalqalah Sughra': 'Qalqalah',
    'Ikhfa & Ghunnah': 'Ikhfa',
  };

  static String _canonicalLaw(String law) => _lawAliases[law.trim()] ?? law;

  static String? summaryFor(String law) => _summaries[_canonicalLaw(law)];

  /// Panduan praktis satu kalimat untuk melatih hukum tertentu.
  static String? readingTipFor(String law) => _readingTips[_canonicalLaw(law)];

  static TajwidItem _lesson(String verseId, String law, String note) {
    return TajwidItem(
      id: 'tajwid-${verseId.replaceAll(':', '-')}',
      law: law,
      summary: _summaries[law]!,
      note: note,
      verseId: verseId,
    );
  }

  static String markupFor(String verseId, String arabic) {
    final String? markup = _allMarkups[verseId];
    if (markup == null) {
      return '';
    }
    return QuranVerse.isValidTajwidMarkup(markup, arabic) ? markup : '';
  }

  static List<String> get laws {
    final Set<String> values = <String>{
      for (final List<String> laws in _lawsByVerse.values) ...laws,
    };
    return values.toList(growable: false);
  }
}
