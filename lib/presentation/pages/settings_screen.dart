import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../widgets/settings_tile.dart';

class SettingsScreen extends StatefulWidget {
  final Database? db;

  const SettingsScreen({super.key, this.db});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _autoplayQari = true;
  bool _waveformDisplay = true;

  Future<String> _loadDeviceTier() async {
    final Database? db = widget.db;
    if (db == null) {
      return 'Unknown';
    }
    final List<Map<String, Object?>> rows = await db.query(
      'users',
      columns: const <String>['device_tier'],
      where: 'id = ?',
      whereArgs: const <Object?>['default-user'],
      limit: 1,
    );
    if (rows.isEmpty) {
      return 'Unknown';
    }
    return rows.first['device_tier'] as String? ?? 'Unknown';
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

  Future<void> _showLanguageModal() => _showComingSoon('Language');

  Future<void> _showThemeModal() => _showComingSoon('Theme');

  Future<void> _showAudioModal() => _showComingSoon('Audio Settings');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: ListView(
        children: <Widget>[
          const _SectionHeader('APPEARANCE'),
          SettingsTile(
            icon: Icons.language,
            title: 'Language',
            subtitle: 'id (id / en / ar)',
            trailing: const Icon(Icons.chevron_right),
            onTap: _showLanguageModal,
          ),
          SettingsTile(
            icon: Icons.palette_outlined,
            title: 'Theme',
            subtitle: 'light (light / dark / system)',
            trailing: const Icon(Icons.chevron_right),
            onTap: _showThemeModal,
          ),
          const Divider(),
          const _SectionHeader('STUDY SETTINGS'),
          SettingsTile(
            icon: Icons.flag_outlined,
            title: 'Target Retention',
            subtitle: '0.9',
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showComingSoon('Target Retention'),
          ),
          SettingsTile(
            icon: Icons.schedule,
            title: 'Max Stability',
            subtitle: '36d',
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showComingSoon('Max Stability'),
          ),
          const Divider(),
          const _SectionHeader('AUDIO SETTINGS'),
          SettingsTile(
            icon: Icons.play_circle_outline,
            title: 'Autoplay Qari',
            subtitle: 'Play qari audio automatically',
            trailing: Switch(
              value: _autoplayQari,
              onChanged: (bool value) {
                setState(() => _autoplayQari = value);
              },
            ),
          ),
          SettingsTile(
            icon: Icons.speed,
            title: 'Recording Bitrate',
            subtitle: '64 kbps',
            trailing: const Icon(Icons.chevron_right),
            onTap: _showAudioModal,
          ),
          SettingsTile(
            icon: Icons.graphic_eq,
            title: 'Waveform Display',
            subtitle: 'Show waveform while recording',
            trailing: Switch(
              value: _waveformDisplay,
              onChanged: (bool value) {
                setState(() => _waveformDisplay = value);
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
      ),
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
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              letterSpacing: 1.1,
              fontWeight: FontWeight.bold,
            ),
      ),
    );
  }
}