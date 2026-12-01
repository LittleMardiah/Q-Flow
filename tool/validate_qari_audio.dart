import 'dart:io';

import 'package:q_flow/data/audio/qari_profiles.dart';

import 'qari_audio_validator.dart';

/// Validasi manifest audio Qari sebelum aset berlisensi ditambahkan.
///
/// Pemakaian:
///   dart run tool/validate_qari_audio.dart
///   dart run tool/validate_qari_audio.dart --require-audio
///
/// Script ini tidak mengunduh atau membuat audio. Script hanya memastikan
/// manifest, kunci `surah:ayah`, path relatif, format berkas, metadata lisensi,
/// dan keberadaan berkas konsisten. Exit code 0 = valid, 1 = ada error.
void main(List<String> arguments) {
  final bool requireAudio = arguments.contains('--require-audio');
  final Map<int, int> ayahCounts = loadQuranAyahCounts();
  if (ayahCounts.isEmpty) {
    stderr.writeln('ERROR: korpus assets/quran/quran_id.json tidak valid.');
    exitCode = 1;
    return;
  }

  final QariValidationResult result = validateQariAudio(
    root: Directory('assets/audio/qari'),
    ayahCounts: ayahCounts,
    requireAudio: requireAudio,
    // Dua Qari prioritas harus selalu terdaftar walau berkasnya belum ada,
    // sehingga pemetaan id manifest tidak diam-diam hilang.
    requiredQaris: QariProfiles.manifestNames,
  );

  for (final String warning in result.warnings) {
    stdout.writeln('PERINGATAN: $warning');
  }

  if (!result.isValid) {
    stderr.writeln(
      'VALIDASI AUDIO QARI GAGAL (${result.errors.length} error):',
    );
    for (final String error in result.errors) {
      stderr.writeln(' - $error');
    }
    exitCode = 1;
    return;
  }

  stdout.writeln(
    'OK: manifest valid; ${result.qariCount} Qari terdaftar '
    '(2 resmi: ${QariProfiles.official.map((QariProfile q) => q.name).join(', ')}); '
    '${result.audioCount} berkas audio terdaftar, '
    '${result.actualAudioCount} berkas audio ditemukan di disk.',
  );
  if (result.audioCount == 0) {
    stdout.writeln(
      'CATATAN: 0 berkas adalah kondisi infrastruktur. TD-QF-025 tetap '
      'PARTIAL sampai audio berlisensi diisi dan diuji di perangkat. Lihat '
      'assets/audio/qari/README.md untuk lokasi folder, penamaan kunci '
      'surah:ayah, dan syarat lisensi.',
    );
  }
}
