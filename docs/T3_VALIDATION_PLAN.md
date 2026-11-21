# T3 Validation Plan — Physical Device (TD-QF-005)

Referensi debt : TD-QF-005 (benchmark host `sqflite_common_ffi` WSL/Windows
                 bukan realitas eMMC/SoC; validasi perangkat fisik T3 adalah
                 gate mandatori go/no-go sebelum release).
Referensi lain : TD-QF-006 (PRAGMA produksi), TD-QF-009 (waveform),
                 TD-QF-023 (FSRS heuristik), TD-QF-025 (aset audio qari).
Status         : OPEN — **BELUM dijalankan pada perangkat fisik T3**.
Versi dokumen  : 2026-11-21 (audit FASE DASAR; baseline 363 test, Tajwid 58 ayat).
Package        : `com.qflow.q_flow` (bukan `com.example.q_flow`).
Database       : `q_flow.db` (sqflite `getDatabasesPath()`).
Build acuan    : record commit + `flutter --version` di log hasil.

> Dokumen ini adalah panduan eksekusi. Tidak ada klaim bahwa langkah di bawah
> sudah dijalankan. Isi bagian "Hasil" hanya setelah ada bukti ADB/log.

## 1. Target Device

- Primary : **Redmi 9** (MediaTek Helio G80, 3GB RAM, eMMC, Android 10/11).
- Substitute tier T3 (lihat `lib/services/device_info_service.dart`):
  - Samsung Galaxy A12/A13 (Helio G80/G85).
  - Redmi 9A (Helio G25, 2GB — lebih keras; catat bila memory pressure).
  - Infinix/realme entry MediaTek Helio G-series / Unisoc.
- Kondisi device:
  - Baterai >=80%, charger terpasang, **Do Not Disturb** aktif.
  - Auto-lock/notifikasi dimatikan; tidak ada app lain di background.
  - Factory-fresh atau data app Q-Flow di-reset (lihat 2.4; ini menghapus
    data app, bukan data device).

## 2. Prasyarat & Build

Jalankan dari WSL (Flutter 3.47.8). `cmd.exe`/Windows Flutter **tidak
tersedia** pada lingkungan ini; instruksi lama "jalankan via cmd.exe" sudah
tidak berlaku (TD-QF-007).

```bash
cd "/mnt/d/AI Engineer/Q-Flow"
/home/legion_5a/flutter/bin/flutter --version
git rev-parse HEAD
/home/legion_5a/flutter/bin/flutter doctor
adb devices -l
```

1. **Baseline host (wajib sebelum device)**
   ```bash
   /home/legion_5a/flutter/bin/flutter analyze
   /home/legion_5a/flutter/bin/flutter test
   /home/legion_5a/flutter/bin/flutter test test/performance/benchmark_suite.dart
   dart run tool/validate_qari_audio.dart
   ```
   Catat hasil. Baseline 2026-11-21: analyze bersih; test 363/363; benchmark
   host PASS dengan margin besar; validator audio exit 0 dengan 0 berkas
   terdaftar (manifest valid, belum ada murottal berlisensi). Angka host
   **bukan** angka T3. Jalankan juga
   `dart run tool/validate_qari_audio.dart --require-audio`; exit 1 adalah
   bukti jujur bahwa aset audio belum tersedia, bukan kegagalan aplikasi.

2. **Build release**
   ```bash
   /home/legion_5a/flutter/bin/flutter build apk --release
   ls -lh build/app/outputs/flutter-apk/app-release.apk
   ```

3. **Install & deteksi**
   ```bash
   adb install -r build/app/outputs/flutter-apk/app-release.apk
   adb shell pm list packages | grep com.qflow.q_flow
   ```

4. **(Opsional) Reset data app** — menghapus DB/rekaman app, bukan data lain:
   ```bash
   adb shell pm clear com.qflow.q_flow
   ```
   Gunakan hanya bila skenario "fresh install" diperlukan; konfirmasi dulu.

5. **Debug build untuk inspeksi DB** (release tidak `debuggable`):
   ```bash
   /home/legion_5a/flutter/bin/flutter build apk --debug
   adb install -r build/app/outputs/flutter-apk/app-debug.apk
   ```
   Jangan mengukur performa dari build debug. Install ulang release setelah
   inspeksi.

## 3. Steps & Perintah Lapangan

### A. Instalasi, Cold Start, Smoke Boot

```bash
adb logcat -c
adb shell am force-stop com.qflow.q_flow
adb shell am start -W -n com.qflow.q_flow/.MainActivity
```

- Ukur manual stopwatch: tap ikon → Home/onboarding siap. Ulangi 3x, ambil
  median. Target <3s.
