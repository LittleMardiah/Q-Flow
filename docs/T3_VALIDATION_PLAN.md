# T3 Validation Plan — Physical Device (TD-QF-005)

Referensi debt : TD-QF-005 (benchmark di host `sqflite_common_ffi` WSL/Windows
bukan realitas eMMC/SoC; validasi perangkat fisik T3 adalah gate mandatori
go/no-go sebelum release).
Status         : OPEN — menunggu eksekusi di perangkat fisik T3.

## 1. Target Device

- Primary : **Redmi 9** (MediaTek Helio G80, 3GB RAM, eMMC storage, Android 10/11).
- Acceptable substitutes (tier T3 yang sama, lihat `lib/services/device_info_service.dart`):
  - Samsung Galaxy A12/A13 (MediaTek Helio G80/G85).
  - Xiaomi Redmi 9A (Helio G25, 2GB — harsher; snap untuk ambang memory bila memungkinkan).
  - Infinix/realme entry dengan MediaTek Helio G-series atau Unisoc.
- Kondisi device:
  - Factory-fresh dimulai (tanpa app lain aktif), baterai >=80%, charge di-pasang.
  - **"Do Not Disturb"** aktif; notifikasi / autolock dimatikan selama benchmark.
  - Tidak ada app lain yang berjalan di background.

## 2. Prasyarat

1. Build APK release:
   ```
   flutter build apk --release
   ```
   (jalankan via `cmd.exe` bila di WSL — lihat TD-QF-007).
2. Install ke perangkat:
   ```
   adb install -r build/app/outputs/flutter-apk/app-release.apk
   ```
3. Pastikan perangkat terdeteksi:
   ```
   adb devices
   ```
4. (Opsional) Profiler native: Android Studio Profiler / `adb shell dumpsys meminfo`.

## 3. Steps

### A. Instalasi & Smoke Boot
1. Instal APK; buka app Q-Flow.
2. Onboarding: pilih bahasa → tutorial → Main (Home).
3. Catat: waktu cold-start (buka → Home siap, manual dengan stopwatch),
   tidak ada crash/ANR saat onboarding + sample deck.

### B. Benchmark query latency (target <40ms)
1. Pastikan sample deck (F015, "Vocabulary") dan 3 deck fixture ter-import.
2. Ulangi workload yang setara `test/performance/benchmark_suite.dart`
   (due cards, stats aggregation, search LIKE, sync queue filter) pada tiap
   query. Ukur p95 (bukan mean).
   - Cara cepat tanpa tooling: re-run suite benchmark di device
     (`flutter run --profile` + print hasil, atau adb logcat capture).
   - Cara manual: untuk tiap query kritis catat 10x ukuran (ms) lalu ambil p95.
3. Query kritis:
   - Due cards query: `next_review_at_unix <= now AND not frozen`.
   - Statistics aggregation (retention/streak dari tabel reviews).
   - Search `LIKE '%keyword%'` pada cards.
   - Sync queue filter (V1.1, dummy).

### C. Benchmark FPS (target >=30 FPS)
1. Jalankan review flow (animasi reveal, tombol skor, SnackBar, transisi
   tab Home/Study/Stats/Settings, fl_chart render di Stats).
2. Ukur FPS: Android "Profile GPU rendering" (On screen as bars) ATAU
   `adb shell gfxinfo <package> framestats`.
3. Skenario: (1) scroll Home, (2) buka Stats chart, (3) review 20 card
   berurutan, (4) import/export dialog.
4. Hitung FPS = frames / total_observed_seconds; catat p95 frame time.

### D. Memory (target <220MB)
1. Ukur baseline setelah cold start (`adb shell dumpsys meminfo
   com.example.q_flow` atau nama package release).
2. Operasi berat lalu ukur kembali:
   - Review 100 card dalam satu sesi.
   - Import deck JSON besar (>=1000 cards).
   - Buka/tutup Stats + Settings berkali-kali.
   - Audio playback (qari audio, bila aset tersedia).
3. Catat puncak RSS/PSS. Batas keras: peak < 220MB.

### E. Stability / soak
1. 30 menit penggunaan campuran (navigasi, review, import, export).
2. Pantau crash/ANR di logcat; pastikan tidak ada lancip memory (leak).

## 4. Target Numerik (Go criteria)

| Metric            | Target            | Ukur via                          |
|-------------------|-------------------|-----------------------------------|
| FPS               | >= 30 FPS         | gfxinfo / Profile GPU rendering  |
| Query latency p95 | < 40 ms           | benchmark di device / logcat     |
| Memory (peak)     | < 220 MB          | dumpsys meminfo PSS peak         |
| Cold start        | < 3 s             | stopwatch manual                  |
| Stability         | 0 crash/ANR 30m   | logcat                            |
| Data integrity    | import/export byte-exact | ekspor ulang & compare     |

## 5. Go / No-Go Criteria

### GO (release diteruskan) — semua wajib:
- [ ] Semua target numerik tabel di atas terpenuhi.
- [ ] Tidak ada crash/ANR selama seluruh skenario.
- [ ] FSRS/time math akurat (tidak ada kartu due yang salah urutan atau
      freeze premature) — diverging 20 kartu sampel diverifikasi manual.
- [ ] Import/export JSON & CSV roundtrip preservasi data (khususnya
      `harakat_preserved` dan teks Arab).

### NO-GO (blocking — perlu mitigasi sebelum release):
- [ ] FPS < 30 pada skenario utama (Home scroll / review flow).
- [ ] Query latency p95 >= 40 ms pada due-cards query.
- [ ] Peak memory >= 220 MB (risiko dimatikan OS pada 3GB RAM).
- [ ] Ditemukan crash/ANR berulang pada jalur review atau import/export.
- [ ] Runtime fatal: lag input > 500ms saat mengetuk tombol skor.

### Jika NO-GO:
1. Doc pelaku (data apa yang gagal + angka terukur).
2. Prioritaskan mitigasi sesuai dampak (FSRS isolate, reduce widget rebuild,
   chunk import, dsb).
3. Ulangi rencana ini hingga GO tercapai.

## 6. Logging Hasil

Catat hasil di `LOGBOOK.txt` (entry sesuai hari eksekusi) dengan format:
Device | Build | FPS | Query p95 | Peak mem | Cold start | Verdict (GO/NO-GO).
Salin bukti output (logcat / gfxinfo / dumpsys) ke file `.log` di repo.