import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../../data/repositories/import_export_repository_impl.dart';
import '../../domain/usecases/import_export_usecase.dart';

class ImportExportScreen extends StatefulWidget {
  final Database? db;

  const ImportExportScreen({super.key, this.db});

  @override
  State<ImportExportScreen> createState() => _ImportExportScreenState();
}

class _ImportExportScreenState extends State<ImportExportScreen> {
  static const List<String> _exportFormats = <String>['JSON', 'CSV'];

  Future<List<_DeckOption>>? _decksFuture;
  String? _selectedDeckId;
  String _exportFormat = 'JSON';

  final TextEditingController _jsonController = TextEditingController();
  final TextEditingController _deckNameController = TextEditingController();
  ImportPreview? _preview;
  bool _importing = false;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _decksFuture = _loadDecks();
  }

  Future<List<_DeckOption>> _loadDecks() async {
    final Database? db = widget.db;
    if (db == null) {
      return const <_DeckOption>[];
    }
    final List<Map<String, Object?>> rows = await db.query(
      'decks',
      columns: const <String>['id', 'name', 'total_cards'],
      where: 'is_deleted = 0',
      orderBy: 'created_at_unix ASC',
    );
    return <_DeckOption>[
      for (final Map<String, Object?> row in rows)
        _DeckOption(
          id: row['id'] as String,
          name: row['name'] as String? ?? 'Untitled Deck',
          totalCards: (row['total_cards'] as num?)?.toInt() ?? 0,
        ),
    ];
  }

  Future<void> _onExport() async {
    final Database? db = widget.db;
    final String? deckId = _selectedDeckId;
    if (db == null) {
      _showSnack('Database is not available.');
      return;
    }
    if (deckId == null) {
      _showSnack('Select a deck to export first.');
      return;
    }
    if (_exporting) {
      return;
    }

    setState(() => _exporting = true);
    try {
      final ImportExportUsecase usecase =
          ImportExportUsecase(ImportExportRepositoryImpl(db));
      final String json = await usecase.exportDeckToJson(deckId);

      final Directory dir = await _exportDirectory();
      final String fileName =
          'qflow_deck_${DateTime.now().millisecondsSinceEpoch}.json';
      final File file = File('${dir.path}${Platform.pathSeparator}$fileName');
      await file.writeAsString(json);

      if (!mounted) {
        return;
      }
      _showSnack('Exported to ${file.path}');
    } catch (e) {
      if (!mounted) {
        return;
      }
      _showSnack('Export failed: $e');
    } finally {
      if (mounted) {
        setState(() => _exporting = false);
      }
    }
  }

  Future<Directory> _exportDirectory() async {
    try {
      final Directory? downloads = await getDownloadsDirectory();
      if (downloads != null) {
        return downloads;
      }
    } catch (_) {
      // fallback ke documents bila getDownloadsDirectory tidak didukung.
    }
    final Directory docs = await getApplicationDocumentsDirectory();
    final Directory exports = Directory(
      '${docs.path}${Platform.pathSeparator}exports',
    );
    if (!await exports.exists()) {
      await exports.create(recursive: true);
    }
    return exports;
  }

  void _onPreview() {
    final String json = _jsonController.text.trim();
    if (json.isEmpty) {
      _showSnack('Paste an exported deck JSON to preview.');
      return;
    }
    try {
      final ImportPreview preview = ImportPreview.fromJsonString(json);
      setState(() => _preview = preview);
    } catch (e) {
      setState(() => _preview = null);
      _showSnack('Invalid JSON: $e');
    }
  }

  Future<void> _onImport() async {
    final Database? db = widget.db;
    final String json = _jsonController.text.trim();
    if (db == null) {
      _showSnack('Database is not available.');
      return;
    }
    if (json.isEmpty) {
      _showSnack('Paste an exported deck JSON to import.');
      return;
    }
    if (_importing) {
      return;
    }

    setState(() => _importing = true);
    try {
      final ImportExportRepositoryImpl repository =
          ImportExportRepositoryImpl(db);
      final String deckName = _deckNameController.text.trim();
      final ImportExportResult result =
          await repository.importDeckFromJson(json, deckName);

      if (!mounted) {
        return;
      }
      setState(() => _preview = null);
      _jsonController.clear();
      _deckNameController.clear();
      final String conflictNote = result.existed
          ? ' A deck with the same name already existed (conflict handling is placeholder for V1.1).'
          : '';
      _showSnack(
        'Imported ${result.cardsInserted} cards into '
        '"${result.deckName}".$conflictNote',
      );
    } catch (e) {
      if (!mounted) {
        return;
      }
      _showSnack('Import failed: $e');
    } finally {
      if (mounted) {
        setState(() => _importing = false);
      }
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  void dispose() {
    _jsonController.dispose();
    _deckNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Import / Export'),
          bottom: const TabBar(
            tabs: <Widget>[
              Tab(text: 'Import'),
              Tab(text: 'Export'),
            ],
          ),
        ),
        body: TabBarView(
          children: <Widget>[
            _buildImportTab(),
            _buildExportTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildImportTab() {
    final ImportPreview? preview = _preview;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'Import Deck',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            'Paste an exported Q-Flow deck JSON below. File picker comes in '
            'V1.1.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _jsonController,
            maxLines: 8,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: '{"deck_name": "...", "cards": [...], ...}',
              labelText: 'Deck JSON',
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _deckNameController,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              labelText: 'Deck name (optional; defaults to deck_name)',
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _importing ? null : _onPreview,
                  icon: const Icon(Icons.preview),
                  label: const Text('Preview'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _importing ? null : _onImport,
                  icon: _importing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.download),
                  label: Text(_importing ? 'Importing…' : 'Import'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (preview != null)
            Card(
              child: ListTile(
                leading: const Icon(Icons.assignment_outlined),
                title: Text('Deck: ${preview.deckName}'),
                subtitle: Text('${preview.cardCount} cards'),
                trailing: const Icon(Icons.check_circle, color: Colors.green),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildExportTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'Export Deck',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          FutureBuilder<List<_DeckOption>>(
            future: _decksFuture,
            builder:
                (BuildContext context, AsyncSnapshot<List<_DeckOption>> snap) {
              final List<_DeckOption> decks = snap.data ?? const <_DeckOption>[];
              return DropdownButtonFormField<String>(
                initialValue: _selectedDeckId,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  labelText: 'Select Deck',
                ),
                items: <DropdownMenuItem<String>>[
                  for (final _DeckOption deck in decks)
                    DropdownMenuItem<String>(
                      value: deck.id,
                      child: Text('${deck.name} (${deck.totalCards} cards)'),
                    ),
                ],
                onChanged: (String? value) {
                  setState(() => _selectedDeckId = value);
                },
              );
            },
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              const Text('Format:'),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _exportFormat,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                  ),
                  items: <DropdownMenuItem<String>>[
                    for (final String format in _exportFormats)
                      DropdownMenuItem<String>(
                        value: format,
                        child: Text(format),
                      ),
                  ],
                  onChanged: (String? value) {
                    if (value != null) {
                      setState(() => _exportFormat = value);
                    }
                  },
                ),
              ),
            ],
          ),
          if (_exportFormat == 'CSV')
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                'CSV export/import is a placeholder and will ship in V1.1. '
                'Use JSON for now.',
                style: TextStyle(color: Theme.of(context).colorScheme.outline),
              ),
            ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: (_exporting || _exportFormat == 'CSV') ? null : _onExport,
            icon: _exporting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.upload_file),
            label: Text(_exporting ? 'Exporting…' : 'Download JSON'),
          ),
        ],
      ),
    );
  }
}

class _DeckOption {
  final String id;
  final String name;
  final int totalCards;

  const _DeckOption({
    required this.id,
    required this.name,
    required this.totalCards,
  });
}