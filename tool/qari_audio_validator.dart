import 'dart:convert';
import 'dart:io';

import 'package:q_flow/data/audio/qari_audio_format.dart';

/// Hasil validasi manifest audio Qari. Library ini dipakai oleh CLI
/// `validate_qari_audio.dart` dan test, sehingga aturan validasi tidak hanya
/// diuji lewat proses terpisah.
class QariValidationResult {
  final List<String> errors;
  final List<String> warnings;
  final int audioCount;
  final int actualAudioCount;
  final int qariCount;

  const QariValidationResult({
    required this.errors,
    required this.warnings,
    required this.audioCount,
    required this.actualAudioCount,
    this.qariCount = 0,
  });

  bool get isValid => errors.isEmpty;
}

QariValidationResult validateQariAudio({
  required Directory root,
  required Map<int, int> ayahCounts,
  bool requireAudio = false,
  Map<String, String> requiredQaris = const <String, String>{},
}) {
  final List<String> errors = <String>[];
  final List<String> warnings = <String>[];
  final Set<String> referencedFiles = <String>{};
  int audioCount = 0;
  int qariCount = 0;

  final File manifestFile = File(
    '${root.path}${Platform.pathSeparator}manifest.json',
  );
  if (!manifestFile.existsSync()) {
    errors.add('manifest tidak ditemukan: ${manifestFile.path}');
    return QariValidationResult(
      errors: errors,
      warnings: warnings,
      audioCount: 0,
      actualAudioCount: _audioFiles(root).length,
    );
  }
  if (ayahCounts.isEmpty) {
    errors.add('korpus ayat tidak valid/kosong.');
  }

  Object? decoded;
  try {
    decoded = jsonDecode(manifestFile.readAsStringSync());
  } on FormatException catch (error) {
    errors.add('manifest bukan JSON valid: $error');
    return QariValidationResult(
      errors: errors,
      warnings: warnings,
      audioCount: 0,
      actualAudioCount: _audioFiles(root).length,
    );
  }
  if (decoded is! Map<String, dynamic>) {
    errors.add('Akar manifest harus berupa objek.');
  } else {
    if (decoded['format'] != 'qflow-qari-audio') {
      errors.add('format harus "qflow-qari-audio".');
    }
    if (decoded['version'] != 1) {
      errors.add('version harus 1.');
    }
    final Object? qaris = decoded['qaris'];
    if (qaris is! Map<String, dynamic> || qaris.isEmpty) {
      errors.add('qaris wajib berupa objek tidak kosong.');
    } else {
      qariCount = qaris.length;
      for (final MapEntry<String, dynamic> entry in qaris.entries) {
        _validateQari(
          qariId: entry.key,
          raw: entry.value,
          root: root,
          ayahCounts: ayahCounts,
          referencedFiles: referencedFiles,
          errors: errors,
          onAudio: () => audioCount++,
        );
      }
      for (final MapEntry<String, String> required in requiredQaris.entries) {
        final Object? entry = qaris[required.key];
        if (entry is! Map) {
          errors.add(
            'Qari resmi "${required.key}" (${required.value}) tidak terdaftar '
            'di manifest.',
          );
          continue;
        }
        final Object? name = entry['name'];
        if (name is! String || name.trim() != required.value) {
          warnings.add(
            'Nama Qari ${required.key} di manifest (${name ?? 'kosong'}) '
            'berbeda dari profil resmi (${required.value}).',
          );
        }
      }
    }
  }

  final Set<String> actualAudioFiles = _audioFiles(root);
  for (final String file in actualAudioFiles) {
    if (!referencedFiles.contains(file)) {
      warnings.add('berkas tidak terdaftar di manifest: $file');
    }
  }
  if (requireAudio && audioCount == 0) {
    errors.add(
      '--require-audio dipakai, tetapi manifest masih berisi 0 berkas.',
    );
  }

  return QariValidationResult(
    errors: List<String>.unmodifiable(errors),
    warnings: List<String>.unmodifiable(warnings),
    audioCount: audioCount,
    actualAudioCount: actualAudioFiles.length,
    qariCount: qariCount,
  );
}

/// Membaca jumlah ayat per surah dari aset korpus aktif.
Map<int, int> loadQuranAyahCounts([File? corpusFile]) {
  try {
    final Object? decoded = jsonDecode(
      (corpusFile ?? File('assets/quran/quran_id.json')).readAsStringSync(),
    );
    if (decoded is! Map<String, dynamic> ||
        decoded['format'] != 'qflow-quran' ||
        decoded['surahs'] is! List) {
      return <int, int>{};
    }
    final Map<int, int> result = <int, int>{};
    for (final Object? raw in decoded['surahs'] as List<dynamic>) {
      if (raw is! Map<String, dynamic>) {
        return <int, int>{};
      }
      final Object? number = raw['number'];
      final Object? ayahs = raw['ayahs'];
      if (number is! int || ayahs is! List) {
        return <int, int>{};
      }
      result[number] = ayahs.length;
    }
    return result.length == 114 ? result : <int, int>{};
  } catch (_) {
    return <int, int>{};
  }
}

