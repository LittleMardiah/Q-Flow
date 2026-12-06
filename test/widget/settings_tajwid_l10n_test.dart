import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/presentation/l10n/qflow_l10n.dart';
import 'package:q_flow/presentation/pages/settings_screen.dart';
import 'package:sqflite/sqflite.dart';

import 'db_test_utils.dart';

/// Widget test Putaran 83 — aturan & warna Tajwid di Setelan wajib mengikuti
/// bahasa aktif (`id`, `en`, `ar`), tanpa sisa teks Indonesia pada mode `ar`.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpSettings(WidgetTester tester, String languageCode) async {
    tester.view.physicalSize = const Size(1000, 9000);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final Database db = await openTestDbAsync(tester);
    addTearDown(db.close);
    await pumpRealAsync(
      tester,
      MaterialApp(
        home: QFlowL10nScope(
          languageCode: languageCode,
          child: SettingsScreen(db: db),
        ),
      ),
      dwell: const Duration(milliseconds: 800),
    );
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  testWidgets(
    'mode ar menampilkan nama hukum, warna, dan tips berbahasa Arab',
    (WidgetTester tester) async {
      await pumpSettings(tester, 'ar');

      expect(
        find.textContaining('إعدادات أحكام التجويد العشرة'),
        findsOneWidget,
      );
      expect(find.textContaining('إخفاء حقيقي (أحمر)'), findsOneWidget);
      expect(find.textContaining('قلقلة (أخضر)'), findsOneWidget);
      expect(find.textContaining('إقلاب (أزرق فاتح)'), findsOneWidget);
      expect(find.textContaining('إظهار حلقي (فيروزي)'), findsOneWidget);
      expect(find.textContaining('إدغام ميمي (نيلي)'), findsOneWidget);
      expect(
        find.textContaining('النون الساكنة أو التنوين تُقرأ'),
        findsWidgets,
      );

      // Tidak boleh ada sisa nama warna / label Indonesia pada semua sakelar.
      for (final String indonesian in <String>[
        'Merah',
        'Hijau',
        'Biru Muda',
        'Emas Hangat',
        'Tosca',
        'Magenta',
        'Indigo',
        'Abu Biru',
        'Zaitun Emas',
        'Nun sukun',
        'Huruf ق ط ب ج د',
      ]) {
        expect(
          find.textContaining(indonesian),
          findsNothing,
          reason: 'Teks Indonesia "$indonesian" bocor di mode ar',
        );
      }
    },
  );

  testWidgets('mode en memakai nama warna Inggris, bukan Indonesia', (
    WidgetTester tester,
  ) async {
    await pumpSettings(tester, 'en');

    expect(find.textContaining('10 Tajwid Laws Settings'), findsOneWidget);
    expect(find.textContaining('Ikhfa Haqiqi (Red)'), findsOneWidget);
    expect(find.textContaining('Qalqalah (Green)'), findsOneWidget);
    expect(find.textContaining('Iqlab (Light Blue)'), findsOneWidget);
    expect(find.textContaining('Izhar Halqi (Teal)'), findsOneWidget);
    expect(find.textContaining('Merah'), findsNothing);
    expect(find.textContaining('Hijau'), findsNothing);
    expect(find.textContaining('Biru Muda'), findsNothing);
  });

  testWidgets('mode id tetap menampilkan label Indonesia seperti sebelumnya', (
    WidgetTester tester,
  ) async {
    await pumpSettings(tester, 'id');

    expect(find.textContaining('Ikhfa Haqiqi (Merah)'), findsOneWidget);
    expect(find.textContaining('Qalqalah (Hijau)'), findsOneWidget);
    expect(
      find.textContaining('Nun sukun/tanwin dibaca samar'),
      findsOneWidget,
    );
  });
}