- Onboarding: pilih bahasa → tutorial → Main (Home). Tidak ada crash/ANR.
- Catat `TotalTime`/`WaitTime` dari `am start -W` sebagai pembanding.
- Cek log startup:
  ```bash
  adb logcat -d -s flutter | grep -E "Detected device tier|integrity_check|F015"
  ```
  Bukti jalur produksi `initDatabase()` berjalan (tier terdeteksi,
  `PRAGMA integrity_check: ok`). Bila baris ini tidak muncul di release,
  catat sebagai keterbatasan observability, bukan kegagalan.

### B. FPS (target >=30 FPS; p95 frame <=33.4 ms)

Skenario (masing-masing minimal 30 detik):
1. Scroll Home (sample deck + 3 deck fixture).
2. Buka tab Stats, tunggu chart, scroll.
3. Review 20 kartu berurutan (reveal, skor, SnackBar, transisi).
4. Buka Import/Export dan dialog konflik.

Reset lalu ukur:
```bash
adb shell dumpsys gfxinfo com.qflow.q_flow reset
# jalankan skenario 1-4
adb shell dumpsys gfxinfo com.qflow.q_flow > /tmp/t3_gfxinfo.txt
grep -E "Total frames rendered|Janky frames|50th percentile|90th percentile|95th percentile|99th percentile|Number Missed Vsync|Number Slow UI thread" /tmp/t3_gfxinfo.txt
```

Kriteria:
- FPS rata-rata = total frames / durasi observasi; **PASS bila >=30**.
- p95 frame time <=33.4 ms; janky frames <5% (indikatif, bukan gate utama).
- Catat juga "Number Slow UI thread" dan "Number Slow bitmap uploads".

Alternatif visual: Developer Options → **Profile GPU rendering → On screen as
bars**, rekam layar; atau `adb shell dumpsys SurfaceFlinger --latency`.

### C. Query Latency p95 (target <40 ms)

Query kritis yang harus diukur (samakan dengan
`test/performance/benchmark_suite.dart`):

| Query | SQL inti | Target |
|---|---|---|
| Due cards | `cards WHERE deck_id=? AND next_review_at_unix IS NOT NULL AND next_review_at_unix<=? AND (frozen_until_unix IS NULL OR frozen_until_unix<=?) AND is_suspended=0 AND is_buried=0 AND is_deleted=0` | p95 <40 ms |
| Stats aggregation | `reviews GROUP BY review_date ... LIMIT 30` | p95 <100 ms |
| Search | `cards WHERE is_deleted=0 AND front_text LIKE '%x%'` | p95 <200 ms |
| Sync filter | `sync_queue WHERE sync_status='pending'` | p95 <5 ms |

**Keterbatasan penting:** build release saat ini **tidak** mengekspos timing
SQL per query. Benchmark yang ada berjalan di host ffi, bukan device. Maka:

1. **Metode utama — DevTools timeline (profile build):**
   ```bash
   /home/legion_5a/flutter/bin/flutter run --profile -d <device-id>
   ```
   Buka DevTools → Performance → record 10x buka deck/review. Cari slice
   platform channel `sqflite`/`SqflitePlugin` atau frame yang memuat due-card
   load. Ambil 10 sampel durasi, hitung p95.
2. **Metode upper-bound (bila slice SQL tidak terlihat):**
   Ukur 10x waktu dari tap deck sampai kartu pertama tampil (stopwatch/frame
   timestamp). Ini **total** (UI + query). Bila p95 total <40 ms, maka SQL
   pasti <40 ms → PASS. Bila total >=40 ms, hasil **INKONKLUSIF**, bukan
   otomatis FAIL; perlu instrumentasi query (follow-up kode/test, bukan
   dilakukan di sesi dokumen ini).
3. Jangan mengklaim "query p95 PASS" hanya dari benchmark host.

### D. PRAGMA: WAL, foreign_keys, busy_timeout

`journal_mode=WAL` persisten di header DB dan bisa diverifikasi dari file.
`foreign_keys` dan `busy_timeout` bersifat **per-koneksi**; setelah app
menutup koneksi nilainya tidak bisa dibaca dari file DB.

1. Jalankan app debug minimal sekali (initDatabase).
2. Hentikan app agar tidak ada tulisan baru, lalu tarik DB dengan `run-as`
   (debug build):
   ```bash
   adb shell am force-stop com.qflow.q_flow
   adb shell run-as com.qflow.q_flow ls -l databases
   adb exec-out run-as com.qflow.q_flow cat databases/q_flow.db > /tmp/q_flow.db
   adb exec-out run-as com.qflow.q_flow cat databases/q_flow.db-wal > /tmp/q_flow.db-wal 2>/dev/null || true
   ls -l /tmp/q_flow.db*
   sqlite3 /tmp/q_flow.db "PRAGMA journal_mode; PRAGMA integrity_check;"
   ```
   PASS bila `journal_mode = wal` dan `integrity_check = ok`.
