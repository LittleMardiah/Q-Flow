import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_audio_service.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/tajwid_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_test_utils.dart';

/// Deck Tajwid harus tetap bisa dipakai walau korpus gagal dimuat, dan
/// deep-link ke ID ayat di luar korpus tidak boleh melempar exception.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late QariAudioService audio;

  setUp(() async {
    db = await openTestDatabase();
    audio = QariAudioService();
  });

  tearDown(() async {
    audio.dispose();
    if (db.isOpen) {
      await db.close();
    }
  });

  Future<void> pumpTajwid(
    WidgetTester tester,
    QuranCorpusRepository corpus, {
    String? initialVerseId,
    Size size = const Size(400, 1400),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: TajwidStudyFlow(
            db: db,
            settings: const SettingsModel(),
            corpus: corpus,
            audioService: audio,
            onBack: () {},
            initialVerseId: initialVerseId,
          ),
        ),
      ),
      dwell: const Duration(milliseconds: 600),
    );
  }

  testWidgets(
    'korpus gagal dimuat tetap menampilkan bahan sampel pada layar sempit',
    (WidgetTester tester) async {
      // Koneksi ditutup sebelum repository dipakai: inisialisasi korpus gagal
      // dan layar harus jatuh ke korpus sampel tanpa error/overflow.
      final QuranCorpusRepository broken = QuranCorpusRepository(db: db);
      await realAsync(tester, () async {
        await db.close();
        await broken.initialize();
      });

      expect(broken.hasFullCorpus, isFalse);
      expect(broken.error, isNotNull);
      expect(await realAsync(tester, broken.totalVerses), greaterThan(0));
      expect(await realAsync(tester, () => broken.surahsForJuz(0)), isEmpty);
      expect(
        await realAsync(tester, () => broken.verseById('999:999')),
        isNull,
      );

      await pumpTajwid(
        tester,
        broken,
        initialVerseId: '999:999',
        size: const Size(320, 900),
      );

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey<String>('tajwid-selection-notice')),
        findsOneWidget,
      );
      expect(find.textContaining('999:999'), findsWidgets);
      expect(
        find.byKey(const ValueKey<String>('tajwid-active-reference')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'deep-link ke ayat di luar korpus penuh menjelaskan fallback-nya',
    (WidgetTester tester) async {
      final QuranCorpusRepository corpus = QuranCorpusRepository(db: db);
      await realAsync(tester, corpus.initialize);
      expect(corpus.hasFullCorpus, isTrue);

      await pumpTajwid(tester, corpus, initialVerseId: '999:999');

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey<String>('tajwid-selection-notice')),
        findsOneWidget,
      );
      expect(
        find.textContaining('999:999 belum memiliki anotasi tajwid'),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('tajwid-active-reference')),
        findsOneWidget,
      );
    },
  );
}
