import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../data/repositories/backup_repository_impl.dart';
import '../theme/qflow_theme.dart';

class BackupRestoreScreen extends StatefulWidget {
  final Database? db;
  final VoidCallback? onRestored;

  const BackupRestoreScreen({super.key, this.db, this.onRestored});

  @override
  State<BackupRestoreScreen> createState() => _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends State<BackupRestoreScreen> {
  static const int _maxBackupBytes = 8 * 1024 * 1024;

  bool _exporting = false;
  bool _restoring = false;
  String? _lastPath;
  BackupRestoreResult? _restored;

  bool get _busy => _exporting || _restoring;

  Future<void> _export() async {
    final Database? db = widget.db;
    if (db == null) {
      _show('Database tidak tersedia.');
      return;
    }
    if (_busy) {
      return;
    }
    setState(() => _exporting = true);
    try {
      final String json = await BackupRepositoryImpl(db).exportBackupJson();
      final String stamp = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '-')
          .split('.')
          .first;
      final String? savedPath = await FilePicker.saveFile(
        dialogTitle: 'Simpan backup Q-Flow',
        fileName: 'qflow-backup-$stamp.json',
        type: FileType.custom,
        allowedExtensions: const <String>['json'],
        bytes: utf8.encode(json),
      );
      if (savedPath == null) {
        _show('Backup dibatalkan. Data lama tidak diubah.');
        return;
      }
      if (!mounted) {
        return;
      }
      setState(() => _lastPath = savedPath);
      _show('Backup tersimpan: $savedPath');
    } catch (e) {
      if (mounted) {
        _show('Backup gagal, data lama tidak diubah: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _exporting = false);
      }
    }
  }

  Future<void> _pickAndRestore() async {
    final Database? db = widget.db;
    if (db == null) {
      _show('Database tidak tersedia.');
      return;
    }
    if (_busy) {
      return;
    }
    setState(() => _restoring = true);
    try {
      final FilePickerResult? picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const <String>['json', 'txt'],
        withData: true,
      );
      if (picked == null || picked.files.isEmpty) {
        return;
      }
      final PlatformFile pickedFile = picked.files.single;
      final int size = pickedFile.size;
      if (size > _maxBackupBytes) {
        _show('File terlalu besar (maksimum 8 MB). Data lama aman.');
        return;
      }
      final List<int>? bytes =
          pickedFile.bytes ??
          (pickedFile.path != null
              ? await File(pickedFile.path!).readAsBytes()
              : null);
      if (bytes == null) {
        _show('File tidak dapat dibaca. Data lama aman.');
        return;
      }
      final String json;
      try {
        json = utf8.decode(bytes);
      } on FormatException {
        _show('File bukan teks UTF-8 yang valid. Data lama aman.');
        return;
      }
      if (!mounted) {
        return;
      }
      final bool? confirmed = await showDialog<bool>(
        context: context,
        builder: (BuildContext context) => AlertDialog(
          title: const Text('Restore backup?'),
          content: const Text(
            'Seluruh deck, kartu, riwayat review, statistik, preferensi, '
            'progres Study, penanda hafalan, dan catatan ayat saat ini akan '
            'diganti dengan isi backup. Proses berjalan dalam satu transaksi; '
            'file tidak valid tidak akan mengubah data lama.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Restore'),
            ),
          ],
        ),
      );
      if (confirmed != true) {
        return;
      }
      if (!mounted) {
        return;
      }
      // Ringkasan restore sebelumnya tidak boleh tetap tampil bila percobaan
      // berikutnya gagal; kartu sukses hanya mewakili restore terakhir.
      setState(() => _restored = null);
      final BackupRestoreResult result = await BackupRepositoryImpl(db)
          .restoreFromJson(json);
      widget.onRestored?.call();
      if (!mounted) {
        return;
      }
      setState(() => _restored = result);
      _show('Restore berhasil. Data lama telah diganti dengan backup valid.');
    } on BackupValidationException catch (e) {
      if (mounted) {
        _show('${e.message} Data lama tidak diubah.');
      }
    } catch (e) {
      if (mounted) {
        _show('Restore gagal; transaksi dibatalkan. Data lama aman: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _restoring = false);
      }
    }
  }

  void _show(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Backup & Restore')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: QFlowTheme.forest.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(Icons.shield_outlined, color: scheme.primary),
                    const SizedBox(width: 8),
                    Text(
                      'Tanpa login · offline',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: scheme.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Backup berisi deck, kartu, jadwal, riwayat review, '
                  'statistik, preferensi tampilan, progres Study, penanda '
                  'hafalan, dan catatan ayat dalam satu file JSON.',
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    'Backup Data',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Pilih lokasi penyimpanan file JSON di perangkat.',
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _busy ? null : _export,
                    icon: _exporting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.download),
                    label: Text(_exporting ? 'Menyiapkan…' : 'Backup Data'),
                  ),
                  if (_lastPath != null) ...<Widget>[
                    const SizedBox(height: 10),
                    SelectableText(
                      _lastPath!,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    'Restore File',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Validasi aplikasi, versi, relasi kartu/deck, dan skor '
                    'dilakukan sebelum transaksi. Jika gagal, data lama tetap.',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.45,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _pickAndRestore,
                    icon: _restoring
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.upload_file),
                    label: Text(_restoring ? 'Memeriksa…' : 'Restore File'),
                  ),
                ],
              ),
            ),
          ),
          if (_restored != null) ...<Widget>[
            const SizedBox(height: 14),
            Card(
              color: scheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Restore selesai',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_restored!.decks} deck · ${_restored!.cards} kartu · '
                      '${_restored!.reviews} review · '
                      '${_restored!.studySessions} sesi Study · '
                      '${_restored!.memoryMarks} penanda hafalan · '
                      '${_restored!.verseNotes} catatan ayat · '
                      '${_restored!.focusVerses} ayat penting.',
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
