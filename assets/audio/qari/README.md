# Aset audio Qari Q-Flow

Folder ini adalah satu-satunya sumber audio murottal bawaan aplikasi.
Repo ini **tidak menyertakan berkas murottal berhak cipta**; karena itu semua
entri `files` pada `manifest.json` masih kosong. Aplikasi tidak memutar audio
palsu ketika berkas tidak ada.

## Menambahkan audio nyata

1. Letakkan berkas berlisensi di subfolder per Qari, misalnya
   `assets/audio/qari/qari-001/1_1.aac`.
2. Daftarkan subfolder itu di `pubspec.yaml` (Flutter hanya membundel berkas
   langsung di folder yang didaftarkan):

   ```yaml
   assets:
     - assets/audio/qari/
     - assets/audio/qari/qari-001/
   ```

3. Daftarkan setiap ayat pada `manifest.json` memakai kunci kanonik
   `surah:ayah`:

   ```json
   {
     "format": "qflow-qari-audio",
     "version": 1,
     "qaris": {
       "qari-001": {
         "name": "Mishari Al-Ajamy",
         "license": "Nama lisensi dan URL ketentuan distribusi",
         "source": "URL/sumber resmi berkas",
         "files": {
           "1:1": "qari-001/1_1.aac",
           "1:2": "qari-001/1_2.aac"
         }
       }
     }
   }
   ```

   Nilai path relatif terhadap `assets/audio/qari/`. Path absolut, `..`, dan
   karakter path berbahaya ditolak oleh loader.

4. Format yang didukung pemutar: AAC, M4A, MP3, OGG, WAV. AAC 128 kbps adalah
   ukuran yang disarankan untuk perangkat kelas menengah/bawah.
5. Isi `license` dan `source` per Qari bila `files` tidak kosong. Jangan
   menambahkan berkas tanpa hak distribusi yang jelas.

## Validasi aset sebelum commit

Jalankan validator dari root proyek:

```bash
# Struktur valid; 0 berkas masih diterima sebagai kondisi infrastruktur.
dart run tool/validate_qari_audio.dart

# Gate rilis audio: gagal bila manifest masih kosong.
dart run tool/validate_qari_audio.dart --require-audio
```

Validator memeriksa format manifest, kunci `surah:ayah` terhadap korpus aktif,
path relatif yang aman, format berkas, metadata lisensi, duplikasi path,
keberadaan setiap berkas, serta header isi berkas (kosong atau container yang
berbeda dari ekstensi ditolak). Berkas audio yang ada tetapi tidak terdaftar akan
dilaporkan sebagai peringatan. Aturan ekstensi dipusatkan di
`lib/data/audio/qari_audio_format.dart` dan dipakai validator, katalog runtime,
serta cache, sehingga format yang ditolak validator juga tidak diputar. Aturan
validator tersedia sebagai library `tool/qari_audio_validator.dart` dan diuji
dengan salinan sementara fixture WAV senyap berlisensi CC0 dari
`test/fixtures/audio/`; fixture itu bukan rekaman murottal.

## Perilaku aplikasi

- Kunci yang tidak ada di manifest, atau berkas yang gagal disalin/dibuka,
  menghasilkan status jujur “belum tersedia”/“coba lagi”; aplikasi tidak crash.
- Audio Qari di-cache ke `qari_audio/<qariId>/<surah>_<ayah>.<ext>` di dokumen
  aplikasi agar pemutaran ulang tidak menyalin aset setiap kali.
- Hanya satu pemutar aktif per layar. Berpindah ayat, menekan ulang, atau
  keluar layar menghentikan dan membuang player lama.
- Berkas di folder ini harus memiliki hak distribusi yang jelas. Jangan
  meng-commit rekaman tanpa izin.

## Placeholder untuk pengujian

`test/fixtures/audio/silence_0.2s.wav` adalah WAV senyap kecil yang hanya
dipakai test alur path/cache. Berkas itu bukan murottal dan tidak dipetakan
ke surah mana pun.
