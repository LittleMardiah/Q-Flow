import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../../security/validators.dart';
import 'qari_audio_format.dart';

/// Satu berkas Qari yang dipetakan ke ayat kanonik `surah:ayah`.
class QariAudioAsset {
  final String assetPath;
  final String fileName;

  const QariAudioAsset({required this.assetPath, required this.fileName});
}

typedef QariManifestLoader = Future<String> Function();

/// Katalog aset Qari lokal.
///
/// Manifest berada di [manifestAssetPath]. Setiap entri memakai kunci
/// `surah:ayah` dan nilai path relatif terhadap folder `assets/audio/qari/`.
/// Tidak ada URL jaringan dan tidak ada audio placeholder yang diputar diam-diam:
/// ayat yang tidak terdaftar akan dilaporkan belum tersedia oleh service.
class QariAudioCatalog {
  QariAudioCatalog({QariManifestLoader? loadManifest})
    : _loadManifest = loadManifest ?? _loadBundledManifest;

  static const String manifestAssetPath = 'assets/audio/qari/manifest.json';
  static const String assetRoot = 'assets/audio/qari';
  static const String manifestFormat = 'qflow-qari-audio';
  static const int manifestVersion = 1;

  final QariManifestLoader _loadManifest;
  Future<Map<String, Object?>?>? _manifest;

  static Future<String> _loadBundledManifest() {
    return rootBundle.loadString(manifestAssetPath);
  }

  Future<Map<String, Object?>?> _readManifest() {
    return _manifest ??= _parseManifest();
  }

  Future<Map<String, Object?>?> _parseManifest() async {
    try {
      final String raw = await _loadManifest();
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }
      if (decoded['format'] != manifestFormat ||
          decoded['version'] != manifestVersion) {
        return null;
      }
      final Object? qaris = decoded['qaris'];
      if (qaris is! Map<String, dynamic>) {
        return null;
      }
      return qaris.cast<String, Object?>();
    } catch (_) {
      return null;
    }
  }

  /// Cari aset untuk [qariId] dan [verseKey] (`surah:ayah`).
  Future<QariAudioAsset?> find({
    required String qariId,
    required String verseKey,
  }) async {
    final Map<String, Object?>? qaris = await _readManifest();
    if (qaris == null) {
      return null;
    }
    final Object? entry = qaris[qariId];
    if (entry is! Map) {
      return null;
    }
    final Object? files = entry['files'];
    if (files is! Map) {
      return null;
    }
    final Object? relative = files[verseKey];
    if (relative is! String) {
      return null;
    }
    final String trimmed = relative.trim();
    if (trimmed.isEmpty ||
        !InputValidator.isSafeRelativePath(trimmed) ||
        !isSupportedQariAudioPath(trimmed)) {
      return null;
    }
    final String normalized = p.posix.normalize(trimmed);
    if (normalized == '.' ||
        normalized == '..' ||
        normalized.startsWith('../') ||
        p.posix.isAbsolute(normalized)) {
      return null;
    }
    final String fileName = p.posix.basename(normalized);
    if (fileName.isEmpty) {
      return null;
    }
    return QariAudioAsset(
      assetPath: p.posix.join(assetRoot, normalized),
      fileName: fileName,
    );
  }
}
