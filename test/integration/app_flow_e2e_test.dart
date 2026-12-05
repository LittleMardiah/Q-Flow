import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/main_scaffold.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E UI lintas tab: MainScaffold + SQLite ffi nyata.
///
/// Fokus test ini adalah integrasi antar-halaman yang tidak dicakup test unit:
/// progres Study harus terlihat di Home dan Stats, deck hasil General Search
/// harus benar-benar terbuka di Deck Quran, dan preferensi tampilan harus
/// langsung dipakai oleh sesi hafalan.
void main() {
  Future<Database> pumpApp(WidgetTester tester) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () => QuranCorpusRepository(db: db).initialize());
    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: MainScaffold(db: db),
      ),
      dwell: const Duration(milliseconds: 900),
    );
    await _wait(tester, 500);
    return db;
  }

  /// Model 6: kapsul bawah hanya 5 tab; Stats & Settings dibuka dari header.
  Finder navItem(String label) {
    if (label == 'Stats') {
      return find.byKey(const ValueKey<String>('main-stats-shortcut'));
    }
    if (label == 'Settings') {
      return find.byKey(const ValueKey<String>('main-settings-shortcut'));
    }
    final String mapped = label == 'Study' ? 'Latihan' : label;
    return find.descendant(
      of: find.byKey(const ValueKey<String>('main-nav-capsule')),
      matching: find.text(mapped),
    );
  }

  Future<void> openStudy(WidgetTester tester) async {
    await switchTabAsync(tester, navItem('Study'));
    await _wait(tester, 500);
  }

  Future<void> openQuranFlow(WidgetTester tester) async {
    await tester.tap(find.text('Deck Quran'));
    await _waitFor(tester, find.text('Mulai Sesi Hafalan'));
    expect(find.text('Setup & Sesi Hafalan'), findsOneWidget);
  }

  Future<void> startQuranSession(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Mulai Sesi Hafalan'));
    await _wait(tester, 250);
    await tester.tap(find.text('Mulai Sesi Hafalan'));
    await _waitFor(tester, find.text('Al-Fatihah : 1'));
  }

  testWidgets('Quran study updates Home, Stats, and recent history', (
    WidgetTester tester,
  ) async {
    final Database db = await pumpApp(tester);

    await openStudy(tester);
    expect(find.text('Mau latihan apa sekarang?'), findsOneWidget);

    await openQuranFlow(tester);

    await startQuranSession(tester);
    expect(find.text('Al-Fatihah : 1'), findsOneWidget);
    expect(find.text('Warna Tajwid: ON'), findsOneWidget);

    // Skor 3 harus tersimpan dan langsung memajukan sesi. Sesi mulai dari
    // atas, jadi skor perlu digulir ke bawah lebih dulu.
    await tester.drag(find.byType(ListView).last, const Offset(0, -700));
    await _wait(tester, 350);
    await tester.tap(find.text('Sangat Ingat'));
    await _wait(tester, 700);
    expect(find.text('Al-Fatihah : 2'), findsOneWidget);

    final int sessions = await realAsync(tester, () async {
      return Sqflite.firstIntValue(
        await db.rawQuery('SELECT COUNT(*) FROM study_sessions'),
      )!;
    });
    expect(sessions, 1);

    // Status hafalan tersimpan lokal dan dapat dipakai fitur murojaah.
    final int memoryRows = await realAsync(tester, () async {
      return Sqflite.firstIntValue(
        await db.rawQuery('SELECT COUNT(*) FROM quran_memorization'),
      )!;
    });
    expect(memoryRows, 1);

    // Mode Hafalan menyembunyikan ayat dan bisa diintip lewat ketukan.
    await tester.drag(find.byType(ListView).last, const Offset(0, 1200));
    await _wait(tester, 350);
    await tester.tap(find.text('Mode Hafalan: OFF'));
    await _wait(tester, 250);
    expect(find.text('Mode Hafalan: ON'), findsOneWidget);
    expect(find.textContaining('Ayat disembunyikan'), findsOneWidget);
    await tester.tap(find.textContaining('Ayat disembunyikan'));
    await _wait(tester, 250);
    expect(find.textContaining('Ayat disembunyikan'), findsNothing);
    expect(find.text('Al-Fatihah : 2'), findsOneWidget);

    // Kembali ke hub, lalu cek Home dan Stats memakai data yang sama.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 1200));
    await _wait(tester, 250);
    await tester.ensureVisible(find.byTooltip('Kembali'));
    await _wait(tester, 250);
    await tester.tap(find.byTooltip('Kembali'));
    await _wait(tester, 700);
    expect(find.text('Mau latihan apa sekarang?'), findsOneWidget);

    await switchTabAsync(tester, navItem('Home'));
    await _wait(tester, 700);
    // Hero Model 6 memuat jumlah sesi; periksa sebelum menggulir ke riwayat.
    expect(find.textContaining('1 sesi'), findsWidgets);
    await tester.scrollUntilVisible(find.text('RIWAYAT TERAKHIR'), 220);
    expect(find.text('Al-Fatihah : 1'), findsOneWidget);

    await switchTabAsync(tester, navItem('Stats'));
    await _wait(tester, 700);
    await tester.tap(find.widgetWithText(Tab, 'Belajar'));
    await _wait(tester, 1000);
    await _waitFor(tester, find.text('Retensi Sesi Belajar'));

    expect(find.text('Retensi Sesi Belajar'), findsOneWidget);
    expect(find.textContaining('1 sesi · 1 hari aktif'), findsOneWidget);
    expect(find.text('3 · Sangat Ingat'), findsOneWidget);
    expect(find.text('1 · 100%'), findsOneWidget);

    await realAsync(tester, db.close);
  });

  testWidgets('General Search deck can be opened from its snackbar action', (
    WidgetTester tester,
  ) async {
    final Database db = await pumpApp(tester);

    await openStudy(tester);
    await tester.scrollUntilVisible(find.text('General · Pencarian'), 220);
    await tester.ensureVisible(find.text('General · Pencarian'));
    await _wait(tester, 250);
    await tester.tap(find.text('General · Pencarian'));
    await _waitFor(tester, find.text('GENERAL · PENCARIAN'));
    await _waitFor(tester, find.text('Buka Ayat →'));
    expect(find.text('Buka Ayat →'), findsWidgets);
    await tester.ensureVisible(find.text('Buka Ayat →').first);
    await _wait(tester, 250);

    await tester.tap(find.text('Buka Ayat →').first);
    await _wait(tester, 500);
    expect(find.text('Baca & jadikan murojaah'), findsOneWidget);

    await tester.tap(find.text('Jadikan Bahan Latihan Quran'));
    await _wait(tester, 900);
    expect(find.textContaining('ditambahkan ke Deck Quran'), findsOneWidget);

    // Teks aksi SnackBar berada di overlay ScaffoldMessenger; panggil callback
    // aksinya langsung agar test tidak bergantung pada hit-test snackbar.
    final SnackBarAction openDeck = tester.widget<SnackBarAction>(
      find.byType(SnackBarAction),
    );
    openDeck.onPressed();
    await _waitFor(tester, find.text('Setup & Sesi Hafalan'));

    // Aksi snackbar harus berpindah ke setup Deck Quran dan memuat deck baru.
    expect(find.text('Setup & Sesi Hafalan'), findsOneWidget);
    await _wait(tester, 700);
    await tester.drag(find.byType(ListView).last, const Offset(0, -1200));
    await _wait(tester, 350);
    expect(find.text('DECK MUROJAAH DARI PENCARIAN'), findsOneWidget);

    final String deckName = await realAsync(tester, () async {
      final List<Map<String, Object?>> rows = await db.query(
        'study_decks',
        columns: const <String>['name'],
        limit: 1,
      );
      return rows.single['name'] as String;
    });
    expect(find.text(deckName), findsOneWidget);

    await tester.ensureVisible(find.text(deckName));
    await _wait(tester, 250);
    await tester.tap(find.text(deckName));
    await _wait(tester, 800);
    expect(find.text('Ayat 1 / 1'), findsOneWidget);

    final int deckCount = await realAsync(tester, () async {
      return Sqflite.firstIntValue(
        await db.rawQuery('SELECT COUNT(*) FROM study_decks'),
      )!;
    });
    expect(deckCount, 1);

    await realAsync(tester, db.close);
  });

  testWidgets('Hide translation setting is used by the Quran session', (
    WidgetTester tester,
  ) async {
    final Database db = await pumpApp(tester);

    await switchTabAsync(tester, navItem('Settings'));
    await _wait(tester, 700);
    await tester.scrollUntilVisible(
      find.text('Sembunyi'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Sembunyi'));
    await _wait(tester, 250);
    expect(find.text('Tampil'), findsOneWidget);

    await tester.tap(find.text('Sembunyi'));
    await _wait(tester, 600);

    final int hidden = await realAsync(tester, () async {
      final List<Map<String, Object?>> rows = await db.query(
        'settings',
        columns: const <String>['show_translation'],
        where: 'user_id = ?',
        whereArgs: const <Object?>['default-user'],
      );
      return (rows.single['show_translation'] as num).toInt();
    });
    expect(hidden, 0);

    await openStudy(tester);
    await openQuranFlow(tester);
    await startQuranSession(tester);

    expect(find.text('Al-Fatihah : 1'), findsOneWidget);
    expect(
      find.text('Dengan nama Allah Yang Maha Pengasih, Maha Penyayang.'),
      findsNothing,
    );

    await realAsync(tester, db.close);
  });

  testWidgets('Settings theme and Arabic font persist from the UI', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    SettingsModel? changed;
    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: MainScaffold(
          db: db,
          onSettingsChanged: (SettingsModel settings) => changed = settings,
        ),
      ),
      dwell: const Duration(milliseconds: 900),
    );
    await _wait(tester, 500);

    await switchTabAsync(tester, navItem('Settings'));
    await _wait(tester, 700);

    await tester.tap(find.text('Theme'));
    await _wait(tester, 350);
    await tester.tap(find.text('Dark'));
    await _wait(tester, 200);
    await tester.tap(find.text('Save'));
    await _wait(tester, 700);

    expect(changed?.themeMode, 'dark');
    final String theme = await realAsync(tester, () async {
      final List<Map<String, Object?>> rows = await db.query(
        'settings',
        columns: const <String>['theme_mode'],
        where: 'user_id = ?',
        whereArgs: const <Object?>['default-user'],
      );
      return rows.single['theme_mode'] as String;
    });
    expect(theme, 'dark');
    await _wait(tester, 500);

    for (int i = 0; i < 5; i++) {
      if (find.text('Arabic font size').evaluate().isNotEmpty) {
        break;
      }
      await tester.drag(find.byType(ListView).last, const Offset(0, -240));
      await _wait(tester, 200);
    }
    expect(find.text('Arabic font size'), findsOneWidget);
    await tester.ensureVisible(find.byType(Slider).first);
    await tester.drag(find.byType(Slider).first, const Offset(120, 0));
    await _wait(tester, 700);

    final double arabicSize = await realAsync(tester, () async {
      final List<Map<String, Object?>> rows = await db.query(
        'settings',
        columns: const <String>['arabic_font_size'],
        where: 'user_id = ?',
        whereArgs: const <Object?>['default-user'],
      );
      return (rows.single['arabic_font_size'] as num).toDouble();
    });
    expect(arabicSize, greaterThan(28));
    expect(changed?.arabicFontSize, arabicSize);

    await realAsync(tester, db.close);
  });

  testWidgets('Home review flow scores a card and refreshes the deck summary', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final int overdue = DateTime.now().millisecondsSinceEpoch ~/ 1000 - 86400;
    await realAsync(tester, () async {
      await insertDeck(
        db,
        id: 'home-deck',
        name: 'Deck Review Home',
        totalCards: 1,
        dueCards: 1,
      );
      await insertCard(
        db,
        id: 'home-card',
        deckId: 'home-deck',
        frontText: 'الرحمن',
        backText: 'Yang Maha Pengasih',
        nextReviewUnix: overdue,
      );
    });
    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: MainScaffold(db: db),
      ),
      dwell: const Duration(milliseconds: 900),
    );
    await _wait(tester, 600);

    await revealOnHome(tester, find.text('Deck Review Home'));
    expect(find.text('Deck Review Home'), findsOneWidget);
    await tester.tap(find.text('Deck Review Home'));
    await _waitFor(tester, find.text('Reveal Answer'));
    expect(find.text('الرحمن'), findsOneWidget);

    await tester.tap(find.text('Reveal Answer'));
    await _wait(tester, 350);
    expect(find.text('Yang Maha Pengasih'), findsOneWidget);

    await tester.tap(find.text('3'));
    await _waitFor(tester, find.text('No cards are due right now. Great job!'));

    await tester.tap(find.byTooltip('Back'));
    await _wait(tester, 900);
    expect(find.text('Deck Review Home'), findsOneWidget);
    expect(find.text('0 jatuh tempo'), findsOneWidget);

    final int reviews = await realAsync(tester, () async {
      return Sqflite.firstIntValue(
        await db.rawQuery('SELECT COUNT(*) FROM reviews'),
      )!;
    });
    expect(reviews, 1);

    await realAsync(tester, db.close);
  });

  testWidgets('Study hub flow request opens Quran when arriving from Home', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () => QuranCorpusRepository(db: db).initialize());
    await realAsync(tester, () async {
      await StudyRepositoryImpl(db).ensureSchema();
      await db.insert('study_decks', <String, Object?>{
        'id': 'study-deck-e2e',
        'user_id': 'default-user',
        'name': 'Murojaah Al-Fatihah : 1',
        'verse_id': '1:1',
        'created_at': DateTime.now().toIso8601String(),
        'created_at_unix': DateTime.now().millisecondsSinceEpoch ~/ 1000,
      });
    });
    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: MainScaffold(db: db),
      ),
      dwell: const Duration(milliseconds: 900),
    );
    await _wait(tester, 600);

    await revealOnHome(
      tester,
      find.textContaining('deck murojaah dari pencarian'),
    );
    expect(find.textContaining('deck murojaah dari pencarian'), findsOneWidget);
    await tester.tap(find.textContaining('deck murojaah dari pencarian'));
    await _wait(tester, 1400);

    // Callback onOpenStudy harus langsung membuka Deck Quran (bukan hub).
    expect(find.byType(StudyScreen), findsOneWidget);
    await _waitFor(tester, find.text('Mulai Sesi Hafalan'));
    expect(find.text('Setup & Sesi Hafalan'), findsOneWidget);
    await _wait(tester, 700);
    await tester.drag(find.byType(ListView).last, const Offset(0, -1200));
    await _wait(tester, 350);
    expect(find.text('DECK MUROJAAH DARI PENCARIAN'), findsOneWidget);

    await realAsync(tester, db.close);
  });

  testWidgets('General search opens Tajwid and Vocabulary decks', (
    WidgetTester tester,
  ) async {
    final Database db = await pumpApp(tester);

    await openStudy(tester);
    await tester.scrollUntilVisible(find.text('General · Pencarian'), 220);
    await tester.ensureVisible(find.text('General · Pencarian'));
    await _wait(tester, 250);
    await tester.tap(find.text('General · Pencarian'));
    await _waitFor(tester, find.text('GENERAL · PENCARIAN'));

    await tester.enterText(find.byType(TextField), 'Ikhfa Syafawi');
    await _wait(tester, 800);
    await _waitFor(tester, find.text('Ikhfa Syafawi'));
    await tester.ensureVisible(
      find.widgetWithText(ActionChip, 'Ikhfa Syafawi'),
    );
    await tester.tap(find.widgetWithText(ActionChip, 'Ikhfa Syafawi'));
    await _waitFor(tester, find.text('DECK TAJWID'));
    expect(find.text('Ikhfa Syafawi'), findsWidgets);
    await _wait(tester, 600);

    await tester.tap(find.byTooltip('Kembali').last);
    await _wait(tester, 900);
    await tester.scrollUntilVisible(find.text('General · Pencarian'), 220);
    await tester.ensureVisible(find.text('General · Pencarian'));
    await _wait(tester, 250);
    await tester.tap(find.text('General · Pencarian'));
    await _waitFor(tester, find.text('GENERAL · PENCARIAN'));

    await tester.enterText(find.byType(TextField), 'Masjid');
    await _wait(tester, 800);
    await tester.scrollUntilVisible(
      find.text('Buka Deck Vocabulary'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Buka Deck Vocabulary'));
    await tester.pump();
    await tester.tap(find.text('Buka Deck Vocabulary'));
    await _waitFor(tester, find.text('KOSAKATA QURAN'));
    expect(find.text('Masjid'), findsWidgets);

    await realAsync(tester, db.close);
  });

  testWidgets('General summary and Arabic example deep links work', (
    WidgetTester tester,
  ) async {
    final Database db = await pumpApp(tester);

    await openStudy(tester);
    await tester.scrollUntilVisible(find.text('General · Pencarian'), 220);
    await tester.ensureVisible(find.text('General · Pencarian'));
    await _wait(tester, 250);
    await tester.tap(find.text('General · Pencarian'));
    await _waitFor(tester, find.text('GENERAL · PENCARIAN'));

    // Kata kunci ringkasan hukum, bukan nama hukum literal.
    await tester.enterText(find.byType(TextField), 'dengung');
    await _wait(tester, 800);
    await tester.ensureVisible(find.widgetWithText(ActionChip, 'Ghunnah'));
    await tester.tap(find.widgetWithText(ActionChip, 'Ghunnah'));
    await _waitFor(tester, find.text('DECK TAJWID'));
    expect(find.text('Ghunnah'), findsWidgets);
    await _wait(tester, 500);

    await tester.tap(find.byTooltip('Kembali').last);
    await _wait(tester, 900);
    await tester.scrollUntilVisible(find.text('General · Pencarian'), 220);
    await tester.ensureVisible(find.text('General · Pencarian'));
    await _wait(tester, 250);
    await tester.tap(find.text('General · Pencarian'));
    await _waitFor(tester, find.text('GENERAL · PENCARIAN'));

    // Contoh kalimat Arab Vocabulary ikut menjadi kunci pencarian.
    await tester.enterText(find.byType(TextField), 'أَحْفَظُ');
    await _wait(tester, 800);
    await tester.scrollUntilVisible(
      find.text('Buka Deck Vocabulary'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Buka Deck Vocabulary'));
    await tester.pump();
    await tester.tap(find.text('Buka Deck Vocabulary'));
    await _waitFor(tester, find.text('KOSAKATA QURAN'));
    expect(find.text('Menghafal'), findsWidgets);

    await realAsync(tester, db.close);
  });

  testWidgets('Home recent Quran history deep-links to the exact verse', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      await QuranCorpusRepository(db: db).initialize();
      final StudyRepositoryImpl repo = StudyRepositoryImpl(db);
      await repo.ensureSchema();
      await repo.recordSession(
        kind: 'quran',
        contentKey: '1:2',
        title: 'Al-Fatihah : 2',
        score: 3,
        surah: 'Al-Fatihah',
        ayah: 2,
        juz: 1,
      );
    });
    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: MainScaffold(db: db),
      ),
      dwell: const Duration(milliseconds: 900),
    );
    await _wait(tester, 600);

    final Finder recent = find.byKey(const ValueKey<String>('home-recent-1:2'));
    await tester.scrollUntilVisible(recent, 220);
    // Header “Lihat semua” menambah tinggi daftar; geser kartu ke atas agar
    // pusat kartu tidak tertutup bottom navigation.
    await tester.drag(find.byType(ListView).first, const Offset(0, -160));
    await _wait(tester, 300);
    await tester.tap(recent);
    await _waitFor(tester, find.text('Ayat 1 / 1'));
    expect(find.text('Al-Fatihah : 2'), findsWidgets);

    await realAsync(tester, db.close);
  });

  testWidgets('Home history sheet opens a session older than the three cards', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      await QuranCorpusRepository(db: db).initialize();
      final StudyRepositoryImpl repo = StudyRepositoryImpl(db);
      await repo.ensureSchema();
      await repo.recordSession(
        kind: 'quran',
        contentKey: '1:1',
        title: 'Al-Fatihah : 1',
        score: 2,
        surah: 'Al-Fatihah',
        ayah: 1,
        juz: 1,
      );
      await repo.recordSession(
        kind: 'quran',
        contentKey: '1:2',
        title: 'Al-Fatihah : 2',
        score: 3,
        surah: 'Al-Fatihah',
        ayah: 2,
        juz: 1,
      );
      await repo.recordSession(
        kind: 'vocabulary',
        contentKey: 'vocab-masjid',
        title: 'Masjid',
        score: 3,
      );
      await repo.recordSession(
        kind: 'vocabulary',
        contentKey: 'vocab-belajar',
        title: 'Belajar',
        score: 3,
      );
    });
    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: MainScaffold(db: db),
      ),
      dwell: const Duration(milliseconds: 900),
    );
    await _wait(tester, 600);

    final Finder open = find.byKey(const ValueKey<String>('home-history-open'));
    await tester.scrollUntilVisible(open, 220);
    // Geser sedikit lagi agar tombol tidak tertutup FAB di kanan bawah.
    await tester.drag(find.byType(ListView).first, const Offset(0, -180));
    await _wait(tester, 300);
    await tester.tap(open);
    await tester.pump();
    await _wait(tester, 500);
    await _waitFor(tester, find.text('Riwayat Belajar'));

    await tester.tap(
      find.byKey(const ValueKey<String>('history-filter-quran')),
    );
    await tester.pump();
    await _wait(tester, 450);

    // Al-Fatihah : 1 adalah sesi keempat terbaru dan tidak dirender di tiga
    // kartu Home; hanya sheet yang memuatnya.
    await tester.tap(find.text('Al-Fatihah : 1'));
    await _waitFor(tester, find.text('Ayat 1 / 1'));
    expect(find.text('Al-Fatihah : 1'), findsWidgets);

    await realAsync(tester, db.close);
  });

  testWidgets('Home recent Vocabulary history opens the filtered word', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      await QuranCorpusRepository(db: db).initialize();
      final StudyRepositoryImpl repo = StudyRepositoryImpl(db);
      await repo.ensureSchema();
      await repo.recordSession(
        kind: 'vocabulary',
        contentKey: 'vocab-masjid',
        title: 'Masjid',
        score: 1,
      );
    });
    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: MainScaffold(db: db),
      ),
      dwell: const Duration(milliseconds: 900),
    );
    await _wait(tester, 600);

    final Finder recent = find.byKey(
      const ValueKey<String>('home-recent-vocab-masjid'),
    );
    await tester.scrollUntilVisible(recent, 220);
    await tester.drag(find.byType(ListView).first, const Offset(0, -160));
    await _wait(tester, 300);
    await tester.tap(recent);
    await _waitFor(tester, find.text('KOSAKATA QURAN'));
    expect(find.text('Masjid'), findsWidgets);
    await _wait(tester, 350);

    await realAsync(tester, db.close);
  });
}

Future<void> _wait(WidgetTester tester, [int milliseconds = 400]) async {
  await tester.pump();
  await tester.runAsync(
    () => Future<void>.delayed(Duration(milliseconds: milliseconds)),
  );
  await tester.pump(const Duration(milliseconds: 350));
}

/// Polling real-async untuk load korpus/DB yang durasinya bervariasi.
Future<void> _waitFor(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 15),
}) async {
  final DateTime deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump();
    if (finder.evaluate().isNotEmpty) {
      return;
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 250)),
    );
    await tester.pump();
    if (finder.evaluate().isNotEmpty) {
      return;
    }
  }
  throw TestFailure('Timed out waiting for $finder');
}
