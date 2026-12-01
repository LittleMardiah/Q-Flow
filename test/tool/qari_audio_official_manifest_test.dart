import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_profiles.dart';

import '../../tool/qari_audio_validator.dart';

/// Putaran 68: validator harus memastikan dua Qari resmi terdaftar, melaporkan
/// jumlah Qari/berkas secara akurat, dan tetap deterministik saat belum ada
/// audio berlisensi (kondisi infrastruktur, bukan klaim audio tersedia).
void main() {
  late Directory temp;
  const Map<int, int> counts = <int, int>{1: 7, 2: 286};

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('qflow_qari_official_');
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

  test('bundled manifest registers both official qaris and 0 audio', () {
    final Map<int, int> realCounts = loadQuranAyahCounts();
    final QariValidationResult result = validateQariAudio(
      root: Directory('assets/audio/qari'),
      ayahCounts: realCounts,
      requiredQaris: QariProfiles.manifestNames,
    );

    expect(result.isValid, isTrue, reason: result.errors.join('\n'));
    expect(result.warnings, isEmpty);
    expect(result.qariCount, 7);
    expect(result.audioCount, 0);
    expect(result.actualAudioCount, 0);
  });

  test('official qari without files still validates but is reported', () async {
    await writeManifest(<String, Object?>{
      'qari-alafasy': <String, Object?>{
        'name': 'Mishary Rashid Alafasy',
        'files': {},
      },
      'qari-maher': <String, Object?>{'name': 'Maher Al Muaiqly', 'files': {}},
    });

    final QariValidationResult result = validateQariAudio(
      root: temp,
      ayahCounts: counts,
      requiredQaris: QariProfiles.manifestNames,
    );
    expect(result.isValid, isTrue, reason: result.errors.join('\n'));
    expect(result.qariCount, 2);
    expect(result.audioCount, 0);

    final QariValidationResult required = validateQariAudio(
      root: temp,
      ayahCounts: counts,
      requiredQaris: QariProfiles.manifestNames,
      requireAudio: true,
    );
    expect(required.isValid, isFalse);
    expect(required.errors.join('\n'), contains('0 berkas'));
  });

  test('missing official qari id is rejected', () async {
    await writeManifest(<String, Object?>{
      'qari-alafasy': <String, Object?>{
        'name': 'Mishary Rashid Alafasy',
        'files': {},
      },
    });

    final QariValidationResult result = validateQariAudio(
      root: temp,
      ayahCounts: counts,
      requiredQaris: QariProfiles.manifestNames,
    );
    expect(result.isValid, isFalse);
    expect(
      result.errors.join('\n'),
      contains('Qari resmi "qari-maher" (Maher Al Muaiqly) tidak terdaftar'),
    );
  });

  test(
    'renamed official qari is a warning, not a false availability',
    () async {
      await writeManifest(<String, Object?>{
        'qari-alafasy': <String, Object?>{'name': 'Reciter Salah', 'files': {}},
        'qari-maher': <String, Object?>{
          'name': 'Maher Al Muaiqly',
          'files': {},
        },
      });

      final QariValidationResult result = validateQariAudio(
        root: temp,
        ayahCounts: counts,
        requiredQaris: QariProfiles.manifestNames,
      );
      expect(result.isValid, isTrue);
      expect(
        result.warnings.join('\n'),
        contains('berbeda dari profil resmi (Mishary Rashid Alafasy)'),
      );
      expect(result.audioCount, 0);
    },
  );
}
