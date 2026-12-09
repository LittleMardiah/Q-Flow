import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../security/validators.dart';
import 'qari_audio_format.dart';

/// Satu berkas ayat hasil unduhan surah di penyimpanan lokal.
@immutable
class DownloadedAyahFile {
  const DownloadedAyahFile({
    required this.qariId,
    required this.surahNumber,
    required this.ayah,
    required this.bytes,
    required this.path,
  });

  final String qariId;
  final int surahNumber;
  final int ayah;
  final int bytes;

  /// Path absolut yang dapat langsung dibaca pemutar audio.
  final String path;
}

/// Ringkasan unduhan per kombinasi Qari + Surah untuk daftar di Setelan.
@immutable
class SurahDownloadSummary {
  const SurahDownloadSummary({
    required this.qariId,
    required this.surahNumber,
    required this.ayahCount,
    required this.bytes,
  });

  final String qariId;
  final int surahNumber;
  final int ayahCount;
  final int bytes;

  bool get isEmpty => ayahCount == 0;
}

/// Penyimpanan berkas unduhan; diabstraksi agar dapat diuji tanpa filesystem
/// nyata dan agar Web (tanpa FS native) aman.
abstract class SurahDownloadStore {
  /// `false` di Web: unduhan surah tidak ditawarkan, streaming tetap jalan.
  bool get supported;

  Future<List<DownloadedAyahFile>> scan();

  Future<DownloadedAyahFile> saveAyah({
    required String qariId,
    required int surahNumber,
    required int ayah,
    required List<int> bytes,
    required String extension,
  });

  Future<void> deleteSurah(String qariId, int surahNumber);

  Future<void> deleteQari(String qariId);
}

/// Implementasi produksi: `<documents>/qari_audio/<qariId>/<surah>_<ayah>.mp3`.
///
/// Nama berkas sengaja sama dengan kandidat [QariLocalAudioStore] sehingga
/// pemutar otomatis memprioritaskan unduhan lokal sebelum aset/CDN.
class FileSurahDownloadStore implements SurahDownloadStore {
  FileSurahDownloadStore({this.rootProvider});

  /// Folder induk `qari_audio`; dapat diganti pada test.
  final Future<Directory> Function()? rootProvider;

  @override
  bool get supported => !kIsWeb;

  static final RegExp _fileNamePattern = RegExp(
    r'^(\d{1,3})_(\d{1,3})(\.[a-z0-9]+)$',
    caseSensitive: false,
  );

  Future<Directory> _root() async {
    final Future<Directory> Function()? provider = rootProvider;
    if (provider != null) {
      return provider();
    }
    final Directory docs = await getApplicationDocumentsDirectory();
    return Directory(p.join(docs.path, 'qari_audio'));
  }

  @override
  Future<List<DownloadedAyahFile>> scan() async {
    if (!supported) {
      return const <DownloadedAyahFile>[];
    }
    final Directory root = await _root();
    if (!root.existsSync()) {
      return const <DownloadedAyahFile>[];
    }
    final List<DownloadedAyahFile> files = <DownloadedAyahFile>[];
    for (final FileSystemEntity entity in root.listSync(recursive: true)) {
      if (entity is! File) {
        continue;
      }
      final String relative = p.relative(entity.path, from: root.path);
      final List<String> parts = p.split(relative);
      // `<qariId>/<surah>_<ayah>.<ext>` minimal dua segmen.
      if (parts.length < 2) {
        continue;
      }
      final String qariId = parts.first;
      final Match? match = _fileNamePattern.firstMatch(parts.last);
      if (match == null) {
        continue;
      }
      final String extension = match.group(3)!.toLowerCase();
      if (!supportedQariAudioExtensions.contains(extension)) {
        continue;
      }
      final int? surah = int.tryParse(match.group(1)!);
      final int? ayah = int.tryParse(match.group(2)!);
      if (surah == null || ayah == null) {
        continue;
      }
      files.add(
        DownloadedAyahFile(
          qariId: qariId,
          surahNumber: surah,
          ayah: ayah,
          bytes: entity.lengthSync(),
          path: entity.path,
        ),
      );
    }
    return files;
  }

