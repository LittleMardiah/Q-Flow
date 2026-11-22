import 'dart:convert';
import 'dart:io';

import 'package:q_flow/data/corpus/tajwid_catalog.dart';
import 'package:q_flow/data/corpus/tajwid_rule_engine.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';

/// Generator kandidat markup tajwid untuk ayat yang belum dianotasi.
///
/// Pemakaian:
///   dart run tool/generate_tajwid_candidates.dart
///   dart run tool/generate_tajwid_candidates.dart --batch-size=150
///   dart run tool/generate_tajwid_candidates.dart --juz=30 --surah=78
///   dart run tool/generate_tajwid_candidates.dart --start=5:85 --batch-size=1000
///   dart run tool/generate_tajwid_candidates.dart --all
///
/// Generator hanya memakai aturan berkonfidensi tinggi. Setiap kandidat
/// diverifikasi ulang dengan `QuranVerse.isValidTajwidMarkup` (strip-tag harus
/// sama persis dengan teks korpus). Ayat yang sudah ada di katalog dilewati.
/// Keluaran default: `build/tajwid_candidates.json`.
void main(List<String> arguments) {
  final Map<String, String> options = _parseOptions(arguments);
  final int batchSize = int.tryParse(options['batch-size'] ?? '') ?? 150;
  final bool all = options.containsKey('all');
  final int? juzFilter = int.tryParse(options['juz'] ?? '');
  final int? surahFilter = int.tryParse(options['surah'] ?? '');
  final String outputPath = options['output'] ?? 'build/tajwid_candidates.json';
  final String? startOption = options['start'];
  int? startSurah;
  int? startAyah;
  if (startOption != null) {
    final RegExpMatch? startMatch = RegExp(r'^(\d+):(\d+)$')
        .firstMatch(startOption);
    if (startMatch == null) {
      stderr.writeln(
        'ERROR: --start harus berformat surah:ayah, mis. --start=5:85',
      );
      exitCode = 1;
      return;
    }
    startSurah = int.parse(startMatch.group(1)!);
    startAyah = int.parse(startMatch.group(2)!);
  }

  final File corpusFile = File('assets/quran/quran_id.json');
  if (!corpusFile.existsSync()) {
    stderr.writeln('ERROR: korpus tidak ditemukan: ${corpusFile.path}');
    exitCode = 1;
    return;
  }

  final Object? decoded = jsonDecode(corpusFile.readAsStringSync());
  if (decoded is! Map<String, dynamic> || decoded['surahs'] is! List<dynamic>) {
    stderr.writeln('ERROR: struktur korpus tidak valid.');
    exitCode = 1;
    return;
  }

  final Set<String> annotated = TajwidCatalog.annotatedVerseIds;
  final List<TajwidCandidate> generated = <TajwidCandidate>[];
  int totalVerses = 0;
  int skippedAnnotated = 0;
  int skippedNoPattern = 0;
  int skippedInvalid = 0;

  for (final Object? rawSurah in decoded['surahs'] as List<dynamic>) {
    if (rawSurah is! Map<String, dynamic>) {
      continue;
    }
    final int surahNumber = rawSurah['number'] as int;
    if (surahFilter != null && surahNumber != surahFilter) {
      continue;
    }
    final List<dynamic> ayahs = rawSurah['ayahs'] as List<dynamic>? ?? const [];
    for (final Object? rawAyah in ayahs) {
      if (rawAyah is! Map<String, dynamic>) {
        continue;
      }
      final int ayahNumber = rawAyah['number'] as int;
      final int? juz = rawAyah['juz'] as int?;
      if (juzFilter != null && juz != juzFilter) {
        continue;
      }
      totalVerses++;
      final String verseId = '$surahNumber:$ayahNumber';
      if (annotated.contains(verseId)) {
        skippedAnnotated++;
        continue;
      }
      final String arabic = rawAyah['arabic'] as String? ?? '';
      final TajwidGeneratedVerse result = TajwidRuleEngine.generate(arabic);
      if (result.isEmpty) {
        skippedNoPattern++;
        continue;
      }
      if (!QuranVerse.isValidTajwidMarkup(result.markup, arabic)) {
        skippedInvalid++;
        continue;
      }
      generated.add(
        TajwidCandidate(
          verseId: verseId,
          surah: surahNumber,
          ayah: ayahNumber,
          markup: result.markup,
          laws: result.laws,
          tagCount: result.tagCount,
        ),
      );
    }
  }

  // --start memakai urutan korpus agar batch benar-benar berurutan dari titik
  // yang diminta. Tanpa --start, pertahankan prioritas Juz 30 untuk batch awal.
  generated.sort((TajwidCandidate a, TajwidCandidate b) {
    if (startSurah == null) {
      final bool aJuz30 = a.surah >= 78;
      final bool bJuz30 = b.surah >= 78;
      if (aJuz30 != bJuz30) {
        return aJuz30 ? -1 : 1;
      }
    }
    final int bySurah = a.surah.compareTo(b.surah);
    return bySurah != 0 ? bySurah : a.ayah.compareTo(b.ayah);
  });
  if (startSurah != null) {
    generated.removeWhere(
      (TajwidCandidate candidate) =>
          candidate.surah < startSurah! ||
          (candidate.surah == startSurah && candidate.ayah < startAyah!),
    );
  }

  final List<TajwidCandidate> selected = all
      ? generated
      : generated.take(batchSize).toList(growable: false);

  final Map<String, int> perLaw = <String, int>{};
  final Map<int, int> perSurah = <int, int>{};
  for (final TajwidCandidate candidate in selected) {
    perSurah[candidate.surah] = (perSurah[candidate.surah] ?? 0) + 1;
    for (final String law in candidate.laws) {
      perLaw[law] = (perLaw[law] ?? 0) + 1;
    }
  }

  final Map<String, Object?> report = <String, Object?>{
    'format': 'qflow-tajwid-candidates',
    'version': 1,
    'rules': const <String>[
      'Mad Thabi’i',
      'Mad Lazim',
      'Mad Badal',
      'Mad Munfasil',
      'Ikhfa',
      'Izhar Halqi',
      'Ikhfa Syafawi',
      'Ghunnah',
      'Idgham Bilaghunnah',
      'Idgham Bighunnah',
      'Iqlab',
      'Qalqalah',
    ],
    'corpus': <String, Object?>{
      'scanned': totalVerses,
      'alreadyAnnotated': skippedAnnotated,
      'noHighConfidencePattern': skippedNoPattern,
      'invalidAfterReconstruction': skippedInvalid,
      'candidates': generated.length,
      'selected': selected.length,
    },
    'perLaw': perLaw,
    'perSurah': <String, int>{
      for (final MapEntry<int, int> entry in perSurah.entries)
        entry.key.toString(): entry.value,
    },
    'verses': <Map<String, Object?>>[
      for (final TajwidCandidate candidate in selected)
        <String, Object?>{
          'verseId': candidate.verseId,
          'surah': candidate.surah,
          'ayah': candidate.ayah,
          'markup': candidate.markup,
          'laws': candidate.laws,
          'tagCount': candidate.tagCount,
        },
    ],
  };

  final File output = File(outputPath);
  output.parent.createSync(recursive: true);
  output.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(report));

  stdout.writeln('TAJWID CANDIDATE GENERATOR');
  stdout.writeln('  ayat dipindai          : $totalVerses');
  stdout.writeln('  sudah dianotasi (skip) : $skippedAnnotated');
  stdout.writeln('  tanpa pola aman (skip) : $skippedNoPattern');
  stdout.writeln('  gagal rekonstruksi     : $skippedInvalid');
  stdout.writeln('  kandidat tervalidasi   : ${generated.length}');
  stdout.writeln('  dipilih untuk batch    : ${selected.length}');
  stdout.writeln('  keluaran               : ${output.path}');
  if (selected.isNotEmpty) {
    stdout.writeln(
      '  rentang batch          : ${selected.first.verseId} .. ${selected.last.verseId}',
    );
  }
  stdout.writeln('  per hukum (batch):');
  final List<String> laws = perLaw.keys.toList()..sort();
  for (final String law in laws) {
    stdout.writeln('    - $law: ${perLaw[law]}');
  }
  stdout.writeln('  per surah (batch):');
  final List<int> surahs = perSurah.keys.toList()..sort();
  for (final int surah in surahs) {
    stdout.writeln('    - $surah: ${perSurah[surah]}');
  }
  if (skippedInvalid > 0) {
    stderr.writeln(
      'PERINGATAN: $skippedInvalid kandidat dibuang karena gagal rekonstruksi.',
    );
    exitCode = 1;
  }
}

Map<String, String> _parseOptions(List<String> arguments) {
  final Map<String, String> result = <String, String>{};
  for (final String argument in arguments) {
    if (!argument.startsWith('--')) {
      continue;
    }
    final String body = argument.substring(2);
    final int equals = body.indexOf('=');
    if (equals == -1) {
      result[body] = '';
    } else {
      result[body.substring(0, equals)] = body.substring(equals + 1);
    }
  }
  return result;
}
