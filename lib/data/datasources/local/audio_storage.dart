import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../security/validators.dart';

class AudioStorage {
  AudioStorage._();

  static const String _qariAudioDir = 'qari_audio';

  static Future<AudioStorage> create() async {
    final Directory dir = await getApplicationDocumentsDirectory();
    final Directory qariDir = Directory(p.join(dir.path, _qariAudioDir));
    if (!qariDir.existsSync()) {
      await qariDir.create(recursive: true);
    }
    return AudioStorage._();
  }

  Future<Directory> get _baseDir async {
    final Directory dir = await getApplicationDocumentsDirectory();
    return Directory(p.join(dir.path, _qariAudioDir));
  }

  String getQariAudioPath(String qariId, String surah, int ayah) {
    final String safeSurah = surah.replaceAll(RegExp(r'[/\\:*?"<>|]'), '_');
    return p.join(_qariAudioDir, qariId, '${safeSurah}_$ayah.aac');
  }

  Future<bool> fileExists(String relativePath) async {
    if (!InputValidator.isSafeRelativePath(relativePath)) {
      return false;
    }
    final Directory base = await _baseDir;
    final String fullPath = p.join(base.parent.path, relativePath);
    return File(fullPath).existsSync();
  }

  Future<String> getFullAudioPath(String relativePath) async {
    if (!InputValidator.isSafeRelativePath(relativePath)) {
      throw ArgumentError('Unsafe relative path: $relativePath');
    }
    final Directory base = await _baseDir;
    return p.join(base.parent.path, relativePath);
  }

  Future<void> copyAssetToLocal(
    String assetPath,
    String localRelativePath,
  ) async {
    if (!InputValidator.isSafeRelativePath(localRelativePath)) {
      throw ArgumentError('Unsafe local path: $localRelativePath');
    }
    final Directory base = await _baseDir;
    final String targetParentDir = p.dirname(localRelativePath);
    final Directory targetDir = Directory(
      p.join(base.parent.path, targetParentDir),
    );
    if (!targetDir.existsSync()) {
      await targetDir.create(recursive: true);
    }

    final String fullPath = p.join(base.parent.path, localRelativePath);
    final File targetFile = File(fullPath);
    if (!targetFile.existsSync()) {
      final ByteData data = await rootBundle.load(assetPath);
      final List<int> bytes = data.buffer.asUint8List();
      await targetFile.writeAsBytes(bytes, flush: true);
    }
  }
}
