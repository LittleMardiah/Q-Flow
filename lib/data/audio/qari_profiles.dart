/// Profil Qari resmi yang dipetakan ke manifest audio dan tabel `qaris`.
///
/// Id dipakai bersama oleh manifest (`qaris.<id>.files`), tabel `qaris`, dan
/// `QariAudioService`. Id tidak boleh berubah setelah audio berlisensi
/// didistribusikan karena cache lokal memakai id tersebut sebagai folder.
class QariProfile {
  final String id;
  final String name;
  final String nameArabic;
  final String recitationStyle;
  final String country;
  final String audioFormat;
  final int bitrateKbps;
  final double rating;

  const QariProfile({
    required this.id,
    required this.name,
    required this.nameArabic,
    required this.recitationStyle,
    required this.country,
    required this.audioFormat,
    required this.bitrateKbps,
    required this.rating,
  });

  /// Folder aset relatif terhadap `assets/audio/qari/`.
  String get assetFolder => id;

  /// Baris siap-insert untuk tabel `qaris`. Kolom sync/timestamp diisi
  /// pemanggil agar seeding tetap idempotent dan bisa diuji deterministik.
  Map<String, Object?> toDatabaseRow({
    required String nowIso,
    required int nowUnix,
  }) {
    return <String, Object?>{
      'id': id,
      'name': name,
      'name_ar': nameArabic,
      'recitation_style': recitationStyle,
      'country': country,
      'language': 'ar',
      'audio_format': audioFormat,
      'sample_rate_hz': 44100,
      'bitrate_kbps': bitrateKbps,
      'is_active': 1,
      'is_default': 0,
      'rating': rating,
      'id_sync_status': 'local',
      'created_at': nowIso,
      'updated_at': nowIso,
      'created_at_unix': nowUnix,
      'updated_at_unix': nowUnix,
      'is_deleted': 0,
    };
  }
}

/// Dua Qari prioritas untuk integrasi audio Putaran 68.
///
/// Keduanya sengaja memakai `files` kosong di manifest sampai rekaman
/// berlisensi benar-benar tersedia; aplikasi tidak pernah memutar audio palsu.
/// Penempatan berkas dan ketentuan lisensi didokumentasikan di
/// `assets/audio/qari/README.md`.
class QariProfiles {
  QariProfiles._();

  static const QariProfile alafasy = QariProfile(
    id: 'qari-alafasy',
    name: 'Mishary Rashid Alafasy',
    nameArabic: 'مشاري راشد العفاسي',
    recitationStyle: 'tajweed',
    country: 'Kuwait',
    audioFormat: 'AAC',
    bitrateKbps: 128,
    rating: 4.9,
  );

  static const QariProfile maher = QariProfile(
    id: 'qari-maher',
    name: 'Maher Al Muaiqly',
    nameArabic: 'ماهر المعيقلي',
    recitationStyle: 'tarteel',
    country: 'Saudi Arabia',
    audioFormat: 'AAC',
    bitrateKbps: 128,
    rating: 4.9,
  );

  /// Qari yang wajib terdaftar di manifest sebelum rilis audio.
  static const List<QariProfile> official = <QariProfile>[alafasy, maher];

  static const Map<String, QariProfile> byId = <String, QariProfile>{
    'qari-alafasy': alafasy,
    'qari-maher': maher,
  };

  static QariProfile? find(String? qariId) {
    if (qariId == null) {
      return null;
    }
    return byId[qariId.trim()];
  }

  /// Nama tampilan yang aman untuk id asing/legacy.
  static String displayName(String? qariId, {String fallback = 'Qari'}) {
    return find(qariId)?.name ?? fallback;
  }

  /// Id + nama resmi untuk audit manifest (urutan deterministik).
  static Map<String, String> get manifestNames => <String, String>{
    for (final QariProfile profile in official) profile.id: profile.name,
  };

  /// Endpoint streaming murottal per-ayat (EveryAyah 128 kbps HTTPS) untuk
  /// Qari resmi saat berkas lokal/bundle tidak tersedia di perangkat.
  static String? streamUrlFor({
    required String qariId,
    required int surahNumber,
    required int ayah,
  }) {
    final List<String> urls = streamUrlsFor(
      qariId: qariId,
      surahNumber: surahNumber,
      ayah: ayah,
    );
    return urls.isEmpty ? null : urls.first;
  }

  /// Daftar berurutan endpoint streaming murottal per-ayat (utama + cadangan
  /// CDN Quran.com) agar pemutaran tetap andal di Web maupun mobile bila
  /// salah satu host jaringan/CORS gagal.
  static List<String> streamUrlsFor({
    required String qariId,
    required int surahNumber,
    required int ayah,
  }) {
    if (surahNumber < 1 || surahNumber > 114 || ayah < 1) {
      return const <String>[];
    }
    final String s = surahNumber.toString().padLeft(3, '0');
    final String a = ayah.toString().padLeft(3, '0');
    switch (qariId.trim()) {
      case 'qari-alafasy':
        return <String>[
          'https://everyayah.com/data/Alafasy_128kbps/$s$a.mp3',
          'https://verses.quran.com/Alafasy/mp3/$s$a.mp3',
        ];
      case 'qari-maher':
        return <String>[
          'https://everyayah.com/data/MaherAlMuaiqly128kbps/$s$a.mp3',
          'https://verses.quran.com/MaherAlMuaiqly/mp3/$s$a.mp3',
        ];
      default:
        return const <String>[];
    }
  }
}
