import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/presentation/pages/home_screen.dart';
import 'package:q_flow/presentation/pages/review_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_test_utils.dart';

/// Database yang selalu gagal, untuk menguji pemulihan tampilan Home.
class _BrokenDb implements Database {
  @override
  dynamic noSuchMethod(Invocation invocation) {
    throw StateError('database unavailable');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpHome(WidgetTester tester, Database? db) async {
    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: HomeScreen(db: db),
      ),
      dwell: const Duration(milliseconds: 700),
    );
  }

  testWidgets('empty database shows deterministic guidance, not a spinner', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);

    await pumpHome(tester, db);

    // Hero Model 6 berada di atas lipatan; ringkasan deck ada di bawahnya.
    expect(find.text('Mulai istiqamah hari ini'), findsOneWidget);
    await revealOnHome(tester, find.text('DEK (0)'));
    expect(find.text('DEK (0)'), findsOneWidget);
    expect(find.text('0 jatuh tempo'), findsOneWidget);
    expect(
      find.text('Belum ada dek. Ketuk "Buat Dek Baru" untuk memulai.'),
      findsOneWidget,
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.takeException(), isNull);

    await realAsync(tester, db.close);
  });

  testWidgets('double-tapping a deck opens exactly one ReviewScreen', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      await insertDeck(db, id: 'deck-1', name: 'Deck Ganda', totalCards: 0);
    });

    await pumpHome(tester, db);
    await revealOnHome(tester, find.text('Deck Ganda'));
    expect(find.text('Deck Ganda'), findsOneWidget);
    final Finder card = find
        .ancestor(of: find.text('Deck Ganda'), matching: find.byType(InkWell))
        .first;

    await tester.tap(card);
    await tester.tap(card);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(
      find.byType(ReviewScreen, skipOffstage: false),
      findsOneWidget,
      reason: 'ketukan ganda tidak boleh menumpuk rute Review',
    );

    await realAsync(tester, db.close);
  });

  testWidgets('double-tapping history opens one sheet', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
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

    await pumpHome(tester, db);
    final Finder open = find.byKey(const ValueKey<String>('home-history-open'));
    await revealOnHome(tester, open);
    await tester.ensureVisible(open);
    await tester.pump();

    await tester.tap(open);
    await tester.tap(open);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(
      find.text('Riwayat Belajar', skipOffstage: false),
      findsOneWidget,
      reason: 'sheet riwayat tidak boleh terbuka dua kali',
    );

    await realAsync(tester, db.close);
  });

  testWidgets('extreme deck name and category never overflow', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final Database db = await openTestDbAsync(tester);
    final String longName = 'Deck${'TanpaSpasi' * 8}';
    await realAsync(tester, () async {
      await insertDeck(db, id: 'deck-long', name: longName);
      await db.update(
        'decks',
        <String, Object?>{'category': 'Kategori${'Panjang' * 10}'},
        where: 'id = ?',
        whereArgs: <Object?>['deck-long'],
      );
    });

    await pumpHome(tester, db);

    expect(tester.takeException(), isNull);
    final Text title = tester.widget<Text>(find.text(longName));
    expect(title.maxLines, 1);
    expect(title.overflow, TextOverflow.ellipsis);

    await realAsync(tester, db.close);
  });

  testWidgets('load failure shows recovery guidance and retry stays stable', (
    WidgetTester tester,
  ) async {
    await pumpHome(tester, _BrokenDb());

    expect(find.byKey(const ValueKey<String>('home-error')), findsOneWidget);
    expect(find.textContaining('Data Home belum dapat dimuat'), findsOneWidget);
    expect(find.textContaining('Data lokal tetap aman'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Coba lagi'));
    await settleAsync(tester, dwell: const Duration(milliseconds: 400));

    expect(find.byKey(const ValueKey<String>('home-error')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
