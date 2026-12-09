import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/surah_download_manager.dart';

/// Putaran 88 — indeks unduhan audio surah per Qari dimuat sekali ke memori,
/// unduhan berjalan bertahap dengan progres/batal, dan penghapusan konsisten.
void main() {
  late _FakeStore store;
  late SurahDownloadManager manager;

  setUp(() {
    store = _FakeStore();
    manager = SurahDownloadManager(
      store: store,
      fetch: (Uri uri) async => <int>[1, 2, 3, 4],
    );
  });

  SurahDownloadTask download(List<int> ayahs) => manager.downloadSurah(
    qariId: 'qari-alafasy',
    surahNumber: 1,
    ayahs: ayahs,
    urlFor: (int ayah) => 'https://cdn.example/001_$ayah.mp3',
    totalAyahs: ayahs.length,
  );

  test('indeks kosong dimuat tanpa menyentuh disk berulang kali', () async {
    await manager.loadIndex();
    expect(manager.indexLoaded, isTrue);
    expect(store.scanCalls, 1);
    expect(manager.summaries(), isEmpty);
    expect(manager.localPathFor('qari-alafasy', 1, 1), isNull);

    await manager.loadIndex();
    expect(store.scanCalls, 1);
  });

  test(
    'unduh surah bertahap: progres 0..1, berkas tersimpan per ayat',
    () async {
      await manager.loadIndex();
      final SurahDownloadTask task = download(<int>[1, 2, 3]);
      expect(task.progress.value, 0);

      final bool ok = await task.done;
      expect(ok, isTrue);
      expect(task.progress.value, 1);
      expect(store.files.length, 3);
      expect(manager.downloadedAyahs('qari-alafasy', 1), 3);
      expect(
        manager.isSurahDownloaded('qari-alafasy', 1, totalAyahs: 3),
        isTrue,
      );
      expect(manager.localPathFor('qari-alafasy', 1, 2), contains('1_2.mp3'));
      final List<SurahDownloadSummary> summaries = manager.summaries();
      expect(summaries, hasLength(1));
      expect(summaries.first.qariId, 'qari-alafasy');
      expect(summaries.first.surahNumber, 1);
      expect(summaries.first.ayahCount, 3);
      expect(summaries.first.bytes, 12);
      expect(manager.totalBytes('qari-alafasy'), 12);
    },
  );

  test('batal di tengah unduhan menyimpan ayat yang sudah selesai', () async {
    await manager.loadIndex();
    final Completer<List<int>> hold = Completer<List<int>>();
    manager = SurahDownloadManager(
      store: store,
      fetch: (Uri uri) {
        if (uri.path.endsWith('001_2.mp3')) {
          return hold.future;
        }
        return Future<List<int>>.value(<int>[9, 9]);
      },
    );
    final SurahDownloadTask task = manager.downloadSurah(
      qariId: 'qari-alafasy',
      surahNumber: 1,
      ayahs: <int>[1, 2, 3],
      urlFor: (int ayah) => 'https://cdn.example/001_$ayah.mp3',
      totalAyahs: 3,
    );
    // Ayat 1 selesai, ayat 2 sedang diunduh.
    final DateTime deadline = DateTime.now().add(const Duration(seconds: 2));
    while (manager.downloadedAyahs('qari-alafasy', 1) < 1 &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
    expect(manager.downloadedAyahs('qari-alafasy', 1), 1);

    task.cancel();
    hold.complete(<int>[9, 9]);
    final bool ok = await task.done;
    expect(ok, isFalse);
    expect(task.isCancelled, isTrue);
    expect(manager.downloadedAyahs('qari-alafasy', 1), 1);
  });

  test('gagal jaringan melaporkan error tanpa mengklaim selesai', () async {
    manager = SurahDownloadManager(
      store: store,
      fetch: (Uri uri) async => throw StateError('offline'),
    );
    final SurahDownloadTask task = download(<int>[1, 2]);
    expect(await task.done, isFalse);
    expect(task.error, contains('offline'));
    expect(manager.downloadedAyahs('qari-alafasy', 1), 0);
  });

  test('hapus per surah dan per Qari membersihkan indeks', () async {
    await manager.loadIndex();
    await download(<int>[1, 2]).done;
    expect(manager.summaries(), hasLength(1));

    await manager.deleteSurah('qari-alafasy', 1);
    expect(store.files, isEmpty);
    expect(manager.summaries(), isEmpty);
    expect(manager.localPathFor('qari-alafasy', 1, 1), isNull);

    await download(<int>[1]).done;
    await manager.deleteQari('qari-alafasy');
    expect(store.files, isEmpty);
    expect(manager.totalBytes('qari-alafasy'), 0);
  });

  test('indeks memuat berkas lama dari scan saat startup', () async {
    store.files['qari-maher|2|1'] = const DownloadedAyahFile(
      qariId: 'qari-maher',
      surahNumber: 2,
      ayah: 1,
      bytes: 2048,
      path: '/docs/qari_audio/qari-maher/2_1.mp3',
    );
    await manager.loadIndex();
    expect(manager.downloadedAyahs('qari-maher', 2), 1);
    expect(manager.localPathFor('qari-maher', 2, 1), isNotNull);
    final SurahDownloadSummary summary = manager.summaries().single;
    expect(summary.qariId, 'qari-maher');
    expect(summary.bytes, 2048);
    expect(manager.isSurahDownloaded('qari-maher', 2, totalAyahs: 2), isFalse);
    expect(manager.isSurahDownloaded('qari-maher', 2, totalAyahs: 1), isTrue);
  });

  test('Web/tanpa filesystem: unduhan ditolak dengan aman', () async {
    final _FakeStore offlineStore = _FakeStore()..supported = false;
    final SurahDownloadManager webManager = SurahDownloadManager(
      store: offlineStore,
      fetch: (Uri uri) async => <int>[1],
    );
    expect(webManager.isSupported, isFalse);
    final SurahDownloadTask task = webManager.downloadSurah(
      qariId: 'qari-alafasy',
      surahNumber: 1,
      ayahs: <int>[1],
      urlFor: (int ayah) => 'https://cdn.example/1_$ayah.mp3',
      totalAyahs: 1,
    );
    expect(await task.done, isFalse);
    expect(task.error, 'unsupported');
    expect(offlineStore.files, isEmpty);
  });

  test('scan yang gagal ditandai indexFailed tanpa melempar', () async {
    final SurahDownloadManager failing = SurahDownloadManager(
      store: _ThrowingStore(),
      fetch: (Uri uri) async => <int>[1],
    );
    await failing.loadIndex();
    expect(failing.indexLoaded, isTrue);
    expect(failing.indexFailed, isTrue);
    expect(failing.summaries(), isEmpty);
  });
}

class _FakeStore implements SurahDownloadStore {
  final Map<String, DownloadedAyahFile> files = <String, DownloadedAyahFile>{};
  int scanCalls = 0;

  @override
  bool supported = true;

  @override
  Future<List<DownloadedAyahFile>> scan() async {
    scanCalls++;
    return files.values.toList(growable: false);
  }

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

class _ThrowingStore implements SurahDownloadStore {
  @override
  bool get supported => true;

  @override
  Future<List<DownloadedAyahFile>> scan() async =>
      throw StateError('permission denied');

  @override
  Future<DownloadedAyahFile> saveAyah({
    required String qariId,
    required int surahNumber,
    required int ayah,
    required List<int> bytes,
    required String extension,
  }) async => throw UnimplementedError();

  @override
  Future<void> deleteSurah(String qariId, int surahNumber) async {}

  @override
  Future<void> deleteQari(String qariId) async {}
}
