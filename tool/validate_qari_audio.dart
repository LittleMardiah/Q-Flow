import 'dart:convert';
import 'dart:io';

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
  final Directory root = Directory('assets/audio/qari');
  final File manifestFile = File(
    '${root.path}${Platform.pathSeparator}manifest.json',
  );

  if (!manifestFile.existsSync()) {
    stderr.writeln('ERROR: manifest tidak ditemukan: ${manifestFile.path}');
    exitCode = 1;
    return;
  }

  final Map<int, int> ayahCounts = _loadAyahCounts();
  if (ayahCounts.isEmpty) {
    stderr.writeln('ERROR: korpus assets/quran/quran_id.json tidak valid.');
    exitCode = 1;
    return;
  }

  final List<String> errors = <String>[];
  final Set<String> referencedFiles = <String>{};
  int audioCount = 0;

  Object? decoded;
  try {
    decoded = jsonDecode(manifestFile.readAsStringSync());
  } on FormatException catch (error) {
    stderr.writeln('ERROR: manifest bukan JSON valid: $error');
    exitCode = 1;
    return;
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
    }
  }

  final Set<String> actualAudioFiles = _audioFiles(root);
  for (final String file in actualAudioFiles) {
    if (!referencedFiles.contains(file)) {
      stdout.writeln('PERINGATAN: berkas tidak terdaftar di manifest: $file');
    }
  }

  if (errors.isNotEmpty) {
    stderr.writeln('VALIDASI AUDIO QARI GAGAL (${errors.length} error):');
    for (final String error in errors) {
      stderr.writeln(' - $error');
    }
    exitCode = 1;
    return;
  }

  if (requireAudio && audioCount == 0) {
    stderr.writeln(
      'ERROR: --require-audio dipakai, tetapi manifest masih berisi 0 berkas.',
    );
    exitCode = 1;
    return;
  }

  stdout.writeln(
    'OK: manifest valid; $audioCount berkas audio terdaftar, '
    '${actualAudioFiles.length} berkas audio ditemukan di disk.',
  );
  if (audioCount == 0) {
    stdout.writeln(
      'CATATAN: 0 berkas adalah kondisi infrastruktur. TD-QF-025 tetap '
      'PARTIAL sampai audio berlisensi diisi dan diuji di perangkat.',
    );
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
    if (!_supportedExtensions.contains(_extension(path))) {
      final String extension = _extension(path);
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
    }
    onAudio();
  }
}

Map<int, int> _loadAyahCounts() {
  try {
    final Object? decoded = jsonDecode(
      File('assets/quran/quran_id.json').readAsStringSync(),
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

Set<String> _audioFiles(Directory root) {
  if (!root.existsSync()) {
    return <String>{};
  }
  const Set<String> extensions = <String>{
    '.aac',
    '.m4a',
    '.mp3',
    '.ogg',
    '.wav',
  };
  final Set<String> result = <String>{};
  for (final FileSystemEntity entity in root.listSync(recursive: true)) {
    if (entity is! File) {
      continue;
    }
    final String relative = entity.path
        .substring(root.path.length)
        .replaceAll('\\', '/')
        .replaceFirst(RegExp(r'^/+'), '');
    if (extensions.contains(_extension(relative))) {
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
    (String segment) =>
        segment.isNotEmpty &&
        segment != '.' &&
        segment != '..' &&
        !RegExp(r'[:*?"<>|]').hasMatch(segment),
  );
}

String _extension(String path) {
  final int dot = path.lastIndexOf('.');
  return dot < 0 ? '' : path.substring(dot).toLowerCase();
}

String _join(String root, String relative) {
  return '$root${Platform.pathSeparator}'
      '${relative.replaceAll('/', Platform.pathSeparator)}';
}

const Set<String> _supportedExtensions = <String>{
  '.aac',
  '.m4a',
  '.mp3',
  '.ogg',
  '.wav',
};
