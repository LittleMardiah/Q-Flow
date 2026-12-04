/// Batch audit untuk ayat bersih yang tersisa (Putaran 71: tambah 74:1).
///
/// - `84:18`: qaf berharakat di akhir ayat dibaca qalqalah kubra ketika waqf.
/// - `74:1`: `يَـٰٓأَيُّهَا` adalah Mad Ja'iz Munfasil Hukmi (يَا + أَيُّهَا
///   yang ditulis bersambung dalam rasm Utsmani), valid dalam 12 hukum katalog.
/// - 16 ayat tersisa (termasuk 3 Mad Wajib Muttasil: 77:9, 80:30, 88:18;
///   Mad Layyin 55:17; Mad Iwad 18:85; huruf muqatta'ah 20:1; dan alif wasl)
///   tidak dipaksakan agar bebas false positive.
const Map<String, String> tajwidGeneratedBatch10Markups = <String, String>{
  '74:1': '[mad_munfasil]يَـٰٓ[/mad_munfasil]أَيُّهَا ٱلۡمُدَّثِّرُ',
  '84:18': 'وَٱلۡقَمَرِ إِذَا ٱتَّسَ[qalqalah]قَ[/qalqalah]',
};

/// Hukum utama untuk kartu Deck Tajwid.
const Map<String, String> tajwidGeneratedBatch10PrimaryLaw = <String, String>{
  '74:1': 'Mad Munfasil',
  '84:18': 'Qalqalah',
};
