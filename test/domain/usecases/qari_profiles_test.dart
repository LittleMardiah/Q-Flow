import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_audio_catalog.dart';
import 'package:q_flow/data/audio/qari_profiles.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';

/// Putaran 68: konfigurasi resmi dua Qari prioritas harus konsisten antara
/// profil Dart, manifest, tabel `qaris`, dan kunci audio korpus.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Qari profiles', () {
    test('exposes exactly the two official qaris with stable ids', () {
      expect(QariProfiles.official, hasLength(2));
      expect(QariProfiles.official.map((QariProfile q) => q.id), <String>[
        'qari-alafasy',
        'qari-maher',
      ]);
      expect(QariProfiles.alafasy.name, 'Mishary Rashid Alafasy');
      expect(QariProfiles.maher.name, 'Maher Al Muaiqly');
      expect(QariProfiles.manifestNames, <String, String>{
        'qari-alafasy': 'Mishary Rashid Alafasy',
        'qari-maher': 'Maher Al Muaiqly',
      });
    });

    test('asset folder follows the manifest id convention', () {
      for (final QariProfile profile in QariProfiles.official) {
        expect(profile.assetFolder, profile.id);
        expect(
          RegExp(r'^[a-z0-9][a-z0-9_-]{1,63}$').hasMatch(profile.id),
          isTrue,
        );
      }
    });

    test('database rows contain the columns the qaris table requires', () {
      final Map<String, Object?> row = QariProfiles.alafasy.toDatabaseRow(
        nowIso: '2026-12-01T00:00:00.000Z',
        nowUnix: 1764547200,
      );
      expect(row['id'], 'qari-alafasy');
      expect(row['name'], 'Mishary Rashid Alafasy');
      expect(row['name_ar'], isNotEmpty);
      expect(row['is_active'], 1);
      expect(row['is_deleted'], 0);
      expect(row['created_at'], '2026-12-01T00:00:00.000Z');
      expect(row['created_at_unix'], 1764547200);
      expect(row['updated_at_unix'], 1764547200);
    });

    test('unknown ids fall back without inventing a profile', () {
      expect(QariProfiles.find('qari-001'), isNull);
      expect(QariProfiles.find('  qari-maher  '), QariProfiles.maher);
      expect(
        QariProfiles.displayName('qari-tidak-ada', fallback: 'Qari'),
        'Qari',
      );
      expect(
        QariProfiles.displayName('qari-alafasy'),
        'Mishary Rashid Alafasy',
      );
    });

    test('manifest registers both official qaris with empty files', () {
      final Map<String, dynamic> manifest = jsonDecode(
        File('assets/audio/qari/manifest.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      expect(manifest['format'], QariAudioCatalog.manifestFormat);
      expect(manifest['version'], QariAudioCatalog.manifestVersion);
      final Map<String, dynamic> qaris =
          manifest['qaris'] as Map<String, dynamic>;
      expect(qaris, hasLength(7));
      for (final QariProfile profile in QariProfiles.official) {
        final Map<String, dynamic> entry =
            qaris[profile.id] as Map<String, dynamic>;
        expect(entry['name'], profile.name, reason: profile.id);
        expect(
          entry['files'],
          isEmpty,
          reason:
              'repo tidak boleh mengklaim audio berlisensi yang belum ada '
              '(${profile.id})',
        );
      }
    });

    test('catalog reports honest missing assets for both qari ids', () async {
      final QariAudioCatalog catalog = QariAudioCatalog();
      const QuranVerse sample = QuranVerse(
        id: 'fatihah-1',
        juz: 1,
        surah: 'Al-Fatihah',
        surahNumber: 1,
        ayah: 1,
        arabic: 'بِسْمِ اللَّهِ',
        translation: 'Dengan nama Allah.',
      );
      const QuranVerse full = QuranVerse(
        id: '2:3',
        juz: 1,
        surah: 'Al-Baqarah',
        ayah: 3,
        arabic: 'الَّذِينَ يُؤْمِنُونَ',
        translation: 'Mereka yang beriman.',
      );
      expect(sample.audioKey, '1:1');
      expect(full.audioKey, '2:3');

      for (final QariProfile profile in QariProfiles.official) {
        expect(
          await catalog.find(qariId: profile.id, verseKey: sample.audioKey),
          isNull,
          reason: '${profile.id} belum punya berkas audio',
        );
        expect(
          await catalog.find(qariId: profile.id, verseKey: full.audioKey),
          isNull,
        );
      }
    });
  });
}
