import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/surah_download_manager.dart';
import 'package:q_flow/data/repositories/settings_repository_impl.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/l10n/qflow_l10n.dart';
import 'package:q_flow/presentation/pages/settings_screen.dart';
import 'package:sqflite/sqflite.dart';

import 'db_test_utils.dart';

/// Putaran 88 — Setelan: sakelar penyembunyian kontrol Mushaf (persisten &
/// terlokalisasi) serta daftar/hapus unduhan audio per Qari.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> settleUi(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 350)),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<Database?> pumpSettings(
    WidgetTester tester, {
    Database? db,
    SurahDownloadManager? downloads,
    String language = 'id',
  }) async {
    tester.view.physicalSize = const Size(430, 950);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    if (db != null) {
      addTearDown(db.close);
    }
    await tester.pumpWidget(
      MaterialApp(
        home: QFlowL10nScope(
          languageCode: language,
          child: SettingsScreen(db: db, downloadManager: downloads),
        ),
      ),
    );
    if (db != null) {
      await settleUi(tester);
    } else {
      await tester.pump(const Duration(milliseconds: 300));
    }
    return db;
  }

  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    // Setelah menyimpan preferensi, FutureBuilder sempat menampilkan spinner
    // satu frame; tunggu daftar kembali terpasang sebelum menggulir.
    for (int i = 0; i < 10 && find.byType(Scrollable).evaluate().isEmpty; i++) {
      await settleUi(tester);
    }
    await tester.scrollUntilVisible(
      finder,
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(finder);
    await tester.pump();
  }

  testWidgets('tiga sakelar tampil terlokalisasi id/en/ar dan tersimpan', (
    WidgetTester tester,
  ) async {
    // String tiga bahasa berbeda dan tidak kosong.
    for (final QFlowL10n l10n in <QFlowL10n>[
      const QFlowL10n('id'),
      const QFlowL10n('en'),
      const QFlowL10n('ar'),
    ]) {
      expect(l10n.hideArabicFontControlsTitle, isNotEmpty);
      expect(l10n.hideSecondaryShortcutsTitle, isNotEmpty);
      expect(l10n.calmMushafTitle, isNotEmpty);
    }
    expect(
      <String>{
        const QFlowL10n('id').calmMushafTitle,
        const QFlowL10n('en').calmMushafTitle,
        const QFlowL10n('ar').calmMushafTitle,
      }.length,
      3,
    );

    final Database db = await openTestDbAsync(tester);
    await pumpSettings(tester, db: db);
    const ValueKey<String> fontKey = ValueKey<String>(
      'settings-hide-font-controls',
    );
    const ValueKey<String> secondaryKey = ValueKey<String>(
      'settings-hide-secondary-shortcuts',
    );
    const ValueKey<String> calmKey = ValueKey<String>('settings-calm-mushaf');

    await scrollTo(tester, find.byKey(fontKey));
    expect(tester.widget<SwitchListTile>(find.byKey(fontKey)).value, isFalse);

    await tester.tap(find.byKey(fontKey));
    await settleUi(tester);
    await scrollTo(tester, find.byKey(secondaryKey));
    await tester.tap(find.byKey(secondaryKey));
    await settleUi(tester);
    await scrollTo(tester, find.byKey(calmKey));
    await tester.tap(find.byKey(calmKey));
    await settleUi(tester);

    final SettingsModel saved = await realAsync<SettingsModel>(
      tester,
      () =>
          SettingsRepositoryImpl(db)
              .getSettings(SettingsRepositoryImpl.defaultUserId),
    );
    expect(saved.hideArabicFontControls, isTrue);
    expect(saved.hideSecondaryShortcuts, isTrue);
    expect(saved.calmMushafMode, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('label Setelan mengikuti bahasa en dan ar', (
    WidgetTester tester,
  ) async {
    await pumpSettings(tester, language: 'en');
    await scrollTo(
      tester,
      find.byKey(const ValueKey<String>('settings-calm-mushaf')),
    );
    expect(find.text('Calm Mushaf Mode'), findsOneWidget);

    await pumpSettings(tester, language: 'ar');
    await scrollTo(
      tester,
      find.byKey(const ValueKey<String>('settings-calm-mushaf')),
    );
    expect(find.text('وضع المصحف الهادئ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('daftar unduhan per Qari, ukuran, hapus surah & hapus semua', (
    WidgetTester tester,
  ) async {
    final _FakeStore store = _FakeStore();
    final SurahDownloadManager manager = SurahDownloadManager(
      store: store,
      fetch: (Uri uri) async => <int>[1, 2, 3, 4],
    );
    addTearDown(manager.dispose);
    await manager.loadIndex();
    await manager
        .downloadSurah(
          qariId: 'qari-alafasy',
          surahNumber: 1,
          ayahs: <int>[1, 2, 3],
          urlFor: (int ayah) => 'https://cdn.example/001_$ayah.mp3',
          totalAyahs: 3,
        )
        .done;
    await manager
        .downloadSurah(
          qariId: 'qari-maher',
          surahNumber: 112,
          ayahs: <int>[1, 2],
          urlFor: (int ayah) => 'https://cdn.example/112_$ayah.mp3',
          totalAyahs: 2,
        )
        .done;

    await pumpSettings(tester, downloads: manager);
    final Finder alafasy = find.byKey(
      const ValueKey<String>('settings-download-surah-qari-alafasy-1'),
    );
    await scrollTo(tester, alafasy);
    expect(alafasy, findsOneWidget);
    expect(find.text('QS. 1'), findsOneWidget);
    expect(find.textContaining('3 ayat'), findsOneWidget);
    expect(find.text('Mishary Rashid Alafasy'), findsOneWidget);

    // Hapus satu surah.
    await tester.tap(
      find.byKey(
        const ValueKey<String>('settings-download-delete-qari-alafasy-1'),
      ),
    );
    await settleUi(tester);
    expect(alafasy, findsNothing);
    expect(store.files.length, 2);

    // Hapus semua untuk Qari Maher.
    final Finder deleteAll = find.byKey(
      const ValueKey<String>('settings-download-delete-all-qari-maher'),
    );
    await scrollTo(tester, deleteAll);
    await tester.tap(deleteAll);
    await settleUi(tester);
    await tester.tap(
      find.byKey(
        const ValueKey<String>('settings-download-delete-all-confirm'),
      ),
    );
    await settleUi(tester);

    expect(store.files, isEmpty);
    expect(
      find.byKey(const ValueKey<String>('settings-downloads-empty')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}

class _FakeStore implements SurahDownloadStore {
  final Map<String, DownloadedAyahFile> files = <String, DownloadedAyahFile>{};

  @override
  bool get supported => true;

  @override
  Future<List<DownloadedAyahFile>> scan() async =>
      files.values.toList(growable: false);

  @override
  Future<DownloadedAyahFile> saveAyah({
    required String qariId,
    required int surahNumber,
    required int ayah,
    required List<int> bytes,
    required String extension,
  }) async {
    final DownloadedAyahFile file = DownloadedAyahFile(
      qariId: qariId,
      surahNumber: surahNumber,
      ayah: ayah,
      bytes: bytes.length,
      path: '/fake/$qariId/${surahNumber}_$ayah$extension',
    );
    files['$qariId|$surahNumber|$ayah'] = file;
    return file;
  }

  @override
  Future<void> deleteSurah(String qariId, int surahNumber) async {
    files.removeWhere(
      (String key, DownloadedAyahFile file) =>
          file.qariId == qariId && file.surahNumber == surahNumber,
    );
  }

  @override
  Future<void> deleteQari(String qariId) async {
    files.removeWhere(
      (String key, DownloadedAyahFile file) => file.qariId == qariId,
    );
  }
}
