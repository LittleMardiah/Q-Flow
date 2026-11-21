import 'package:path/path.dart' as p;

import '../../security/validators.dart';
import '../datasources/local/audio_storage.dart';
import 'qari_audio_catalog.dart';

/// Cache/pencarian berkas audio Qari di dokumen aplikasi.
///
/// Abstraksi ini membuat service playback dapat diuji tanpa path_provider
/// atau filesystem nyata.
abstract class QariLocalAudioStore {
  Future<String?> findExisting({
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  });

  Future<String?> cacheAsset(
    QariAudioAsset asset, {
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  });
}

/// Implementasi produksi di atas [AudioStorage].
class FileQariLocalAudioStore implements QariLocalAudioStore {
  FileQariLocalAudioStore({Future<AudioStorage> Function()? storageFactory})
    : _storageFactory = storageFactory ?? AudioStorage.create;

  static const List<String> _supportedExtensions = <String>[
    '.aac',
    '.m4a',
    '.mp3',
    '.ogg',
    '.wav',
  ];

  final Future<AudioStorage> Function() _storageFactory;
  AudioStorage? _storage;

  Future<AudioStorage> _getStorage() async {
    return _storage ??= await _storageFactory();
  }

  @override
  Future<String?> findExisting({
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) async {
    final AudioStorage storage = await _getStorage();
    final List<String> candidates = <String>[
      if (surahNumber != null)
        for (final String extension in _supportedExtensions)
          storage
              .getQariAudioPath(qariId, '$surahNumber', ayah)
              .replaceFirst(RegExp(r'\.aac$'), extension),
      storage.getQariAudioPath(qariId, surahName, ayah),
    ];
    for (final String relativePath in candidates.toSet()) {
      if (!InputValidator.isSafeRelativePath(relativePath)) {
        continue;
      }
      if (await storage.fileExists(relativePath)) {
        return storage.getFullAudioPath(relativePath);
      }
    }
    return null;
  }

  @override
  Future<String?> cacheAsset(
    QariAudioAsset asset, {
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) async {
    final AudioStorage storage = await _getStorage();
    final String extension = _safeExtension(asset.fileName);
    final String label = surahNumber?.toString() ?? surahName;
    final String relativePath = p.join(
      'qari_audio',
      qariId,
      '${_safeSegment(label)}_$ayah$extension',
    );
    if (!InputValidator.isSafeRelativePath(relativePath)) {
      throw ArgumentError('Unsafe Qari cache path.');
    }
    await storage.copyAssetToLocal(asset.assetPath, relativePath);
    return storage.getFullAudioPath(relativePath);
  }

  static String _safeExtension(String fileName) {
    final String extension = p.extension(fileName).toLowerCase();
    if (!_supportedExtensions.contains(extension)) {
      throw ArgumentError('Format audio Qari tidak didukung: $extension');
    }
    return extension;
  }

  static String _safeSegment(String value) {
    return value.replaceAll(RegExp(r'[/\\:*?"<>|]'), '_');
  }
}