  @override
  Future<DownloadedAyahFile> saveAyah({
    required String qariId,
    required int surahNumber,
    required int ayah,
    required List<int> bytes,
    required String extension,
  }) async {
    if (!supported) {
      throw UnsupportedError('Unduhan audio tidak tersedia di Web.');
    }
    final String safeExtension = extension.startsWith('.')
        ? extension.toLowerCase()
        : '.$extension'.toLowerCase();
    if (!supportedQariAudioExtensions.contains(safeExtension)) {
      throw ArgumentError('Format audio tidak didukung: $safeExtension');
    }
    final String fileName = '${surahNumber}_$ayah$safeExtension';
    final String relative = p.join('qari_audio', qariId, fileName);
    if (!InputValidator.isSafeRelativePath(relative)) {
      throw ArgumentError('Path unduhan tidak aman.');
    }
    final Directory root = await _root();
    final Directory targetDir = Directory(p.join(root.path, qariId));
    if (!targetDir.existsSync()) {
      await targetDir.create(recursive: true);
    }
    final File file = File(p.join(targetDir.path, fileName));
    await file.writeAsBytes(bytes, flush: true);
    return DownloadedAyahFile(
      qariId: qariId,
      surahNumber: surahNumber,
      ayah: ayah,
      bytes: bytes.length,
      path: file.path,
    );
  }

  Future<Directory> _qariDir(String qariId) async {
    final Directory root = await _root();
    return Directory(p.join(root.path, qariId));
  }

  @override
  Future<void> deleteSurah(String qariId, int surahNumber) async {
    if (!supported) {
      return;
    }
    final Directory dir = await _qariDir(qariId);
    if (!dir.existsSync()) {
      return;
    }
    final String prefix = '${surahNumber}_';
    for (final FileSystemEntity entity in dir.listSync()) {
      if (entity is File && p.basename(entity.path).startsWith(prefix)) {
        await entity.delete();
      }
    }
  }

  @override
  Future<void> deleteQari(String qariId) async {
    if (!supported) {
      return;
    }
    final Directory dir = await _qariDir(qariId);
    if (dir.existsSync()) {
      await dir.delete(recursive: true);
    }
  }
}

/// Progres unduhan satu surah (0..1) yang dapat didengarkan UI.
class SurahDownloadTask {
  SurahDownloadTask({
    required this.qariId,
    required this.surahNumber,
    required this.totalAyahs,
  });

  final String qariId;
  final int surahNumber;
  final int totalAyahs;

  final ValueNotifier<double> progress = ValueNotifier<double>(0);
  final Completer<bool> _completer = Completer<bool>();

  bool _cancelRequested = false;
  bool _completed = false;
  String? error;

  Future<bool> get done => _completer.future;
  bool get isCancelled => _cancelRequested;
  bool get isCompleted => _completed;

  /// Membatalkan unduhan; ayat yang sudah tertulis tetap tersimpan.
  void cancel() {
    _cancelRequested = true;
  }

  void _finish(bool success) {
    if (_completer.isCompleted) {
      return;
    }
    _completed = true;
    _completer.complete(success);
  }

  void dispose() => progress.dispose();
}

/// Manajer unduhan audio surah per Qari.
///
/// Indeks dibangun sekali saat startup (`loadIndex`) lalu disimpan di memori
/// sehingga pengecekan "sudah terunduh?" tidak menyentuh disk berulang kali.
class SurahDownloadManager extends ChangeNotifier {
  SurahDownloadManager({SurahDownloadStore? store, AudioBytesFetcher? fetch})
    : _store = store ?? FileSurahDownloadStore(),
      _fetch = fetch ?? _defaultFetch;

  final SurahDownloadStore _store;
  final AudioBytesFetcher _fetch;

