import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';

void main() {
  Future<void> pumpStudy(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: QFlowTheme.light,
        home: const Scaffold(body: StudyScreen(db: null)),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> backToHub(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
  }

  testWidgets('Study hub exposes four real flows, not a placeholder', (
    WidgetTester tester,
  ) async {
    await pumpStudy(tester);

    expect(find.text('Mau latihan apa sekarang?'), findsOneWidget);
    expect(find.text('Deck Quran'), findsOneWidget);
    expect(find.text('Vocabulary'), findsOneWidget);
    expect(find.text('Tajwid'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('General · Pencarian'), 200);
    expect(find.text('General · Pencarian'), findsOneWidget);
    expect(find.textContaining('coming soon'), findsNothing);
    expect(find.textContaining('TD-QF-021'), findsNothing);
  });

  testWidgets('Quran setup starts a session with three-level scoring', (
    WidgetTester tester,
  ) async {
    await pumpStudy(tester);
    await tester.tap(find.text('Deck Quran'));
    await tester.pumpAndSettle();

    expect(find.text('Setup & Sesi Hafalan'), findsOneWidget);
    expect(find.text('Nama Deck Hafalan'), findsOneWidget);
    expect(find.text('Rentang Ayat'), findsOneWidget);
    expect(find.text('Dari'), findsOneWidget);
    expect(find.text('Sampai'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Mulai Sesi Hafalan'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Mulai Sesi Hafalan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mulai Sesi Hafalan'));
    await tester.pumpAndSettle();

    expect(find.text('Al-Fatihah : 1'), findsOneWidget);
    expect(find.text('Masih Tidak Ingat'), findsOneWidget);
    expect(find.text('Cukup Ingat'), findsOneWidget);
    expect(find.text('Sangat Ingat'), findsOneWidget);
    expect(find.text('Warna Tajwid: ON'), findsOneWidget);

    await tester.tap(find.text('Warna Tajwid: ON'));
    await tester.pumpAndSettle();
    expect(find.text('Warna Tajwid: OFF'), findsOneWidget);
    await tester.tap(find.text('Warna Tajwid: OFF'));
    await tester.pumpAndSettle();
    expect(find.text('Warna Tajwid: ON'), findsOneWidget);

    await tester.tap(find.text('Sangat Ingat'));
    await tester.pumpAndSettle();
    expect(find.text('Al-Fatihah : 2'), findsOneWidget);

    await backToHub(tester);
    expect(find.text('Mau latihan apa sekarang?'), findsOneWidget);
  });

  testWidgets('Vocabulary filters live per letter and paginates', (
    WidgetTester tester,
  ) async {
    await pumpStudy(tester);
    await tester.tap(find.text('Vocabulary'));
    await tester.pumpAndSettle();

    expect(find.text('Kosakata Bahasa Arab'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'keluarga');
    await tester.pumpAndSettle();

    expect(find.text('Keluarga'), findsWidgets);
    await tester.scrollUntilVisible(
      find.textContaining('Hal 1 / 1 · 1 kata'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Hal 1 / 1 · 1 kata'), findsOneWidget);
    expect(find.text('Ayah'), findsNothing);
  });

  testWidgets('Vocabulary category and page controls stay consistent', (
    WidgetTester tester,
  ) async {
    await pumpStudy(tester);
    await tester.tap(find.text('Vocabulary'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Berikutnya'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Hal 1 / 50 · 200 kata'), findsOneWidget);
    await tester.ensureVisible(find.text('Berikutnya'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Berikutnya'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Hal 2 / 50'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Keluarga'),
      -250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Keluarga'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keluarga'));
    await tester.pumpAndSettle();
    expect(find.text('Ayah'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Berikutnya'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Hal 1 / 5 · 17 kata'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Berikutnya'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Berikutnya'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Berikutnya'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Hal 2 / 5'), findsOneWidget);
    expect(find.text('Keluarga'), findsWidgets);
  });

  testWidgets('General search opens an ayah and offers murojaah action', (
    WidgetTester tester,
  ) async {
    await pumpStudy(tester);
    await tester.scrollUntilVisible(find.text('General · Pencarian'), 200);
    await tester.tap(find.text('General · Pencarian'));
    await tester.pumpAndSettle();

    expect(find.text('Buka Ayat →'), findsWidgets);

    await tester.tap(find.text('Buka Ayat →').first);
    await tester.pumpAndSettle();

    expect(find.text('Baca & jadikan murojaah'), findsOneWidget);
    expect(find.text('Jadikan Bahan Latihan Quran'), findsOneWidget);
  });

  testWidgets('Tajwid test mode hides colors and restores the explanation', (
    WidgetTester tester,
  ) async {
    await pumpStudy(tester);
    await tester.scrollUntilVisible(find.text('Tajwid'), 150);
    await tester.tap(find.text('Tajwid'));
    await tester.pumpAndSettle();

    expect(find.text('Pilih Juz'), findsOneWidget);
    expect(find.text('Pilih Surah'), findsOneWidget);
    expect(find.text('Jalur A · Ayat'), findsOneWidget);
    expect(find.text('Jalur B · Hukum'), findsOneWidget);

    await tester.tap(find.text('Jalur B · Hukum'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih Hukum Tajwid'), findsOneWidget);
    expect(find.text('Pilih Ayat Terkait'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Mode Tes Tajwid'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Mode Tes Tajwid'), findsOneWidget);
    expect(find.text('MODE TES'), findsNothing);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(find.text('MODE TES'), findsOneWidget);
    expect(find.textContaining('Warna dan penjelasan hukum'), findsOneWidget);
  });
}
