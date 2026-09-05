import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../data/repositories/settings_repository_impl.dart';
import '../../domain/entities/settings_model.dart';
import '../widgets/settings_tile.dart';

class SettingsScreen extends StatefulWidget {
  final Database? db;
  final ValueChanged<SettingsModel>? onSettingsChanged;

  const SettingsScreen({super.key, this.db, this.onSettingsChanged});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late Future<SettingsModel> _future;

  @override
  void initState() {
    super.initState();
    _future = _loadSettings();
  }

  Future<SettingsModel> _loadSettings() async {
    final Database? db = widget.db;
    if (db == null) {
      return const SettingsModel();
    }
    final SettingsRepositoryImpl repo = SettingsRepositoryImpl(db);
    return repo.getSettings(SettingsRepositoryImpl.defaultUserId);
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
  }) async {
    final Database? db = widget.db;
    if (db == null) {
      _updateLocal(key, value, before);
      return;
    }

    final SettingsRepositoryImpl repo = SettingsRepositoryImpl(db);
    try {
      await repo.updateSetting(SettingsRepositoryImpl.defaultUserId, key, value);
    } on Exception catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save $key: $e')),
      );
      return;
    }

    final SettingsModel updated = _updateLocal(key, value, before);
    widget.onSettingsChanged?.call(updated);
  }

  SettingsModel _updateLocal(
    String key,
    dynamic value,
    SettingsModel before,
  ) {
    SettingsModel next;
    switch (key) {
      case 'languageCode':
        next = before.copyWith(languageCode: value as String);
        break;
      case 'themeMode':
        next = before.copyWith(themeMode: value as String);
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
      default:
        next = before;
    }
    if (mounted) {
      setState(() {
        _future = Future<SettingsModel>.value(next);
      });
    }
    return next;
  }

  Future<void> _showComingSoon(String feature) async {
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(feature),
        content: const Text('Coming soon...'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<T?> _showChoiceModal<T>({
    required String title,
    required List<_ChoiceOption<T>> options,
    required T current,
  }) {
    return showDialog<T>(
      context: context,
      builder: (BuildContext dialogContext) {
        late T draft = current;
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setDraft) {
            return AlertDialog(
              title: Text(title),
              content: RadioGroup<T>(
                groupValue: draft,
                onChanged: (T? value) {
                  if (value != null) {
                    setDraft(() => draft = value);
                  }
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    for (final _ChoiceOption<T> option in options)
                      RadioListTile<T>(
                        title: Text(option.label),
                        value: option.value,
                      ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(draft),
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _showLanguageModal(SettingsModel settings) async {
    final String? selected = await _showChoiceModal<String>(
      title: 'Language',
      options: const <_ChoiceOption<String>>[
        _ChoiceOption<String>('id', 'Bahasa Indonesia'),
        _ChoiceOption<String>('en', 'English'),
        _ChoiceOption<String>('ar', 'العربية'),
      ],
      current: settings.languageCode,
    );
    if (selected != null && selected != settings.languageCode) {
      await _applySetting(
        key: 'languageCode',
        value: selected,
        before: settings,
      );
    }
  }

  Future<void> _showThemeModal(SettingsModel settings) async {
    final String? selected = await _showChoiceModal<String>(
      title: 'Theme',
      options: const <_ChoiceOption<String>>[
        _ChoiceOption<String>('light', 'Light'),
        _ChoiceOption<String>('dark', 'Dark'),
      ],
      current: settings.themeMode,
    );
    if (selected != null && selected != settings.themeMode) {
      await _applySetting(
        key: 'themeMode',
        value: selected,
        before: settings,
      );
    }
  }

  Future<void> _showRetentionModal(SettingsModel settings) async {
    final double? selected = await _showChoiceModal<double>(
      title: 'Target Retention',
      options: const <_ChoiceOption<double>>[
        _ChoiceOption<double>(0.70, '0.70'),
        _ChoiceOption<double>(0.80, '0.80'),
        _ChoiceOption<double>(0.90, '0.90'),
        _ChoiceOption<double>(0.95, '0.95'),
      ],
      current: settings.fsrsTargetRetention,
    );
    if (selected != null && selected != settings.fsrsTargetRetention) {
      await _applySetting(
        key: 'fsrsTargetRetention',
        value: selected,
        before: settings,
      );
    }
  }

  Future<void> _showMaxStabilityModal(SettingsModel settings) async {
    final double? selected = await _showChoiceModal<double>(
      title: 'Max Stability',
      options: const <_ChoiceOption<double>>[
        _ChoiceOption<double>(10.0, '10 days'),
        _ChoiceOption<double>(20.0, '20 days'),
        _ChoiceOption<double>(36.0, '36 days'),
        _ChoiceOption<double>(50.0, '50 days'),
      ],
      current: settings.fsrsMaxStability,
    );
    if (selected != null && selected != settings.fsrsMaxStability) {
      await _applySetting(
        key: 'fsrsMaxStability',
        value: selected,
        before: settings,
      );
    }
  }

  Future<void> _showBitrateModal(SettingsModel settings) async {
    final int? selected = await _showChoiceModal<int>(
      title: 'Recording Bitrate',
      options: const <_ChoiceOption<int>>[
        _ChoiceOption<int>(32, '32 kbps'),
        _ChoiceOption<int>(64, '64 kbps'),
        _ChoiceOption<int>(96, '96 kbps'),
        _ChoiceOption<int>(128, '128 kbps'),
      ],
      current: settings.audioRecordingBitrate,
    );
    if (selected != null && selected != settings.audioRecordingBitrate) {
      await _applySetting(
        key: 'audioRecordingBitrate',
        value: selected,
        before: settings,
      );
    }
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: FutureBuilder<SettingsModel>(
        future: _future,
        builder: (BuildContext context, AsyncSnapshot<SettingsModel> snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final SettingsModel settings = snapshot.data ?? const SettingsModel();
          return ListView(
            children: <Widget>[
              const _SectionHeader('APPEARANCE'),
              SettingsTile(
                icon: Icons.language,
                title: 'Language',
                subtitle: settings.languageCode,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showLanguageModal(settings),
              ),
              SettingsTile(
                icon: Icons.palette_outlined,
                title: 'Theme',
                subtitle: settings.themeMode,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showThemeModal(settings),
              ),
              const Divider(),
              const _SectionHeader('STUDY SETTINGS'),
              SettingsTile(
                icon: Icons.flag_outlined,
                title: 'Target Retention',
                subtitle: '${settings.fsrsTargetRetention}',
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showRetentionModal(settings),
              ),
              SettingsTile(
                icon: Icons.schedule,
                title: 'Max Stability',
                subtitle: '${settings.fsrsMaxStability} days',
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showMaxStabilityModal(settings),
              ),
              const Divider(),
              const _SectionHeader('AUDIO SETTINGS'),
              SettingsTile(
                icon: Icons.play_circle_outline,
                title: 'Autoplay Qari',
                subtitle: 'Play qari audio automatically',
                trailing: Switch(
                  value: settings.audioAutoplay,
                  onChanged: (bool value) {
                    _applySetting(
                      key: 'audioAutoplay',
                      value: value,
                      before: settings,
                    );
                  },
                ),
              ),
              SettingsTile(
                icon: Icons.speed,
                title: 'Recording Bitrate',
                subtitle: '${settings.audioRecordingBitrate} kbps',
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showBitrateModal(settings),
              ),
              SettingsTile(
                icon: Icons.graphic_eq,
                title: 'Waveform Display',
                subtitle: 'Show waveform while recording',
                trailing: Switch(
                  value: settings.audioWaveformDisplay,
                  onChanged: (bool value) {
                    _applySetting(
                      key: 'audioWaveformDisplay',
                      value: value,
                      before: settings,
                    );
                  },
                ),
              ),
              const Divider(),
              const _SectionHeader('DEVICE INFO'),
              FutureBuilder<String>(
                future: _loadDeviceTier(),
                builder:
                    (BuildContext context, AsyncSnapshot<String> snapshot) {
                  final String tier = snapshot.data ?? '...';
                  return SettingsTile(
                    icon: Icons.devices,
                    title: 'Device Tier',
                    subtitle: _tierLabel(tier),
                    trailing: const Icon(Icons.lock_outline),
                  );
                },
              ),
              const Divider(),
              const _SectionHeader('ACTIONS'),
              SettingsTile(
                icon: Icons.upload_file,
                title: 'Export Deck',
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showComingSoon('Export Deck'),
              ),
              SettingsTile(
                icon: Icons.download,
                title: 'Import Deck',
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showComingSoon('Import Deck'),
              ),
              SettingsTile(
                icon: Icons.info_outline,
                title: 'About Q-Flow',
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showComingSoon('About Q-Flow'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ChoiceOption<T> {
  final T value;
  final String label;

  const _ChoiceOption(this.value, this.label);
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
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              letterSpacing: 1.1,
              fontWeight: FontWeight.bold,
            ),
      ),
    );
  }
}