  final Map<String, Map<int, Map<int, DownloadedAyahFile>>> _index =
      <String, Map<int, Map<int, DownloadedAyahFile>>>{};
  final Map<String, SurahDownloadTask> _tasks = <String, SurahDownloadTask>{};

  bool _indexLoaded = false;
  bool _indexFailed = false;
  Future<void>? _loading;

  bool get isSupported => _store.supported;
  bool get indexLoaded => _indexLoaded;

  /// `true` bila pemindaian direktori gagal (izin/plugin); UI memperlakukan
  /// sebagai "belum ada unduhan" tanpa menjatuhkan layar.
  bool get indexFailed => _indexFailed;

  static String _key(String qariId, int surahNumber) => '$qariId|$surahNumber';

  /// Pindai direktori satu kali. Aman dipanggil berulang/kembar.
  Future<void> loadIndex() {
    if (_indexLoaded) {
      return Future<void>.value();
    }
    return _loading ??= _loadIndex();
  }

  Future<void> _loadIndex() async {
    try {
      final List<DownloadedAyahFile> files = await _store.scan();
      for (final DownloadedAyahFile file in files) {
        _index
                .putIfAbsent(
                  file.qariId,
                  () => <int, Map<int, DownloadedAyahFile>>{},
                )
                .putIfAbsent(
                  file.surahNumber,
                  () => <int, DownloadedAyahFile>{},
                )[file.ayah] =
            file;
      }
    } catch (_) {
      _indexFailed = true;
    }
    _indexLoaded = true;
    _loading = null;
    notifyListeners();
  }

  int downloadedAyahs(String qariId, int surahNumber) =>
      _index[qariId]?[surahNumber]?.length ?? 0;

  bool isSurahDownloaded(
    String qariId,
    int surahNumber, {
    required int totalAyahs,
  }) {
    if (totalAyahs <= 0) {
      return downloadedAyahs(qariId, surahNumber) > 0;
    }
    return downloadedAyahs(qariId, surahNumber) >= totalAyahs;
  }

  /// Path lokal ayat bila sudah terunduh.
  String? localPathFor(String qariId, int surahNumber, int ayah) =>
      _index[qariId]?[surahNumber]?[ayah]?.path;

  int totalBytes(String qariId) {
    int bytes = 0;
    for (final Map<int, DownloadedAyahFile> surah
        in _index[qariId]?.values ?? const <Map<int, DownloadedAyahFile>>[]) {
      for (final DownloadedAyahFile file in surah.values) {
        bytes += file.bytes;
      }
    }
    return bytes;
  }

  List<SurahDownloadSummary> summaries() {
    final List<SurahDownloadSummary> result = <SurahDownloadSummary>[];
    for (final MapEntry<String, Map<int, Map<int, DownloadedAyahFile>>>
        qariEntry
        in _index.entries) {
      for (final MapEntry<int, Map<int, DownloadedAyahFile>> surahEntry
          in qariEntry.value.entries) {
        if (surahEntry.value.isEmpty) {
          continue;
        }
        int bytes = 0;
        for (final DownloadedAyahFile file in surahEntry.value.values) {
          bytes += file.bytes;
        }
        result.add(
          SurahDownloadSummary(
            qariId: qariEntry.key,
            surahNumber: surahEntry.key,
            ayahCount: surahEntry.value.length,
            bytes: bytes,
          ),
        );
      }
    }
    result.sort((SurahDownloadSummary a, SurahDownloadSummary b) {
      final int byQari = a.qariId.compareTo(b.qariId);
      return byQari != 0 ? byQari : a.surahNumber.compareTo(b.surahNumber);
    });
    return result;
  }

  SurahDownloadTask? activeTask(String qariId, int surahNumber) =>
      _tasks[_key(qariId, surahNumber)];

