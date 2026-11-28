import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpStudy(
    WidgetTester tester,
    Database db, {
    ValueNotifier<int>? restore,
  }) async {
    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: StudyScreen(db: db, restoreListenable: restore),
        ),
      ),
      dwell: const Duration(milliseconds: 900),
    );
  }

  testWidgets('a malformed deck timestamp does not break the hub', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      await StudyRepositoryImpl(db).ensureSchema();
      await db.insert('study_decks', <String, Object?>{
        'id': 'deck-rusak',
        'user_id': 'default-user',
        'name': 'Murojaah 1:1',
        'verse_id': '1:1',
        'created_at': 'bukan-tanggal',
        'created_at_unix': 1764300123,
      });
    });

    await pumpStudy(tester, db);

    expect(find.byKey(const ValueKey<String>('study-hub')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('study-error')), findsNothing);
    expect(tester.takeException(), isNull);

    final List<StudyDeckEntry> decks = await realAsync(
      tester,
      () => StudyRepositoryImpl(db).getDecks(),
    );
    expect(decks, hasLength(1));
    expect(
      decks.single.createdAt,
      DateTime.fromMillisecondsSinceEpoch(1764300123 * 1000),
    );

    await realAsync(tester, db.close);
  });

  testWidgets('extreme session title renders without overflow', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final Database db = await openTestDbAsync(tester);
    final String longTitle = '${'لَآ إِلَٰهَ ' * 70}akhir';
    await realAsync(tester, () async {
      final StudyRepositoryImpl repo = StudyRepositoryImpl(db);
      await repo.ensureSchema();
      await repo.recordSession(
        kind: 'quran',
        contentKey: '2:255',
        title: longTitle,
        score: 3,
        surah: 'Al-Baqarah',
        ayah: 255,
      );
    });

    await pumpStudy(tester, db);

    expect(find.byKey(const ValueKey<String>('study-hub')), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('study-resume-2:255')),
      findsOneWidget,
    );
    expect(find.text('1 hari aktif · 1 sesi'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await realAsync(tester, db.close);
  });

  testWidgets('rapid restore notifications settle on the latest data', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final Database db = await openTestDbAsync(tester);
    final ValueNotifier<int> restore = ValueNotifier<int>(0);
    addTearDown(restore.dispose);

    await pumpStudy(tester, db, restore: restore);

    await realAsync(tester, () async {
      final StudyRepositoryImpl repo = StudyRepositoryImpl(db);
      await repo.ensureSchema();
      await repo.recordSession(
        kind: 'quran',
        contentKey: '1:1',
        title: 'Al-Fatihah : 1',
        score: 3,
      );
    });

    // 12 pemberitahuan restore beruntun tanpa menunggu satu pun selesai.
    for (int i = 0; i < 12; i++) {
      restore.value = i + 1;
    }
    await settleAsync(tester, dwell: const Duration(milliseconds: 1200));

    expect(find.byKey(const ValueKey<String>('study-hub')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('study-loading')), findsNothing);
    expect(find.text('1 hari aktif · 1 sesi'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await realAsync(tester, db.close);
  });
}