void _validateQari({
  required String qariId,
  required Object? raw,
  required Directory root,
  required Map<int, int> ayahCounts,
  required Set<String> referencedFiles,
  required List<String> errors,
  required void Function() onAudio,
}) {
  if (!RegExp(r'^[a-z0-9][a-z0-9_-]{1,63}$').hasMatch(qariId)) {
    errors.add('ID Qari tidak aman/tidak valid: "$qariId".');
  }
  if (raw is! Map<String, dynamic>) {
    errors.add('qaris.$qariId harus berupa objek.');
    return;
  }
  final Object? name = raw['name'];
  if (name is! String || name.trim().isEmpty) {
    errors.add('qaris.$qariId.name wajib berupa teks tidak kosong.');
  }
  final Object? files = raw['files'];
  if (files is! Map<String, dynamic>) {
    errors.add('qaris.$qariId.files harus berupa objek.');
    return;
  }

  if (files.isNotEmpty) {
    final Object? license = raw['license'];
    final Object? source = raw['source'];
    if (license is! String || license.trim().isEmpty) {
      errors.add(
        'qaris.$qariId.license wajib diisi sebelum menambahkan berkas audio.',
      );
    }
    if (source is! String || source.trim().isEmpty) {
      errors.add(
        'qaris.$qariId.source wajib diisi sebelum menambahkan berkas audio.',
      );
    }
  }

  for (final MapEntry<String, dynamic> file in files.entries) {
    final RegExpMatch? key = RegExp(r'^([1-9][0-9]{0,2}):([1-9][0-9]{0,2})$')
        .firstMatch(file.key);
    if (key == null) {
      errors.add('Kunci audio bukan surah:ayah yang valid: "${file.key}".');
      continue;
    }
    final int surah = int.parse(key.group(1)!);
    final int ayah = int.parse(key.group(2)!);
    final int? maxAyah = ayahCounts[surah];
    if (maxAyah == null || ayah > maxAyah) {
      errors.add(
        'Kunci ${file.key} tidak ada pada korpus (surah $surah, '
        'ayat 1..${maxAyah ?? 0}).',
      );
      continue;
    }

    final Object? relative = file.value;
    if (relative is! String || relative.trim().isEmpty) {
      errors.add('Path untuk ${file.key} wajib berupa teks tidak kosong.');
      continue;
    }
    final String path = relative.trim();
    if (!_isSafeRelativePath(path)) {
      errors.add('Path tidak aman untuk ${file.key}: "$path".');
      continue;
    }
    if (!isSupportedQariAudioPath(path)) {
      final String extension = qariAudioExtension(path);
      errors.add(
        'Format audio tidak didukung untuk ${file.key}: '
        '"${extension.isEmpty ? '(tanpa ekstensi)' : extension}".',
      );
      continue;
    }
    if (!referencedFiles.add(path)) {
      errors.add('Path audio dipakai lebih dari satu entri: "$path".');
    }
    final File audio = File(_join(root.path, path));
    if (!audio.existsSync()) {
      errors.add('Berkas audio tidak ditemukan: "$path" (${audio.path}).');
    } else {
      List<int> header = const <int>[];
      try {
        final RandomAccessFile handle = audio.openSync();
        try {
          header = handle.readSync(12);
        } finally {
          handle.closeSync();
        }
      } catch (error) {
        errors.add('Berkas audio tidak dapat dibaca: "$path" ($error).');
      }
      if (header.isEmpty) {
        errors.add('Berkas audio kosong/tidak memiliki header: "$path".');
      } else if (!hasSupportedQariAudioSignature(
        qariAudioExtension(path),
        header,
      )) {
        errors.add(
          'Isi berkas tidak cocok dengan ekstensi '
          '"${qariAudioExtension(path)}": "$path".',
        );
      }
    }
    onAudio();
  }
}

Set<String> _audioFiles(Directory root) {
  if (!root.existsSync()) {
    return <String>{};
  }
  final Set<String> result = <String>{};
  for (final FileSystemEntity entity in root.listSync(recursive: true)) {
    if (entity is! File) {
      continue;
    }
    final String relative = entity.path
        .substring(root.path.length)
        .replaceAll('\\', '/')
        .replaceFirst(RegExp(r'^/+'), '');
    if (isSupportedQariAudioPath(relative)) {
      result.add(relative);
    }
  }
  return result;
}

bool _isSafeRelativePath(String path) {
  if (path.isEmpty ||
      path.startsWith('/') ||
      path.startsWith('\\') ||
      path.contains('\u0000') ||
      path.contains('\\') ||
      RegExp(r'^[a-zA-Z]:').hasMatch(path)) {
    return false;
  }
  final List<String> segments = path.split('/');
  return segments.every(
    (String segment) => segment.isNotEmpty && segment != '.' && segment != '..',
  );
}

String _join(String root, String relative) {
  return '$root${Platform.pathSeparator}'
      '${relative.replaceAll('/', Platform.pathSeparator)}';
}
