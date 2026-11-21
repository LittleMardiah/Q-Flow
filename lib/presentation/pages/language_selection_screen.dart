import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../data/repositories/settings_repository_impl.dart';
import '../../domain/entities/settings_model.dart';
import '../navigation/qflow_route.dart';
import 'tutorial_screen.dart';

/// F015: Language selection (first run).
///
/// Radio buttons Bahasa Indonesia / English / العربية. "Continue" menyimpan
/// `language_code` ke settings lalu lanjut ke [TutorialScreen].
class LanguageSelectionScreen extends StatefulWidget {
  final Database? db;
  final ValueChanged<SettingsModel>? onSettingsChanged;

  const LanguageSelectionScreen({super.key, this.db, this.onSettingsChanged});

  @override
  State<LanguageSelectionScreen> createState() =>
      _LanguageSelectionScreenState();
}

class _LanguageSelectionScreenState extends State<LanguageSelectionScreen> {
  static const List<({String code, String label})> _options =
      <({String code, String label})>[
        (code: 'id', label: 'Bahasa Indonesia'),
        (code: 'en', label: 'English'),
        (code: 'ar', label: 'العربية'),
      ];

  String _selected = SettingsModel.defaultLanguageCode;

  Future<void> _continue() async {
    final Database? db = widget.db;
    if (db != null) {
      try {
        await SettingsRepositoryImpl(db).updateSetting(
          SettingsRepositoryImpl.defaultUserId,
          'languageCode',
          _selected,
        );
      } on Exception catch (e) {
        if (!mounted) {
          return;
        }
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to save language: $e')));
        return;
      }
    }

    if (!mounted) {
      return;
    }
    await Navigator.of(context).pushReplacement(
      QFlowPageRoute<void>(
        builder: (_) =>
            TutorialScreen(db: db, onSettingsChanged: widget.onSettingsChanged),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Choose Language')),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Text(
                'Select your preferred language. '
                'You can change this anytime in Settings.',
                style: TextStyle(fontSize: 14, height: 1.4),
              ),
            ),
            const SizedBox(height: 8),
            for (final ({String code, String label}) option in _options)
              RadioGroup<String>(
                groupValue: _selected,
                onChanged: (String? value) {
                  if (value != null) {
                    setState(() => _selected = value);
                  }
                },
                child: RadioListTile<String>(
                  title: Text(option.label),
                  secondary: const Icon(Icons.language),
                  value: option.code,
                ),
              ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.all(20),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _continue,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: const Text('Continue'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
