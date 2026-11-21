import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:q_flow/data/datasources/local/audio_storage.dart';

/// Unit test AudioStorage. Method yang menguji path builder murni maupun
/// guard keamanan (isSafeRelativePath=false) memakai instance nyata melalui
/// AudioStorage.create() dengan path_provider di-mock (dir temp).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<AudioStorage> makeStorage() async {
    final Directory tmp = await Directory.systemTemp.createTemp('qf_qari_');
    addTearDown(() async {
      if (Directory(tmp.path).existsSync()) {
        await Directory(tmp.path).delete(recursive: true);
      }
    });
    const MethodChannel channel = MethodChannel(
      'plugins.flutter.io/path_provider',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async => tmp.path);
    return AudioStorage.create();
  }

  group('AudioStorage.getQariAudioPath', () {
    test(
      'returns correct relative path for given qariId, surah, ayah',
      () async {
        final AudioStorage storage = await makeStorage();
        final String path = storage.getQariAudioPath(
          'qari-001',
          'Al-Fatiha',
          1,
        );
        expect(path, p.join('qari_audio', 'qari-001', 'Al-Fatiha_1.aac'));
      },
    );

    test('sanitizes illegal characters in surah name', () async {
      final AudioStorage storage = await makeStorage();
      final String path = storage.getQariAudioPath('q1', 'Surah/Name', 5);
      expect(path, contains('Surah_Name_5.aac'));
      expect(path, isNot(contains('Surah/Name')));
    });

    test('handles ayah number correctly', () async {
      final AudioStorage storage = await makeStorage();
      final String path = storage.getQariAudioPath('q1', 'Al-Baqarah', 286);
      expect(path, endsWith('Al-Baqarah_286.aac'));
    });

    test('path always starts with qari_audio directory', () async {
      final AudioStorage storage = await makeStorage();
      final String path = storage.getQariAudioPath('q1', 'test', 1);
      expect(path, startsWith('qari_audio'));
    });

    test('surah name with colons and backslashes is sanitized', () async {
      final AudioStorage storage = await makeStorage();
      final String path = storage.getQariAudioPath('q1', 'A:B\\C', 10);
      final String surahPart = p.basename(path);
      expect(surahPart, 'A_B_C_10.aac');
    });
  });

  group('AudioStorage.fileExists (unsafe path)', () {
    test('returns false for path with traversal', () async {
      final AudioStorage storage = await makeStorage();
      expect(await storage.fileExists('../../../etc/passwd'), isFalse);
    });

    test('returns false for absolute path', () async {
      final AudioStorage storage = await makeStorage();
      expect(await storage.fileExists('/tmp/test.aac'), isFalse);
    });

    test('returns false for path with null byte', () async {
      final AudioStorage storage = await makeStorage();
      expect(await storage.fileExists('test\x00file.aac'), isFalse);
    });

    test('returns false for path with drive letter', () async {
      final AudioStorage storage = await makeStorage();
      expect(await storage.fileExists('C:\\Windows\\test.aac'), isFalse);
    });
  });

  group('AudioStorage.getFullAudioPath (unsafe path)', () {
    test('throws ArgumentError for traversal path', () async {
      final AudioStorage storage = await makeStorage();
      expect(
        () => storage.getFullAudioPath('../../etc/passwd'),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('throws ArgumentError for absolute path', () async {
      final AudioStorage storage = await makeStorage();
      expect(
        () => storage.getFullAudioPath('/tmp/test.aac'),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('throws ArgumentError for drive letter path', () async {
      final AudioStorage storage = await makeStorage();
      expect(
        () => storage.getFullAudioPath('D:\\test.aac'),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('AudioStorage.getFullAudioPath (safe path)', () {
    test(
      'returns absolute full path anchored under the documents parent',
      () async {
        final AudioStorage storage = await makeStorage();
        const String relative = 'qari_audio/qari-001/Al-Fatiha_1.aac';
        final String full = await storage.getFullAudioPath(relative);
        expect(
          p.isAbsolute(full),
          isTrue,
          reason: 'should be anchored under the app documents directory',
        );
        expect(full, endsWith(relative));
        expect(full, isNot(equals(relative)));
      },
    );

    test('resolves a nested safe path without throwing', () async {
      final AudioStorage storage = await makeStorage();
      final String full = await storage.getFullAudioPath(
        'qari_audio/qari-002/An-Nas_114.aac',
      );
      expect(full, endsWith('An-Nas_114.aac'));
    });
  });

  group('AudioStorage.copyAssetToLocal (safe path)', () {
    test('skips asset copy when target file already exists', () async {
      final AudioStorage storage = await makeStorage();
      const String relative = 'qari_audio/qari-001/Al-Fatiha_1.aac';
      final String fullPath = await storage.getFullAudioPath(relative);
      final File target = File(fullPath);
      await target.parent.create(recursive: true);
      await target.writeAsString('existing-content');

      await storage.copyAssetToLocal('assets/unused.aac', relative);

      expect(await target.readAsString(), 'existing-content');
    });
  });

  group('AudioStorage.copyAssetToLocal (unsafe path)', () {
    test('throws ArgumentError for traversal local path', () async {
      final AudioStorage storage = await makeStorage();
      expect(
        () => storage.copyAssetToLocal('assets/test.aac', '../../evil.aac'),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('throws ArgumentError for absolute local path', () async {
      final AudioStorage storage = await makeStorage();
      expect(
        () => storage.copyAssetToLocal('assets/test.aac', '/tmp/evil.aac'),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('throws ArgumentError for drive letter local path', () async {
      final AudioStorage storage = await makeStorage();
      expect(
        () => storage.copyAssetToLocal('assets/test.aac', 'C:\\evil.aac'),
        throwsA(isA<ArgumentError>()),
      );
    });
  });
}
