import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:sqflite/sqflite.dart';

import '../../data/audio/qari_profiles.dart';
import '../../data/audio/surah_download_manager.dart';
import '../../data/repositories/settings_repository_impl.dart';
import '../../domain/entities/settings_model.dart';
import '../../domain/entities/tajwid_law_config.dart';
import '../l10n/qflow_l10n.dart';
import '../navigation/qflow_route.dart';
import '../theme/qflow_theme.dart';
import '../widgets/quran_study_widgets.dart' show QFlowArabicTypography;
import '../widgets/settings_tile.dart';
import 'backup_restore_screen.dart';
import 'import_export_screen.dart';
import 'stats_screen.dart';

class SettingsScreen extends StatefulWidget {
  final Database? db;
  final ValueListenable<SettingsModel>? settingsListenable;
  final ValueChanged<SettingsModel>? onSettingsChanged;
  final VoidCallback? onDataRestored;
  final VoidCallback? onOpenStats;

  /// Manajer unduhan audio yang dibagi dengan halaman Quran; bila null layar
  /// membuat instance sendiri (mis. rute Setelan mandiri).
  final SurahDownloadManager? downloadManager;

  const SettingsScreen({
    super.key,
    this.db,
    this.settingsListenable,
    this.onSettingsChanged,
    this.onDataRestored,
    this.onOpenStats,
    this.downloadManager,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late Future<SettingsModel> _future;
  late Future<String> _deviceTierFuture;
  double? _arabicPreview;
  double? _translationPreview;

  /// Model terakhir yang sudah dikonfirmasi (dari storage atau hasil simpan).
  /// Menjadi basis penggabungan agar perubahan cepat berturut-turut tidak
  /// saling menimpa dengan snapshot `before` yang sudah basi.
  SettingsModel? _lastKnown;

  /// Semua penulisan preferensi dijalankan berurutan. Tanpa ini, dua toggle
  /// cepat bisa selesai tidak berurutan sehingga nilai akhir di DB/UI bukan
  /// ketukan terakhir.
  Future<void> _saveQueue = Future<void>.value();

  late final SurahDownloadManager _downloads;
  late final bool _ownsDownloads;

  @override
  void initState() {
    super.initState();
    widget.settingsListenable?.addListener(_onExternalSettingsChanged);
    _ownsDownloads = widget.downloadManager == null;
    _downloads = widget.downloadManager ?? SurahDownloadManager();
    _downloads.addListener(_onDownloadsChanged);
    unawaited(_downloads.loadIndex());
    _future = _loadSettings();
    _deviceTierFuture = _loadDeviceTier();
  }

  void _onDownloadsChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    widget.settingsListenable?.removeListener(_onExternalSettingsChanged);
    _downloads.removeListener(_onDownloadsChanged);
    if (_ownsDownloads) {
      _downloads.dispose();
    }
    super.dispose();
  }

  void _onExternalSettingsChanged() {
    final SettingsModel? next = widget.settingsListenable?.value;
    if (next == null || !mounted || identical(next, _lastKnown)) {
      return;
    }
    _lastKnown = next;
    setState(() {
      _future = Future<SettingsModel>.value(next);
    });
  }

  Future<SettingsModel> _loadSettings() async {
    final Database? db = widget.db;
    if (db == null) {
      return _lastKnown ?? const SettingsModel();
    }
    try {
      final SettingsModel loaded = await SettingsRepositoryImpl(db)
          .getSettings(SettingsRepositoryImpl.defaultUserId);
      _lastKnown = loaded;
      return loaded;
    } catch (_) {
      // Storage rusak/tidak terbaca tidak boleh menjatuhkan layar: pakai
      // snapshot terakhir yang diketahui, atau default model.
      return _lastKnown ?? const SettingsModel();
    }
  }

  Future<void> _enqueueSave(Future<void> Function() task) {
    final Future<void> next = _saveQueue.then((_) => task());
    // Rantai tidak boleh berhenti karena satu kegagalan; error ditangani di
    // dalam task (snackbar + state tetap konsisten).
    _saveQueue = next.catchError((Object _) {});
    return next;
  }

  Future<String> _loadDeviceTier() async {
    final Database? db = widget.db;
    if (db == null) {
      return 'Unknown';
    }
    final List<Map<String, Object?>> rows = await db.query(
      'users',
      columns: const <String>['device_tier'],
      where: 'id = ?',
      whereArgs: const <Object?>[SettingsRepositoryImpl.defaultUserId],
      limit: 1,
    );
    if (rows.isEmpty) {
      return 'Unknown';
    }
    return rows.first['device_tier'] as String? ?? 'Unknown';
  }

  Future<void> _applySetting({
    required String key,
    required dynamic value,
    required SettingsModel before,
  }) {
    return _enqueueSave(() async {
      final Database? db = widget.db;
      final SettingsModel base = _lastKnown ?? before;
      if (db == null) {
        final SettingsModel updated = _updateLocal(key, value, base);
        widget.onSettingsChanged?.call(updated);
        return;
      }

      try {
        await SettingsRepositoryImpl(db)
            .updateSetting(SettingsRepositoryImpl.defaultUserId, key, value);
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed to save $key: $e')));
        return;
      }

      final SettingsModel updated = _updateLocal(key, value, base);
      widget.onSettingsChanged?.call(updated);
    });
  }

  SettingsModel _updateLocal(String key, dynamic value, SettingsModel before) {
    SettingsModel next;
    switch (key) {
      case 'languageCode':
        next = before.copyWith(languageCode: value as String);
        break;
      case 'themeMode':
        next = before.copyWith(
          themeMode: value as String,
          // Tema kanvas Model 6 mengikuti pilihan tema aplikasi agar kedua
          // kontrol tidak pernah saling bertentangan.
          model6ThemeMode: value == 'dark' ? 'dark' : 'light',
        );
        break;
      case 'fsrsTargetRetention':
        next = before.copyWith(fsrsTargetRetention: (value as num).toDouble());
        break;
      case 'fsrsMaxStability':
        next = before.copyWith(fsrsMaxStability: (value as num).toDouble());
        break;
      case 'audioAutoplay':
        next = before.copyWith(audioAutoplay: value as bool);
        break;
      case 'audioRecordingBitrate':
        next = before.copyWith(audioRecordingBitrate: (value as num).toInt());
        break;
      case 'audioWaveformDisplay':
        next = before.copyWith(audioWaveformDisplay: value as bool);
        break;
      case 'showTranslation':
        next = before.copyWith(showTranslation: value as bool);
        break;
      case 'smoothCenterScroll':
        next = before.copyWith(smoothCenterScroll: value as bool);
        break;
      case 'hideArabicFontControls':
        next = before.copyWith(hideArabicFontControls: value as bool);
        break;
      case 'hideSecondaryShortcuts':
        next = before.copyWith(hideSecondaryShortcuts: value as bool);
        break;
      case 'calmMushafMode':
        next = before.copyWith(calmMushafMode: value as bool);
        break;
      case 'arabicFontSize':
        next = before.copyWith(arabicFontSize: (value as num).toDouble());
        break;
      case 'translationFontSize':
        next = before.copyWith(translationFontSize: (value as num).toDouble());
        break;
      case 'qariId':
        next = before.copyWith(qariId: value as String);
        break;
      case 'model6ThemeMode':
        final String mode = value as String;
        next = before.copyWith(model6ThemeMode: mode, themeMode: mode);
        break;
      case 'tajwidLawToggles':
        next = before.copyWith(
          tajwidLawToggles: Map<String, bool>.from(value as Map),
        );
        break;
      default:
        next = before;
    }
    _lastKnown = next;
    if (mounted) {
      setState(() {
        _future = Future<SettingsModel>.value(next);
      });
    }
    return next;
  }

  Future<void> _applyAudioSettings(
    SettingsModel before,
    _AudioSettingsResult draft,
  ) {
    return _enqueueSave(() async {
      final SettingsModel base = _lastKnown ?? before;
      final SettingsModel next = base.copyWith(
        audioAutoplay: draft.audioAutoplay,
        audioRecordingBitrate: draft.audioRecordingBitrate,
        audioWaveformDisplay: draft.audioWaveformDisplay,
      );

      final Database? db = widget.db;
      if (db != null) {
        final SettingsRepositoryImpl repo = SettingsRepositoryImpl(db);
        try {
          if (draft.audioAutoplay != base.audioAutoplay) {
            await repo.updateSetting(
              SettingsRepositoryImpl.defaultUserId,
              'audioAutoplay',
              draft.audioAutoplay,
            );
          }
          if (draft.audioRecordingBitrate != base.audioRecordingBitrate) {
            await repo.updateSetting(
              SettingsRepositoryImpl.defaultUserId,
              'audioRecordingBitrate',
              draft.audioRecordingBitrate,
            );
          }
          if (draft.audioWaveformDisplay != base.audioWaveformDisplay) {
            await repo.updateSetting(
              SettingsRepositoryImpl.defaultUserId,
              'audioWaveformDisplay',
              draft.audioWaveformDisplay,
            );
          }
        } catch (e) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to save audio settings: $e')),
          );
          return;
        }
      }

      _lastKnown = next;
      if (mounted) {
        setState(() {
          _future = Future<SettingsModel>.value(next);
        });
        widget.onSettingsChanged?.call(next);
      }
    });
  }

  // ─── Modal-G: Language ───────────────────────────────────────────────────
  Future<void> _showLanguageModal(SettingsModel settings) async {
    final String? selected = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) =>
          _LanguageModalDialog(current: settings.languageCode),
    );
    if (selected != null && selected != settings.languageCode) {
      await _applySetting(
        key: 'languageCode',
        value: selected,
        before: settings,
      );
    }
  }

  // ─── Modal-H: Theme ──────────────────────────────────────────────────────
  Future<void> _showThemeModal(SettingsModel settings) async {
    final String? selected = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) =>
          _ThemeModalDialog(current: settings.themeMode),
    );
    if (selected != null && selected != settings.themeMode) {
      await _applySetting(key: 'themeMode', value: selected, before: settings);
    }
  }

  // ─── Modal-J: Audio Settings ─────────────────────────────────────────────
  Future<void> _showAudioSettingsModal(SettingsModel settings) async {
    final _AudioSettingsResult? result = await showDialog<_AudioSettingsResult>(
      context: context,
      builder: (BuildContext dialogContext) => _AudioSettingsModalDialog(
        audioAutoplay: settings.audioAutoplay,
        audioRecordingBitrate: settings.audioRecordingBitrate,
        audioWaveformDisplay: settings.audioWaveformDisplay,
      ),
    );
    if (result == null) {
      return;
    }
    await _applyAudioSettings(settings, result);
  }

  // ─── Modal-I: FSRS Settings (V1.1 placeholder) ───────────────────────────
  Future<void> _showFsrsModal(SettingsModel settings) async {
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) =>
          _FsrsModalDialog(settings: settings),
    );
  }

  Future<void> _showAbout() async {
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('About Q-Flow'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Q-Flow 1.0.0 · offline-first'),
            SizedBox(height: 10),
            Text(
              'Ruang belajar Al-Qur’an tanpa login. Progres, deck, dan '
              'preferensi tersimpan di perangkat dan dapat dipindahkan '
              'lewat Backup & Restore.',
              style: TextStyle(height: 1.5),
            ),
            SizedBox(height: 10),
            Text(
              'Tahap ini memakai korpus sampel Juz 1 & Juz 30. Struktur '
              'sudah siap menerima korpus penuh.',
              style: TextStyle(fontSize: 12, height: 1.45),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  void _openImportExport() {
    Navigator.of(context).push(
      QFlowPageRoute<void>(builder: (_) => ImportExportScreen(db: widget.db)),
    );
  }

  Future<void> _openBackupRestore() async {
    await Navigator.of(context).push(
      QFlowPageRoute<void>(
        builder: (_) => BackupRestoreScreen(
          db: widget.db,
          onRestored: widget.onDataRestored,
        ),
      ),
    );
    if (!mounted) {
      return;
    }
    // Tunggu penulisan yang masih berjalan agar restore tidak disusul nilai
    // preferensi lama dari antrean save.
    await _saveQueue;
    if (!mounted) {
      return;
    }
    final SettingsModel loaded = await _loadSettings();
    if (!mounted) {
      return;
    }
    setState(() => _future = Future<SettingsModel>.value(loaded));
    widget.onSettingsChanged?.call(loaded);
  }

  static String _tierLabel(String tier) {
    switch (tier) {
      case 'T1':
        return 'T1 · Flagship';
      case 'T2':
        return 'T2 · Mid-Range';
      case 'T3':
        return 'T3 · Budget';
      default:
        return tier;
    }
  }

  static String _fsrsSubtitle(SettingsModel s, QFlowL10n l10n) {
    final int retention = (s.fsrsTargetRetention * 100).round();
    return l10n.settingsScheduleSubtitle(retention, s.fsrsMaxStability.round());
  }

  static String _audioSubtitle(SettingsModel s) {
    return '${s.audioRecordingBitrate} kbps · '
        'Autoplay ${s.audioAutoplay ? 'on' : 'off'} · '
        'Waveform ${s.audioWaveformDisplay ? 'on' : 'off'}';
  }

  static String _estimatedSizeLabel(int kbps) {
    final double bytes = (kbps * 1000 / 8) * (5 * 60);
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / 1024).toStringAsFixed(0)} KB';
  }

  // ─── Model 6: Qari, 10 Hukum Tajwid, Tema Kanvas ─────────────────

  Widget _buildQariSection(SettingsModel settings) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.record_voice_over_outlined,
                size: 18,
                color: scheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  QFlowL10n.of(context).qariSectionTitle,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            QFlowL10n.of(context).qariSectionDesc,
            style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              for (final QariProfile profile in QariProfiles.official)
                ChoiceChip(
                  key: ValueKey<String>('settings-qari-${profile.id}'),
                  label: Text(
                    profile.name,
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  selected: settings.qariId == profile.id,
                  onSelected: (bool selected) {
                    if (!selected) return;
                    _applySetting(
                      key: 'qariId',
                      value: profile.id,
                      before: settings,
                    );
                  },
                ),
            ],
          ),
          const SizedBox(height: 6),
          SwitchListTile(
            key: const ValueKey<String>('settings-translation-switch'),
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(
              QFlowL10n.of(context).showTranslationTitle,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Text(
              QFlowL10n.of(context).showTranslationDesc,
              style: const TextStyle(fontSize: 11.5),
            ),
            value: settings.showTranslation,
            onChanged: (bool value) => _applySetting(
              key: 'showTranslation',
              value: value,
              before: settings,
            ),
          ),
          SwitchListTile(
            key: const ValueKey<String>('settings-smooth-center-scroll'),
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(
              QFlowL10n.of(context).smoothCenterScrollTitle,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Text(
              QFlowL10n.of(context).smoothCenterScrollDesc,
              style: const TextStyle(fontSize: 11.5),
            ),
            value: settings.smoothCenterScroll,
            onChanged: (bool value) => _applySetting(
              key: 'smoothCenterScroll',
              value: value,
              before: settings,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReadingVisibilitySection(SettingsModel settings) {
    final QFlowL10n l10n = QFlowL10n.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SwitchListTile(
            key: const ValueKey<String>('settings-hide-font-controls'),
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(
              l10n.hideArabicFontControlsTitle,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Text(
              l10n.hideArabicFontControlsDesc,
              style: const TextStyle(fontSize: 11.5),
            ),
            value: settings.hideArabicFontControls,
            onChanged: (bool value) => _applySetting(
              key: 'hideArabicFontControls',
              value: value,
              before: settings,
            ),
          ),
          SwitchListTile(
            key: const ValueKey<String>('settings-hide-secondary-shortcuts'),
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(
              l10n.hideSecondaryShortcutsTitle,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Text(
              l10n.hideSecondaryShortcutsDesc,
              style: const TextStyle(fontSize: 11.5),
            ),
            value: settings.hideSecondaryShortcuts,
            onChanged: (bool value) => _applySetting(
              key: 'hideSecondaryShortcuts',
              value: value,
              before: settings,
            ),
          ),
          SwitchListTile(
            key: const ValueKey<String>('settings-calm-mushaf'),
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(
              l10n.calmMushafTitle,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Text(
              l10n.calmMushafDesc,
              style: const TextStyle(fontSize: 11.5),
            ),
            value: settings.calmMushafMode,
            onChanged: (bool value) => _applySetting(
              key: 'calmMushafMode',
              value: value,
              before: settings,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDownloadsSection() {
    final QFlowL10n l10n = QFlowL10n.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final List<SurahDownloadSummary> summaries = _downloads.summaries();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.download_for_offline_outlined,
                size: 18,
                color: scheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.audioOfflineTitle,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            l10n.audioOfflineDesc,
            style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 6),
          if (!_downloads.isSupported)
            Text(
              l10n.audioOfflineUnsupported,
              key: const ValueKey<String>('settings-downloads-unsupported'),
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            )
          else if (summaries.isEmpty)
            Text(
              l10n.audioOfflineEmpty,
              key: const ValueKey<String>('settings-downloads-empty'),
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            )
          else
            for (final QariProfile profile in QariProfiles.official)
              ..._buildQariDownloads(profile, summaries, l10n, scheme),
        ],
      ),
    );
  }

  List<Widget> _buildQariDownloads(
    QariProfile profile,
    List<SurahDownloadSummary> summaries,
    QFlowL10n l10n,
    ColorScheme scheme,
  ) {
    final List<SurahDownloadSummary> mine = summaries
        .where((SurahDownloadSummary s) => s.qariId == profile.id)
        .toList(growable: false);
    if (mine.isEmpty) {
      return const <Widget>[];
    }
    int bytes = 0;
    for (final SurahDownloadSummary summary in mine) {
      bytes += summary.bytes;
    }
    return <Widget>[
      const SizedBox(height: 4),
      Row(
        children: <Widget>[
          Expanded(
            child: Text(
              profile.name,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Text(
            _formatBytes(bytes),
            style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
          ),
          IconButton(
            key: ValueKey<String>('settings-download-delete-all-${profile.id}'),
            tooltip: l10n.audioOfflineDeleteAll,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.delete_sweep_outlined, size: 18),
            onPressed: () => _deleteQariDownloads(profile, l10n),
          ),
        ],
      ),
      for (final SurahDownloadSummary summary in mine)
        ListTile(
          key: ValueKey<String>(
            'settings-download-surah-${summary.qariId}-${summary.surahNumber}',
          ),
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.audiotrack_outlined, size: 18),
          title: Text(
            'QS. ${summary.surahNumber}',
            style: const TextStyle(fontSize: 12.5),
          ),
          subtitle: Text(
            l10n.audioOfflineSummary(
              summary.ayahCount,
              _formatBytes(summary.bytes),
            ),
            style: const TextStyle(fontSize: 11),
          ),
          trailing: IconButton(
            key: ValueKey<String>(
              'settings-download-delete-${summary.qariId}-${summary.surahNumber}',
            ),
            tooltip: l10n.audioOfflineDelete,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.delete_outline, size: 18),
            onPressed: () => unawaited(
              _downloads.deleteSurah(summary.qariId, summary.surahNumber),
            ),
          ),
        ),
    ];
  }

  Future<void> _deleteQariDownloads(QariProfile profile, QFlowL10n l10n) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        content: Text(l10n.audioOfflineDeleteAllConfirm),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.downloadCancel),
          ),
          FilledButton(
            key: const ValueKey<String>('settings-download-delete-all-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.audioOfflineDeleteAll),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _downloads.deleteQari(profile.id);
    }
  }

  static String _formatBytes(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    }
    final double kb = bytes / 1024;
    if (kb < 1024) {
      return '${kb.toStringAsFixed(0)} KB';
    }
    return '${(kb / 1024).toStringAsFixed(1)} MB';
  }

  Widget _buildTajwidLawsSection(SettingsModel settings) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    int active = 0;
    for (final TajwidLawConfig law in TajwidLawConfig.all) {
      if (settings.tajwidLawToggles[law.key] ?? true) {
        active++;
      }
    }
    final QFlowL10n l10n = QFlowL10n.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  l10n.tajwidLawsTitle,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  l10n.lawsActiveBadge(active),
                  key: const ValueKey<String>('settings-law-badge'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: scheme.secondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          SwitchListTile(
            key: const ValueKey<String>('settings-tajwid-master'),
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(
              l10n.masterTajwidTitle,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Text(
              l10n.masterTajwidDesc,
              style: const TextStyle(fontSize: 11.5),
            ),
            value: active > 0,
            onChanged: (bool value) =>
                _applyLawToggles(settings, <String, bool>{
                  for (final TajwidLawConfig law in TajwidLawConfig.all)
                    law.key: value,
                }),
          ),
          const SizedBox(height: 2),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              OutlinedButton(
                key: const ValueKey<String>('settings-laws-all-on'),
                onPressed: () => _applyLawToggles(settings, <String, bool>{
                  for (final TajwidLawConfig law in TajwidLawConfig.all)
                    law.key: true,
                }),
                child: Text(l10n.enableAllLaws),
              ),
              OutlinedButton(
                key: const ValueKey<String>('settings-laws-all-off'),
                onPressed: () => _applyLawToggles(settings, <String, bool>{
                  for (final TajwidLawConfig law in TajwidLawConfig.all)
                    law.key: false,
                }),
                child: Text(l10n.disableAllLaws),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final TajwidLawConfig law in TajwidLawConfig.all)
            SwitchListTile(
              key: ValueKey<String>('settings-law-${law.key}'),
              contentPadding: EdgeInsets.zero,
              dense: true,
              secondary: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: isDark ? law.colorDark : law.colorLight,
                  shape: BoxShape.circle,
                ),
              ),
              title: Text(
                l10n.tajwidLawTitle(law.key),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                l10n.tajwidLawTip(law.key),
                style: const TextStyle(fontSize: 11, height: 1.35),
              ),
              value: settings.tajwidLawToggles[law.key] ?? true,
              onChanged: (bool value) => _applyLawToggles(
                settings,
                <String, bool>{...settings.tajwidLawToggles, law.key: value},
              ),
            ),
        ],
      ),
    );
  }

  void _applyLawToggles(SettingsModel before, Map<String, bool> toggles) {
    _applySetting(key: 'tajwidLawToggles', value: toggles, before: before);
  }

  Widget _buildCanvasThemeSection(SettingsModel settings) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.palette_outlined, size: 18, color: scheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  QFlowL10n.of(context).canvasThemeTitle,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              ChoiceChip(
                key: const ValueKey<String>('settings-theme-light'),
                label: const Text('Sunlit Sand'),
                selected: settings.model6ThemeMode == 'light',
                onSelected: (bool selected) {
                  if (!selected) return;
                  _applySetting(
                    key: 'model6ThemeMode',
                    value: 'light',
                    before: settings,
                  );
                },
              ),
              ChoiceChip(
                key: const ValueKey<String>('settings-theme-dark'),
                label: const Text('Basalt Night'),
                selected: settings.model6ThemeMode == 'dark',
                onSelected: (bool selected) {
                  if (!selected) return;
                  _applySetting(
                    key: 'model6ThemeMode',
                    value: 'dark',
                    before: settings,
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FutureBuilder<SettingsModel>(
        future: _future,
        builder: (BuildContext context, AsyncSnapshot<SettingsModel> snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final SettingsModel settings = snapshot.data ?? const SettingsModel();
          final QFlowL10n l10n = QFlowL10n.of(context);
          final double activeArabicSize =
              _arabicPreview ?? settings.arabicFontSize;
          return ListView(
            padding: const EdgeInsets.only(bottom: 96),
            scrollCacheExtent: const ScrollCacheExtent.pixels(0),
            children: <Widget>[
              _SectionHeader(l10n.settingsAppearanceHeader),
              SettingsTile(
                icon: Icons.language,
                title: l10n.settingsLanguageTitle,
                subtitle: settings.languageCode,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showLanguageModal(settings),
              ),
              SettingsTile(
                icon: Icons.palette_outlined,
                title: l10n.settingsThemeTitle,
                subtitle: settings.themeMode,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showThemeModal(settings),
              ),
              const Divider(),
              _SectionHeader(l10n.settingsStudyHeader),
              SettingsTile(
                icon: Icons.tune,
                title: l10n.settingsFsrsTitle,
                subtitle: _fsrsSubtitle(settings, l10n),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showFsrsModal(settings),
              ),
              const Divider(),
              const Divider(),
              _SectionHeader(l10n.settingsAudioHeader),
              SettingsTile(
                icon: Icons.settings_input_antenna,
                title: l10n.settingsAudioTitle,
                subtitle: _audioSubtitle(settings),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showAudioSettingsModal(settings),
              ),
              _SectionHeader(l10n.settingsStudyDisplayHeader),
              Card(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Wrap(
                        spacing: 10,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              const Icon(Icons.translate, size: 20),
                              const SizedBox(width: 10),
                              Flexible(
                                child: Text(l10n.settingsShowTranslationShort),
                              ),
                            ],
                          ),
                          SegmentedButton<bool>(
                            segments: <ButtonSegment<bool>>[
                              ButtonSegment<bool>(
                                value: true,
                                label: Text(l10n.settingsShowLabel),
                              ),
                              ButtonSegment<bool>(
                                value: false,
                                label: Text(l10n.settingsHideLabel),
                              ),
                            ],
                            selected: <bool>{settings.showTranslation},
                            showSelectedIcon: false,
                            onSelectionChanged: (Set<bool> value) {
                              _applySetting(
                                key: 'showTranslation',
                                value: value.first,
                                before: settings,
                              );
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.settingsShowTranslationHint,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(child: Text(l10n.settingsArabicFontSize)),
                        IconButton(
                          key: const ValueKey<String>(
                            'settings-arabic-font-minus',
                          ),
                          tooltip: l10n.shrinkArabicTooltip,
                          onPressed:
                              activeArabicSize <=
                                  SettingsModel.defaultArabicFontSizeMin
                              ? null
                              : () {
                                  final double next = (activeArabicSize - 2)
                                      .clamp(
                                        SettingsModel.defaultArabicFontSizeMin,
                                        SettingsModel.defaultArabicFontSizeMax,
                                      );
                                  setState(() => _arabicPreview = null);
                                  _applySetting(
                                    key: 'arabicFontSize',
                                    value: next,
                                    before: settings,
                                  );
                                },
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        Text(
                          '${activeArabicSize.round()} px',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                        IconButton(
                          key: const ValueKey<String>(
                            'settings-arabic-font-plus',
                          ),
                          tooltip: l10n.comfortEyesTooltip,
                          onPressed:
                              activeArabicSize >=
                                  SettingsModel.defaultArabicFontSizeMax
                              ? null
                              : () {
                                  final double next = (activeArabicSize + 2)
                                      .clamp(
                                        SettingsModel.defaultArabicFontSizeMin,
                                        SettingsModel.defaultArabicFontSizeMax,
                                      );
                                  setState(() => _arabicPreview = null);
                                  _applySetting(
                                    key: 'arabicFontSize',
                                    value: next,
                                    before: settings,
                                  );
                                },
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ],
                    ),
                    Slider(
                      key: const ValueKey<String>(
                        'settings-arabic-font-slider',
                      ),
                      value: activeArabicSize,
                      min: SettingsModel.defaultArabicFontSizeMin,
                      max: SettingsModel.defaultArabicFontSizeMax,
                      divisions: 18,
                      label: '${activeArabicSize.round()} px',
                      onChanged: (double value) {
                        setState(() => _arabicPreview = value);
                      },
                      onChangeEnd: (double value) {
                        _applySetting(
                          key: 'arabicFontSize',
                          value: value,
                          before: settings,
                        );
                        setState(() => _arabicPreview = null);
                      },
                    ),
                    Container(
                      key: const ValueKey<String>('settings-arabic-preview'),
                      width: double.infinity,
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
                        textAlign: TextAlign.right,
                        textDirection: TextDirection.rtl,
                        style: QFlowArabicTypography.style(
                          fontSize: activeArabicSize,
                          height: 1.9,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),
                    Row(
                      children: <Widget>[
                        Expanded(child: Text(l10n.settingsTranslationFontSize)),
                        Text(
                          '${(_translationPreview ?? settings.translationFontSize).round()} px',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value:
                          _translationPreview ?? settings.translationFontSize,
                      min: 12,
                      max: 20,
                      divisions: 8,
                      label:
                          '${(_translationPreview ?? settings.translationFontSize).round()} px',
                      onChanged: (double value) {
                        setState(() => _translationPreview = value);
                      },
                      onChangeEnd: (double value) {
                        _applySetting(
                          key: 'translationFontSize',
                          value: value,
                          before: settings,
                        );
                        setState(() => _translationPreview = null);
                      },
                    ),
                  ],
                ),
              ),
              const Divider(),
              _SectionHeader(l10n.settingsModel6Header),
              _buildQariSection(settings),
              _buildReadingVisibilitySection(settings),
              _buildDownloadsSection(),
              _buildTajwidLawsSection(settings),
              _buildCanvasThemeSection(settings),
              const Divider(),
              _SectionHeader(l10n.settingsDeviceInfoHeader),
              FutureBuilder<String>(
                future: _deviceTierFuture,
                builder:
                    (BuildContext context, AsyncSnapshot<String> snapshot) {
                      final String tier = snapshot.data ?? '...';
                      return SettingsTile(
                        icon: Icons.devices,
                        title: l10n.settingsDeviceTierTitle,
                        subtitle: _tierLabel(tier),
                        trailing: const Icon(Icons.lock_outline),
                      );
                    },
              ),
              const Divider(),
              _SectionHeader(l10n.settingsActionsHeader),
              SettingsTile(
                icon: Icons.upload_file,
                title: l10n.settingsExportDeck,
                trailing: const Icon(Icons.chevron_right),
                onTap: _openImportExport,
              ),
              SettingsTile(
                icon: Icons.download,
                title: l10n.settingsImportDeck,
                trailing: const Icon(Icons.chevron_right),
                onTap: _openImportExport,
              ),
              SettingsTile(
                key: const ValueKey<String>('settings-stats-tile'),
                icon: Icons.insights_outlined,
                title: l10n.settingsStatsTitle,
                subtitle: l10n.settingsStatsSubtitle,
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  final VoidCallback? openStats = widget.onOpenStats;
                  if (openStats != null) {
                    openStats();
                    return;
                  }
                  Navigator.of(context).push(
                    QFlowPageRoute<void>(
                      builder: (_) => StatsScreen(db: widget.db),
                    ),
                  );
                },
              ),
              SettingsTile(
                icon: Icons.info_outline,
                title: l10n.settingsAboutTitle,
                trailing: const Icon(Icons.chevron_right),
                onTap: _showAbout,
              ),
              SettingsTile(
                icon: Icons.backup_outlined,
                title: l10n.settingsBackupTitle,
                subtitle: l10n.settingsBackupSubtitle,
                trailing: const Icon(Icons.chevron_right),
                onTap: _openBackupRestore,
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Result draft untuk Modal-J (Audio Settings).
class _AudioSettingsResult {
  final bool audioAutoplay;
  final int audioRecordingBitrate;
  final bool audioWaveformDisplay;

  const _AudioSettingsResult({
    required this.audioAutoplay,
    required this.audioRecordingBitrate,
    required this.audioWaveformDisplay,
  });
}

// ─── Modal-G: Language ─────────────────────────────────────────────────────
class _LanguageModalDialog extends StatefulWidget {
  final String current;

  const _LanguageModalDialog({required this.current});

  @override
  State<_LanguageModalDialog> createState() => _LanguageModalDialogState();
}

class _LanguageModalDialogState extends State<_LanguageModalDialog> {
  static const List<({String code, String label, String sample})> _options =
      <({String code, String label, String sample})>[
        (
          code: 'id',
          label: 'Bahasa Indonesia',
          sample: 'Selamat datang di Q-Flow. Mari hafal Al-Quran.',
        ),
        (
          code: 'en',
          label: 'English',
          sample: 'Welcome to Q-Flow. Let us memorize the Quran.',
        ),
        (
          code: 'ar',
          label: 'العربية',
          sample: 'مرحباً بك في كيو-فلو. لِنبدأ حفظ القرآن',
        ),
      ];

  late String _draft = widget.current;

  @override
  Widget build(BuildContext context) {
    final bool changed = _draft != widget.current;
    final String sample = _options
        .firstWhere((option) => option.code == _draft)
        .sample;

    return AlertDialog(
      title: const Text('Language'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (final ({String code, String label, String sample}) option
                in _options)
              RadioGroup<String>(
                groupValue: _draft,
                onChanged: (String? value) {
                  if (value != null) {
                    setState(() => _draft = value);
                  }
                },
                child: RadioListTile<String>(
                  title: Text(option.label),
                  value: option.code,
                ),
              ),
            const Divider(),
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'Preview',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                sample,
                style: const TextStyle(fontSize: 15, height: 1.4),
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: changed ? () => Navigator.of(context).pop(_draft) : null,
          child: const Text('Save'),
        ),
      ],
    );
  }
}

// ─── Modal-H: Theme ────────────────────────────────────────────────────────
class _ThemeModalDialog extends StatefulWidget {
  final String current;

  const _ThemeModalDialog({required this.current});

  @override
  State<_ThemeModalDialog> createState() => _ThemeModalDialogState();
}

class _ThemeModalDialogState extends State<_ThemeModalDialog> {
  static const List<({String value, String label})> _options =
      <({String value, String label})>[
        (value: 'light', label: 'Light'),
        (value: 'dark', label: 'Dark'),
        (value: 'auto', label: 'Auto (system)'),
      ];

  late String _draft = widget.current;

  Brightness _resolveBrightness(BuildContext context) {
    if (_draft == 'dark') {
      return Brightness.dark;
    }
    if (_draft == 'light') {
      return Brightness.light;
    }
    return MediaQuery.platformBrightnessOf(context);
  }

  @override
  Widget build(BuildContext context) {
    final bool changed = _draft != widget.current;

    return AlertDialog(
      title: const Text('Theme'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (final ({String value, String label}) option in _options)
              RadioGroup<String>(
                groupValue: _draft,
                onChanged: (String? value) {
                  if (value != null) {
                    setState(() => _draft = value);
                  }
                },
                child: RadioListTile<String>(
                  title: Text(option.label),
                  value: option.value,
                ),
              ),
            const Divider(),
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'Preview',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            _ThemeMockup(brightness: _resolveBrightness(context)),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: changed ? () => Navigator.of(context).pop(_draft) : null,
          child: const Text('Save'),
        ),
      ],
    );
  }
}

/// Mini mockup layar (appbar + kartu daftar) dalam [Theme] yang dipilih.
class _ThemeMockup extends StatelessWidget {
  final Brightness brightness;

  const _ThemeMockup({required this.brightness});

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = ColorScheme.fromSeed(
      seedColor: Colors.deepPurple,
      brightness: brightness,
    );
    final Color surface = scheme.surface;
    final Color onSurface = scheme.onSurface;
    final Color muted = scheme.onSurfaceVariant;
    final Color primary = scheme.primary;
    final Color outline = scheme.outlineVariant;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: outline),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            height: 28,
            width: double.infinity,
            decoration: BoxDecoration(
              color: primary,
              borderRadius: BorderRadius.circular(
                QFlowTheme.concentricRadius(14, 12, minRadius: 6),
              ),
            ),
            child: Row(
              children: <Widget>[
                const SizedBox(width: 8),
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: scheme.onPrimary,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(
                    color: scheme.onPrimary.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          for (int i = 0; i < 2; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Container(
                          width: double.infinity,
                          height: 5,
                          decoration: BoxDecoration(
                            color: onSurface.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: 90,
                          height: 4,
                          decoration: BoxDecoration(
                            color: muted.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ─── Modal-J: Audio Settings ───────────────────────────────────────────────
class _AudioSettingsModalDialog extends StatefulWidget {
  final bool audioAutoplay;
  final int audioRecordingBitrate;
  final bool audioWaveformDisplay;

  const _AudioSettingsModalDialog({
    required this.audioAutoplay,
    required this.audioRecordingBitrate,
    required this.audioWaveformDisplay,
  });

  @override
  State<_AudioSettingsModalDialog> createState() =>
      _AudioSettingsModalDialogState();
}

class _AudioSettingsModalDialogState extends State<_AudioSettingsModalDialog> {
  static const List<int> _bitrates = <int>[32, 64, 96, 128];

  late bool _autoplay = widget.audioAutoplay;
  late int _bitrate = widget.audioRecordingBitrate;
  late bool _waveform = widget.audioWaveformDisplay;

  bool get _changed =>
      _autoplay != widget.audioAutoplay ||
      _bitrate != widget.audioRecordingBitrate ||
      _waveform != widget.audioWaveformDisplay;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Audio Settings'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Autoplay Qari'),
              subtitle: const Text('Play qari audio automatically'),
              value: _autoplay,
              onChanged: (bool value) => setState(() => _autoplay = value),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.speed),
              title: const Text('Recording Bitrate'),
              trailing: DropdownButton<int>(
                value: _bitrate,
                items: <DropdownMenuItem<int>>[
                  for (final int rate in _bitrates)
                    DropdownMenuItem<int>(
                      value: rate,
                      child: Text('$rate kbps'),
                    ),
                ],
                onChanged: (int? value) {
                  if (value != null) {
                    setState(() => _bitrate = value);
                  }
                },
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Waveform Display'),
              subtitle: const Text('Show waveform while recording'),
              value: _waveform,
              onChanged: (bool value) => setState(() => _waveform = value),
            ),
            const Divider(),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Estimated file size (5 min recording)',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${_SettingsScreenState._estimatedSizeLabel(_bitrate)} '
                    'at $_bitrate kbps',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Higher bitrates produce clearer audio but larger files.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _changed
              ? () => Navigator.of(context).pop(
                  _AudioSettingsResult(
                    audioAutoplay: _autoplay,
                    audioRecordingBitrate: _bitrate,
                    audioWaveformDisplay: _waveform,
                  ),
                )
              : null,
          child: const Text('Save'),
        ),
      ],
    );
  }
}

// ─── Modal-I: FSRS Settings (V1.1 placeholder) ─────────────────────────────
class _FsrsModalDialog extends StatelessWidget {
  final SettingsModel settings;

  const _FsrsModalDialog({required this.settings});

  @override
  Widget build(BuildContext context) {
    final QFlowL10n l10n = QFlowL10n.of(context);
    final int retention = (settings.fsrsTargetRetention * 100).round();
    final int maxStability = settings.fsrsMaxStability.round();
    final Color mutedColor = Theme.of(context).colorScheme.outline;

    return AlertDialog(
      title: Text(l10n.settingsFsrsTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(l10n.settingsFsrsDialogBody),
            const SizedBox(height: 16),
            Text(
              l10n.settingsCurrentReadonly,
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const SizedBox(height: 4),
            for (final (String label, String value) in <(String, String)>[
              (l10n.settingsTargetRetention, '$retention%'),
              (l10n.settingsMaxStability, l10n.settingsDays(maxStability)),
            ])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: <Widget>[
                    Icon(Icons.lock_outline, size: 18, color: mutedColor),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(label, style: TextStyle(color: mutedColor)),
                    ),
                    Text(value, style: TextStyle(color: mutedColor)),
                  ],
                ),
              ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.settingsOk),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String text;

  const _SectionHeader(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(letterSpacing: 1.1, fontWeight: FontWeight.bold),
      ),
    );
  }
}