  /// Unduh ayat-ayat [ayahs] satu per satu (hemat memori) dan simpan segera.
  ///
  /// [urlFor] mengembalikan URL per ayat; ekstensi berkas mengikuti URL
  /// (fallback `.mp3`). Ayat yang sudah ada dilewati.
  SurahDownloadTask downloadSurah({
    required String qariId,
    required int surahNumber,
    required List<int> ayahs,
    required String Function(int ayah) urlFor,
    required int totalAyahs,
  }) {
    final String key = _key(qariId, surahNumber);
    final SurahDownloadTask? existing = _tasks[key];
    if (existing != null && !existing.isCompleted) {
      return existing;
    }
    final SurahDownloadTask task = SurahDownloadTask(
      qariId: qariId,
      surahNumber: surahNumber,
      totalAyahs: totalAyahs,
    );
    _tasks[key] = task;
    unawaited(_runDownload(task: task, ayahs: ayahs, urlFor: urlFor));
    return task;
  }

  Future<void> _runDownload({
    required SurahDownloadTask task,
    required List<int> ayahs,
    required String Function(int ayah) urlFor,
  }) async {
    if (!_store.supported) {
      task.error = 'unsupported';
      task._finish(false);
      notifyListeners();
      return;
    }
    final Map<int, DownloadedAyahFile> surahFiles = _index
        .putIfAbsent(task.qariId, () => <int, Map<int, DownloadedAyahFile>>{})
        .putIfAbsent(task.surahNumber, () => <int, DownloadedAyahFile>{});
    final int total = task.totalAyahs > 0 ? task.totalAyahs : ayahs.length;
    int done = surahFiles.length;
    try {
      for (final int ayah in ayahs) {
        if (task._cancelRequested) {
          break;
        }
        if (surahFiles.containsKey(ayah)) {
          continue;
        }
        final Uri uri = Uri.parse(urlFor(ayah));
        final List<int> bytes = await _fetch(uri);
        if (task._cancelRequested) {
          break;
        }
        final DownloadedAyahFile saved = await _store.saveAyah(
          qariId: task.qariId,
          surahNumber: task.surahNumber,
          ayah: ayah,
          bytes: bytes,
          extension: _extensionOf(uri),
        );
        surahFiles[ayah] = saved;
        done = surahFiles.length;
        task.progress.value = total <= 0 ? 0 : (done / total).clamp(0.0, 1.0);
        notifyListeners();
      }
    } catch (e) {
      task.error = '$e';
      task._finish(false);
      notifyListeners();
      return;
    }
    final bool complete = done >= total && total > 0;
    task.progress.value = complete
        ? 1
        : (total <= 0 ? 0 : (done / total).clamp(0.0, 1.0));
    task._finish(complete);
    notifyListeners();
  }

  static String _extensionOf(Uri uri) {
    final String extension = p.extension(uri.path).toLowerCase();
    return supportedQariAudioExtensions.contains(extension)
        ? extension
        : '.mp3';
  }

  Future<void> deleteSurah(String qariId, int surahNumber) async {
    await _store.deleteSurah(qariId, surahNumber);
    _index[qariId]?.remove(surahNumber);
    if (_index[qariId]?.isEmpty ?? false) {
      _index.remove(qariId);
    }
    notifyListeners();
  }

  Future<void> deleteQari(String qariId) async {
    await _store.deleteQari(qariId);
    _index.remove(qariId);
    notifyListeners();
  }

  static Future<List<int>> _defaultFetch(Uri uri) async {
    final HttpClient client = HttpClient();
    try {
      final HttpClientRequest request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.acceptHeader, 'audio/*');
      final HttpClientResponse response = await request.close();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('HTTP ${response.statusCode} untuk $uri', uri: uri);
      }
      final List<int> bytes = <int>[];
      await for (final List<int> chunk in response) {
        bytes.addAll(chunk);
      }
      return bytes;
    } finally {
      client.close(force: true);
    }
  }
}

typedef AudioBytesFetcher = Future<List<int>> Function(Uri uri);
