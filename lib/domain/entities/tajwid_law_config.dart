import 'package:flutter/material.dart';

/// Konfigurasi 10 hukum Tajwid Granular Model 6 (Al-Quran Indonesia).
///
/// Sumber kebenaran: warna dan nama hukum mengikuti `model_6.html` §Konfigurasi
/// dan katalog Tajwid yang ada di codebase (`TajwidCatalog`).
class TajwidLawConfig {
  final String key;
  final String label;
  final String colorName;
  final String readingTip;
  final Color colorLight;
  final Color colorDark;

  const TajwidLawConfig({
    required this.key,
    required this.label,
    required this.colorName,
    required this.readingTip,
    required this.colorLight,
    required this.colorDark,
  });

  /// Semua 10 hukum; urutan disesuaikan dengan `model_6.html` §Konfigurasi.
  static const List<TajwidLawConfig> all = <TajwidLawConfig>[
    TajwidLawConfig(
      key: 'ikhfa',
      label: 'Ikhfa Haqiqi',
      colorName: 'Merah',
      readingTip:
          'Nun sukun/tanwin dibaca samar mendekati huruf berikutnya '
          'disertai dengung 2 harakat.',
      colorLight: Color(0xFFBE1B1B),
      colorDark: Color(0xFFFF6B6B),
    ),
    TajwidLawConfig(
      key: 'qalqalah',
      label: 'Qalqalah',
      colorName: 'Hijau',
      readingTip: 'Huruf ق ط ب ج د yang bersukun atau diwaqafkan dipantulkan dengan jelas.',
      colorLight: Color(0xFF147236),
      colorDark: Color(0xFF4ADE80),
    ),
    TajwidLawConfig(
      key: 'idgham_bi',
      label: 'Idgham Bighunnah',
      colorName: 'Ungu',
      readingTip: 'Nun sukun/tanwin dilebur ke huruf ي ن م و disertai dengung 2 harakat.',
      colorLight: Color(0xFF7E22CE),
      colorDark: Color(0xFFC084FC),
    ),
    TajwidLawConfig(
      key: 'idgham_bila',
      label: 'Idgham Bilaghunnah',
      colorName: 'Abu Biru',
      readingTip:
          'Nun sukun/tanwin dilebur sempurna ke huruf ل atau ر tanpa dengung.',
      colorLight: Color(0xFF475569),
      colorDark: Color(0xFF94A3B8),
    ),
    TajwidLawConfig(
      key: 'iqlab',
      label: 'Iqlab',
      colorName: 'Biru Muda',
      readingTip: 'Nun sukun/tanwin bertemu huruf ب berubah menjadi bunyi mim ringan berdengung.',
      colorLight: Color(0xFF0369A1),
      colorDark: Color(0xFF38BDF8),
    ),
    TajwidLawConfig(
      key: 'mad_thabii',
      label: 'Mad Thabi’i / Asli',
      colorName: 'Emas Hangat',
      readingTip: 'Huruf mad dipanjangkan 2 harakat secara alami.',
      colorLight: Color(0xFFA64B08),
      colorDark: Color(0xFFA3E635),
    ),
    TajwidLawConfig(
      key: 'mad_farqi',
      label: 'Mad Far’i',
      colorName: 'Zaitun Emas',
      readingTip: 'Bacaan panjang turunan (4–6 harakat) karena bertemu hamzah, sukun, atau waqaf.',
      colorLight: Color(0xFF556B00),
      colorDark: Color(0xFFF59E0B),
    ),
    TajwidLawConfig(
      key: 'izhar',
      label: 'Izhar Halqi',
      colorName: 'Tosca',
      readingTip: 'Nun sukun/tanwin dibaca jelas tanpa dengung saat bertemu huruf tenggorokan.',
      colorLight: Color(0xFF0B6A63),
      colorDark: Color(0xFF2DD4BF),
    ),
    TajwidLawConfig(
      key: 'ghunnah',
      label: 'Ghunnah Musyaddadah',
      colorName: 'Magenta',
      readingTip: 'Huruf مّ atau نّ bertasydid ditahan dengan dengung lembut selama 2 harakat.',
      colorLight: Color(0xFFBE185D),
      colorDark: Color(0xFFF472B6),
    ),
    TajwidLawConfig(
      key: 'idgham_mimi',
      label: 'Idgham Mimi / Syafawi',
      colorName: 'Indigo',
      readingTip: 'Mim sukun bertemu huruf م atau ب dibaca melebur/samar dengan dengung 2 harakat.',
      colorLight: Color(0xFF4338CA),
      colorDark: Color(0xFF818CF8),
    ),
  ];

  static TajwidLawConfig? forKey(String key) {
    for (final TajwidLawConfig law in all) {
      if (law.key == key) return law;
    }
    return null;
  }
}
