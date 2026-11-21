# Korpus Quran Q-Flow

`quran_id.json` adalah korpus **lengkap** 114 surah / 6.236 ayat / 30 juz
dengan teks Arab berharakat dan terjemahan bahasa Indonesia.

## Sumber

- Data: Quran Kemenag, diakses melalui dataset
  [Yayasan-Digital-Islami-Indonesia/quran-api-go](https://github.com/Yayasan-Digital-Islami-Indonesia/quran-api-go)
  (`data/quran.db`, MIT License).
- Teks/terjemahan Kemenag mengikuti ketentuan PMA 44/2016 Pasal 8.
- Nama surah memakai transliterasi latin dari dataset (`name_transliteration`).

## Skema

```json
{
  "format": "qflow-quran",
  "version": 1,
  "language": "id",
  "source": "...",
  "license": "...",
  "totalSurahs": 114,
  "totalAyahs": 6236,
  "surahs": [
    {
      "number": 1,
      "name": "Al-Fatihah",
      "arabicName": "الفاتحة",
      "ayahCount": 7,
      "revelationType": "meccan",
      "ayahs": [
        {
          "number": 1,
          "juz": 1,
          "arabic": "بِسْمِ اللَّهِ...",
          "translation": "Dengan nama Allah..."
        }
      ]
    }
  ]
}
```

## Validasi saat runtime

`QuranCorpusRepository` menolak aset jika:

- format/versi tidak sesuai;
- jumlah surah bukan 114 atau nomor tidak berurutan;
- jumlah ayat per surah berbeda dari tabel baku 114 surah;
- total ayat bukan 6.236;
- ada juz di luar 1..30 atau jumlah ayat per juz tidak sesuai pemetaan baku;
- teks Arab/terjemahan kosong.

Seeding berjalan dalam transaksi dan hanya dilakukan jika metadata versi +
jumlah baris belum cocok. Aset invalid tidak menghapus korpus lama.

## Mengganti aset

1. Ganti `assets/quran/quran_id.json` tanpa mengubah struktur di atas.
2. Naikkan `version` di aset **dan** `QuranCorpusRepository.formatVersion`
   bila isi/metadata berubah, agar database lama di-seed ulang.
3. Jalankan `flutter test test/domain/usecases/quran_corpus_repository_test.dart`.
4. Jalankan `flutter analyze`.
5. Perbarui `docs/LOGBOOK.txt` dan `docs/TECHNICAL DEBT.txt`.

## Batas

- `tajwidMarkup` kosong untuk korpus penuh. Pewarnaan Tajwid tetap memakai
  bahan sampel terkurasi di `QFlowCorpus`; markup 30 juz belum tersedia.
- Audio Qari tetap bergantung pada file lokal yang tersedia (TD-QF-025).
