/// Latihan hafalan aktif untuk satu ayat Quran.
///
/// Latihan ini hanya menghitung kata yang perlu disembunyikan; tidak menyimpan
/// state. UI menyimpan kata yang sudah diintip per ayat dan membersihkannya
/// saat berpindah ayat agar tidak ada bocoran antar-ayat.
enum QuranRecallMode {
  /// Tidak ada latihan aktif; teks ditampilkan seperti biasa.
  off,

  /// Sembunyikan kata bergantian, lalu buka satu per satu atau semuanya.
  partial,

  /// Tampilkan awal ayat dan sembunyikan kelanjutannya sampai diintip.
  continuation,
}

extension QuranRecallModeLabel on QuranRecallMode {
  String get label {
    switch (this) {
      case QuranRecallMode.off:
        return 'Mati';
      case QuranRecallMode.partial:
        return 'Sebagian';
      case QuranRecallMode.continuation:
        return 'Sambung';
    }
  }

  String get sessionLabel {
    switch (this) {
      case QuranRecallMode.off:
        return 'Latihan Aktif: OFF';
      case QuranRecallMode.partial:
        return 'Latihan Aktif: Sebagian';
      case QuranRecallMode.continuation:
        return 'Latihan Aktif: Sambung';
    }
  }
}

class QuranRecallExercise {
  QuranRecallExercise._();

  /// Kata Arab dipisah pada spasi. Tanda baca/harakat tetap menempel pada
  /// katanya sehingga markup tidak mengubah teks saat dirender ulang.
  static List<String> words(String arabic) {
    final String trimmed = arabic.trim();
    if (trimmed.isEmpty) {
      return const <String>[];
    }
    return trimmed.split(RegExp(r'\s+'));
  }

  /// Indeks kata yang harus disembunyikan untuk satu ayat.
  ///
  /// [partial] menyembunyikan kata bergantian mulai kata kedua agar pengguna
  /// masih mendapat konteks awal. [continuation] menyembunyikan sekitar 40%
  /// akhir ayat; ayat satu kata tetap disembunyikan seluruhnya.
  static Set<int> hiddenWordIndexes(String arabic, QuranRecallMode mode) {
    final int count = words(arabic).length;
    if (mode == QuranRecallMode.off || count == 0) {
      return const <int>{};
    }
    if (count == 1) {
      return const <int>{0};
    }
    switch (mode) {
      case QuranRecallMode.partial:
        return <int>{for (int index = 1; index < count; index += 2) index};
      case QuranRecallMode.continuation:
        final int start = (count * 0.6).ceil().clamp(1, count - 1);
        return <int>{for (int index = start; index < count; index++) index};
      case QuranRecallMode.off:
        return const <int>{};
    }
  }

  /// Jumlah kata yang masih tersembunyi, dipakai label tombol intip.
  static int hiddenCount(
    String arabic,
    QuranRecallMode mode, {
    required bool revealedAll,
    required Set<int> revealedWords,
  }) {
    if (revealedAll) {
      return 0;
    }
    final Set<int> hidden = hiddenWordIndexes(arabic, mode);
    return hidden.where((int index) => !revealedWords.contains(index)).length;
  }
}