3. `foreign_keys=ON` + `busy_timeout=5000` diverifikasi otomatis oleh
   `test/integration/database_integration_test.dart` (host). Di device,
   nilainya tidak observable tanpa instrumentasi/log tambahan; catat
   "verified by automated test, not directly on-device" — jangan klaim
   sebaliknya.
4. Bila `run-as` gagal pada build release, itu normal (release tidak
   debuggable). Gunakan build debug untuk langkah ini.

### E. Memory (target peak <220 MB PSS)

```bash
adb shell dumpsys meminfo com.qflow.q_flow | grep -E "TOTAL PSS|TOTAL RSS|Java Heap|Native Heap|Views|Activities"
```

Ukur pada:
1. Baseline setelah cold start + diam 10 detik.
2. Review 100 kartu dalam satu sesi.
3. Import deck JSON >=1000 kartu.
4. Buka/tutup Stats + Settings 10x.
5. Recording 60 detik (bila mikrofon tersedia) dan playback file lokal.

Catat PSS `TOTAL` setiap titik; **peak** = nilai tertinggi. Bila perlu:
```bash
adb shell dumpsys meminfo com.qflow.q_flow
```
atau Android Studio Profiler (Memory) untuk grafik. PASS bila peak <220 MB
dan tidak ada tren naik terus setelah GC.

### F. Audio & Storage (status TD-QF-009/025: PARTIAL — jangan dianggap lulus)

Kondisi saat ini: `assets/audio/qari/manifest.json` valid tetapi seluruh
`files` **kosong** (0 rekaman berlisensi). Deck Quran/Tajwid memakai
QariAudioCatalog + QariAudioService: kunci `surah:ayah`, cache
`app_flutter/qari_audio/`, satu player aktif, dan status “Audio Belum Ada”
bila berkas tidak tersedia. Jalur `fetchQariAudio()` lama tetap dipakai
ReviewScreen untuk file lokal/`cards.qari_audio_url`/
`qaris.local_storage_path`. Tidak ada audio Qari bawaan pada instalasi bersih.

1. **Izin mikrofon**: first record harus memunculkan permission dialog;
   grant. Bila ditolak, app tidak crash dan menampilkan pesan.
2. **Rekam 30 detik** di ReviewScreen, stop, lalu:
   ```bash
   # getApplicationDocumentsDirectory() di Android = /data/user/0/<pkg>/app_flutter
   adb shell run-as com.qflow.q_flow ls -l app_flutter/audio
   adb exec-out run-as com.qflow.q_flow cat "app_flutter/audio/<nama_file>.aac" > /tmp/t3_rec.aac
   ffprobe -v error -show_entries format=duration,size -of default=nw=1 /tmp/t3_rec.aac
   ```
   PASS bila file ada, ukuran >0, durasi ± durasi rekaman.
3. **DB audio_files** (dari DB yang sudah ditarik di bagian D):
   ```bash
   sqlite3 /tmp/q_flow.db "SELECT COUNT(*), COALESCE(SUM(file_size_bytes),0) FROM audio_files;"
   ```
   Bandingkan jumlah dengan file di `app_flutter/audio`.
4. **Playback qari**: pada instalasi bersih tanpa aset, tombol Study harus
   menampilkan “Audio Belum Ada” + SnackBar jujur, tanpa crash dan tanpa
   audio palsu. Catat **N/A / PARTIAL (TD-QF-025)**, bukan FAIL produk dan
   bukan PASS. Bila ada file qari lokal/manifest berlisensi, uji matriks
   transisi: play → pause → resume → replay → stop; ganti ayat saat playing
   dan saat loading; ganti surah/juz/hukum; ganti Jalur A/B; ganti Mode
   Belajar ↔ Tes (audio harus berhenti); ganti ayat dengan tap skor cepat
   (progres tidak boleh tercatat ganda); keluar layar saat playing/loading.
   Setelah setiap transisi: tidak ada suara tersisa, tidak ada state UI
   “Memuat”/“Memutar” nyangkut, dan tidak ada crash. Validasi manifest dengan
   `dart run tool/validate_qari_audio.dart` sebelum build; jangan menaruh
   rekaman tanpa lisensi/source.
5. **Storage**: pastikan file rekaman tidak hilang setelah app restart;
   catat pertumbuhan storage. Audio qari lokal berada di
   `app_flutter/qari_audio/` (AudioStorage), rekaman di `app_flutter/audio/`.
   GC/orphan cleanup memang belum ada (TD-QF-011) — ini diketahui, bukan
   regresi.

