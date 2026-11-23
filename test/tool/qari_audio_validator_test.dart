import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_audio_format.dart';

import '../../tool/qari_audio_validator.dart';

const String _silenceFixture = 'test/fixtures/audio/silence_0.2s.wav';

void main() {
  late Directory temp;
  const Map<int, int> counts = <int, int>{1: 7, 2: 286};

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('qflow_qari_validate_');
  });

  tearDown(() async {
    if (await temp.exists()) {
      await temp.delete(recursive: true);
    }
  });

  Future<void> writeManifest(Map<String, Object?> qaris) async {
    await File('${temp.path}/manifest.json').writeAsString(
      jsonEncode(<String, Object?>{
        'format': 'qflow-qari-audio',
        'version': 1,
        'qaris': qaris,
      }),
    );
  }

  Future<void> copySilence(String relative) async {
    final File target = File('${temp.path}/$relative');
    await target.parent.create(recursive: true);
    await File(_silenceFixture).copy(target.path);
  }

  test(
    'accepts a licensed fixture with canonical keys and real file',
    () async {
      await copySilence('qari-001/1_1.wav');
      await writeManifest(<String, Object?>{
        'qari-001': <String, Object?>{
          'name': 'Fixture Reciter',
          'license': 'CC0-1.0 (generated silence fixture)',
          'source': 'test/fixtures/audio/silence_0.2s.wav',
          'files': <String, Object?>{'1:1': 'qari-001/1_1.wav'},
        },
      });

      final QariValidationResult result = validateQariAudio(
        root: temp,
        ayahCounts: counts,
      );

      expect(result.isValid, isTrue, reason: result.errors.join('\n'));
      expect(result.errors, isEmpty);
      expect(result.warnings, isEmpty);
      expect(result.audioCount, 1);
      expect(result.actualAudioCount, 1);
      expect(supportedQariAudioExtensions, contains('.wav'));
    },
  );

  test(
    'rejects missing license, bad keys, traversal, format, and file',
    () async {
      await writeManifest(<String, Object?>{
        'qari-001': <String, Object?>{
          'name': 'Fixture Reciter',
          'files': <String, Object?>{
            '1:99': 'qari-001/1_99.wav',
            'not-a-key': 'qari-001/x.wav',
            '1:2': '../outside.wav',
            '2:1': 'qari-001/audio.txt',
            '1:1': 'qari-001/missing.wav',
          },
        },
      });

      final QariValidationResult result = validateQariAudio(
        root: temp,
        ayahCounts: counts,
      );
      final String joined = result.errors.join('\n');

      expect(result.isValid, isFalse);
      expect(joined, contains('license wajib diisi'));
      expect(joined, contains('source wajib diisi'));
      expect(joined, contains('tidak ada pada korpus'));
      expect(joined, contains('bukan surah:ayah'));
      expect(joined, contains('Path tidak aman'));
      expect(joined, contains('Format audio tidak didukung'));
      expect(joined, contains('Berkas audio tidak ditemukan'));
    },
  );

  test('rejects empty and mismatched audio content', () async {
    await File('${temp.path}/qari-001/empty.wav').create(recursive: true);
    await File('${temp.path}/qari-001/fake.mp3')
        .writeAsString('ini bukan audio');
    await copySilence('qari-001/mismatch.mp3');
    await writeManifest(<String, Object?>{
      'qari-001': <String, Object?>{
        'name': 'Fixture Reciter',
        'license': 'CC0-1.0',
        'source': 'local fixture',
        'files': <String, Object?>{
          '1:1': 'qari-001/empty.wav',
          '1:2': 'qari-001/fake.mp3',
          '1:3': 'qari-001/mismatch.mp3',
        },
      },
    });

    final QariValidationResult result = validateQariAudio(
      root: temp,
      ayahCounts: counts,
    );
    final String joined = result.errors.join('\n');

    expect(result.isValid, isFalse);
    expect(joined, contains('kosong/tidak memiliki header'));
    expect(joined, contains('tidak cocok dengan ekstensi'));
    expect(result.audioCount, 3);
    expect(result.actualAudioCount, 3);
    expect(
      hasSupportedQariAudioSignature('.ogg', <int>[
        0x4F,
        0x67,
        0x67,
        0x53,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
      ]),
      isTrue,
    );
    expect(hasSupportedQariAudioSignature('.wav', <int>[1, 2, 3]), isFalse);
  });

  test('rejects duplicate paths and warns about unregistered files', () async {
    await copySilence('qari-001/1_1.wav');
    await copySilence('qari-001/extra.wav');
    await writeManifest(<String, Object?>{
      'qari-001': <String, Object?>{
        'name': 'Fixture Reciter',
        'license': 'CC0-1.0',
        'source': 'local fixture',
        'files': <String, Object?>{
          '1:1': 'qari-001/1_1.wav',
          '1:2': 'qari-001/1_1.wav',
        },
      },
    });

    final QariValidationResult result = validateQariAudio(
      root: temp,
      ayahCounts: counts,
    );

    expect(result.isValid, isFalse);
    expect(result.errors.join('\n'), contains('dipakai lebih dari satu entri'));
    expect(
      result.warnings.join('\n'),
      contains('berkas tidak terdaftar di manifest: qari-001/extra.wav'),
    );
    expect(result.actualAudioCount, 2);
  });

  test(
    'empty manifest is an infrastructure state unless audio is required',
    () async {
      await writeManifest(<String, Object?>{
        'qari-001': <String, Object?>{'name': 'Fixture Reciter', 'files': {}},
      });

      final QariValidationResult optional = validateQariAudio(
        root: temp,
        ayahCounts: counts,
      );
      expect(optional.isValid, isTrue);
      expect(optional.audioCount, 0);

      final QariValidationResult required = validateQariAudio(
        root: temp,
        ayahCounts: counts,
        requireAudio: true,
      );
      expect(required.isValid, isFalse);
      expect(required.errors.join('\n'), contains('0 berkas'));
    },
  );

  test(
    'loads the real 114-surah corpus and validates bundled manifest',
    () async {
      final Map<int, int> realCounts = loadQuranAyahCounts();
      expect(realCounts, hasLength(114));
      expect(realCounts.values.reduce((int a, int b) => a + b), 6236);

      final QariValidationResult bundled = validateQariAudio(
        root: Directory('assets/audio/qari'),
        ayahCounts: realCounts,
      );
      expect(bundled.isValid, isTrue, reason: bundled.errors.join('\n'));
      expect(bundled.warnings, isEmpty);
      expect(bundled.audioCount, 0);
      expect(bundled.actualAudioCount, 0);
    },
  );

  test('reports unreadable manifest without throwing', () async {
    await File('${temp.path}/manifest.json').writeAsString('{"format":');
    final QariValidationResult result = validateQariAudio(
      root: temp,
      ayahCounts: counts,
    );
    expect(result.isValid, isFalse);
    expect(result.errors.join('\n'), contains('bukan JSON valid'));
  });
}
