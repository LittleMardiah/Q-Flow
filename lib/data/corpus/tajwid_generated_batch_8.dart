/// Batch tambahan hasil audit 42 ayat bersih (2026-11-22).
///
/// Empat ayat yang sebelumnya terlewat karena tanwin diikuti alif
/// ortografis sebelum huruf sasaran. Jembatan tanwin-alif hanya aktif bila
/// alif menempel pada tanwin dan kata berikutnya terpisah oleh spasi.
library;

/// Markup tervalidasi untuk jembatan tanwin + alif (4 ayat).
const Map<String, String> tajwidGeneratedBatch8Markups = <String, String>{
  '77:6': 'عُذۡر[izhar_halqi]ًا أَ[/izhar_halqi]وۡ نُذۡرًا',
  '80:28': 'وَعِنَب[idgham_bighunnah]ٗا وَ[/idgham_bighunnah]قَضۡبٗا',
  '89:22': 'وَجَآءَ رَبُّكَ وَٱلۡمَلَكُ صَفّ[ikhfa]ٗا صَ[/ikhfa]فّٗا',
  '93:8': 'وَوَجَدَكَ عَآئِل[ikhfa]ٗا فَ[/ikhfa]أَغۡنَىٰ',
};

/// Hukum utama tiap ayat pada batch jembatan tanwin-alif.
const Map<String, String> tajwidGeneratedBatch8PrimaryLaw = <String, String>{
  '77:6': 'Izhar Halqi',
  '80:28': 'Idgham Bighunnah',
  '89:22': 'Ikhfa',
  '93:8': 'Ikhfa',
};
