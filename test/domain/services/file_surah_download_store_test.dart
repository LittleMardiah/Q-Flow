import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/surah_download_manager.dart';
import 'package:path/path.dart' as p;

/// Putaran 88 — penyimpanan berkas nyata (mobile/desktop): nama berkas
/// `<qari>/<surah>_<ayah>.mp3` dipindai saat startup dan dapat dihapus.
void main() {
  late Directory temp;
  late FileSurahDownloadStore store;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('qflow_qari_');
    store = FileSurahDownloadStore(rootProvider: () async => temp);
  });

  tearDown(() async {
    if (temp.existsSync()) {
      await temp.delete(recursive: true);
    }
  });

  test('menyimpan ayat dan memindainya kembali setelah restart', () async {
    await store.saveAyah(
      qariId: 'qari-alafasy',
      surahNumber: 1,
      ayah: 1,
      bytes: <int>[1, 2, 3],
      extension: '.mp3',
    );
    await store.saveAyah(
      qariId: 'qari-maher',
      surahNumber: 112,
      ayah: 2,
      bytes: <int>[4, 5],
      extension: 'aac',
    );
    expect(
      File(p.join(temp.path, 'qari-alafasy', '1_1.mp3')).existsSync(),
      isTrue,
    );

    final List<DownloadedAyahFile> files = await store.scan();
    expect(files, hasLength(2));
    final DownloadedAyahFile first = files.firstWhere(
      (DownloadedAyahFile f) => f.qariId == 'qari-alafasy',
    );
    expect(first.surahNumber, 1);
    expect(first.ayah, 1);
    expect(first.bytes, 3);
    expect(first.path, contains('1_1.mp3'));
    expect(
      files.firstWhere((DownloadedAyahFile f) => f.qariId == 'qari-maher').ayah,
      2,
    );
  });

  test('berkas dengan ekstensi tak didukung diabaikan', () async {
    final Directory dir = Directory(p.join(temp.path, 'qari-alafasy'))
      ..createSync(recursive: true);
    File(p.join(dir.path, '1_1.txt')).writeAsStringSync('x');
    File(p.join(dir.path, 'catatan.mp3')).writeAsStringSync('x');
    expect(await store.scan(), isEmpty);
  });

  test('hapus surah hanya menghapus berkas surah itu', () async {
    for (final int surah in <int>[1, 2]) {
      for (final int ayah in <int>[1, 2]) {
        await store.saveAyah(
          qariId: 'qari-alafasy',
          surahNumber: surah,
          ayah: ayah,
          bytes: <int>[1],
          extension: '.mp3',
        );
      }
    }
    await store.deleteSurah('qari-alafasy', 1);
    final List<DownloadedAyahFile> files = await store.scan();
    expect(files, hasLength(2));
    expect(files.every((DownloadedAyahFile f) => f.surahNumber == 2), isTrue);

    await store.deleteQari('qari-alafasy');
    expect(await store.scan(), isEmpty);
    expect(Directory(p.join(temp.path, 'qari-alafasy')).existsSync(), isFalse);
  });
}
