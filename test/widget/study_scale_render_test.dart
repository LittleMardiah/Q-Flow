import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import 'db_test_utils.dart';

/// Render hub dengan histori penuh: query dibatasi 500 sesi dan daftar "perlu
/// diulang" hanya menampilkan tiga item, bukan seluruh ratusan item lemah.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Study hub renders a bounded weak list with 500 sessions', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      await StudyRepositoryImpl(db).ensureSchema();
      final Batch batch = db.batch();
      final DateTime now = DateTime.now();
      for (int i = 0; i < 500; i++) {
        final DateTime created = now.subtract(Duration(minutes: i));
        batch.insert('study_sessions', <String, Object?>{
          'id': 'render-$i',
          'user_id': 'default-user',
          'kind': 'vocabulary',
          'content_key': 'word-${i % 200}',
          'title': 'Kata ${i % 200}',
          'score': 1,
          'juz': null,
          'surah': null,
          'ayah': null,
          'created_at': created.toIso8601String(),
          'created_at_unix': created.millisecondsSinceEpoch ~/ 1000,
        });
      }
      await batch.commit(noResult: true);
    });

    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(body: StudyScreen(db: db)),
      ),
      dwell: const Duration(milliseconds: 900),
    );

    expect(find.text('Mau latihan apa sekarang?'), findsOneWidget);
    expect(find.textContaining('500 sesi'), findsOneWidget);
    expect(find.textContaining('500 bahan perlu diulang'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('PERLU DIULANG'),
      280,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('PERLU DIULANG'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Kata 2'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Evaluasi terakhir: Masih Tidak Ingat'), findsNWidgets(3));

    await realAsync(tester, db.close);
  });
}