### G. Data Integrity: Import/Export Roundtrip

1. Export JSON + CSV satu deck; simpan.
2. Hapus/ubah deck (hati-hati: operasi app, bukan `pm clear`).
3. Import ulang JSON; bandingkan jumlah kartu, teks Arab/harakat, qari,
   jadwal due.
4. Ekspor ulang dan bandingkan field kunci (bukan byte-exact bila timestamp
   berubah): `front_text`, `back_text`, `harakat_preserved`, `qari_id`.
5. Verifikasi DB:
   ```bash
   sqlite3 /tmp/q_flow.db "SELECT COUNT(*) FROM cards WHERE is_deleted=0;"
   ```
   PASS bila tidak ada duplikasi deck/card dan teks Arab utuh.

### H. Sanity Jadwal (bukan validasi FSRS-4.5)

TD-QF-023 menyatakan implementasi FSRS saat ini **heuristik**. Jangan
mengklaim akurasi FSRS-4.5 dari pengujian ini. Yang dicek hanya sanity:

1. Review 20 kartu dengan skor campuran (1..5).
2. Pastikan tidak ada kartu yang tetap due setelah dinilai, tidak ada
   `next_review_at_unix` di masa lalu untuk kartu yang sudah direview, dan
   urutan due tidak “melompat” aneh setelah restart.
3. Catat anomali sebagai bukti TD-QF-023, bukan sebagai PASS FSRS penuh.

### I. Stability / Soak 30 Menit

```bash
adb logcat -c
# 30 menit: navigasi, review, import, export, stats, settings
adb logcat -d > /tmp/t3_logcat.txt
grep -E "FATAL EXCEPTION|ANR in com.qflow.q_flow|E/flutter|SQLITE_" /tmp/t3_logcat.txt
```
PASS bila 0 crash/ANR dan tidak ada error SQLite berulang.

## 4. Go / No-Go Criteria

| Metric | Target | Cara ukur | Gate |
|---|---|---|---|
| FPS | >=30 FPS | gfxinfo / GPU rendering | Wajib |
| Frame p95 | <=33.4 ms | gfxinfo percentile | Pendukung |
| Due query p95 | <40 ms | DevTools slice / upper-bound total | Wajib* |
| Stats p95 | <100 ms | idem | Wajib* |
| Memory peak | <220 MB PSS | dumpsys meminfo | Wajib |
| Cold start | <3 s | stopwatch + `am start -W` | Wajib |
| Stability | 0 crash/ANR 30m | logcat | Wajib |
| WAL/integrity | `wal` + `ok` | sqlite3 file DB | Wajib |
| Import/export | data utuh | roundtrip manual | Wajib |
| Audio qari | ada audio | playback | **N/A** sampai aset ada (TD-025 PARTIAL) |
| Recording lokal | file valid | ffprobe + audio_files | Wajib bila mikrofon diuji |

\* Bila query p95 tidak dapat diisolasi dan upper-bound total >=40 ms,
status gate = **INKONKLUSIF** (bukan PASS). Perlu instrumentasi query.

**GO hanya bila semua gate Wajib PASS dan tidak ada NO-GO.**
NO-GO bila: FPS <30 pada Home/review; due p95 >=40 ms (terukur); peak memory
>=220 MB; crash/ANR berulang; input lag skor >500 ms; WAL tidak aktif;
roundtrip merusak teks Arab/harakat.

**Audio bukan gate GO core** selama TD-QF-025 PARTIAL dan `assets/audio` kosong.
Jangan menutup TD-QF-009/025 dari hasil "tidak ada audio" — itu justru bukti
debt masih terbuka. Service/lifecycle yang sudah diuji bukan pengganti uji
playback native di perangkat.

## 5. Logging Hasil

Append ke `docs/LOGBOOK.txt` (entry baru, jangan menimpa):

```
T3 RUN | tanggal | device | Android | build commit | APK release
FPS | cold start | query p95 (metode) | peak PSS | WAL/integrity
Audio | recording | playback lifecycle/mode switch | validator | verdict GO/NO-GO/INKONKLUSIF
Bukti | /tmp/t3_gfxinfo.txt, /tmp/t3_logcat.txt, /tmp/q_flow.db, ...
```

Simpan file bukti di repo (mis. `docs/t3_evidence/`) atau lampirkan; jangan
hanya menulis angka tanpa file/log. Setelah eksekusi, update status TD-QF-005
di `docs/TECHNICAL DEBT.txt` dan LOGBOOK. Sampai itu terjadi, TD-QF-005 tetap
**OPEN**.
