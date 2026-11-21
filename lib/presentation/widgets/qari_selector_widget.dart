import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

class QariSelectorWidget extends StatefulWidget {
  final Database? db;
  final String? currentQariId;
  final ValueChanged<String> onQariSelected;

  const QariSelectorWidget({
    super.key,
    this.db,
    this.currentQariId,
    required this.onQariSelected,
  });

  @override
  State<QariSelectorWidget> createState() => _QariSelectorWidgetState();
}

class _QariSelectorWidgetState extends State<QariSelectorWidget> {
  late String? _selectedQariId;

  @override
  void initState() {
    super.initState();
    _selectedQariId = widget.currentQariId;
  }

  Future<List<_QariEntry>> _fetchQaris() async {
    final Database? db = widget.db;
    if (db == null) {
      return const <_QariEntry>[];
    }

    final List<Map<String, Object?>> rows = await db.query(
      'qaris',
      columns: <String>['id', 'name', 'country'],
      where: 'is_active = 1 AND is_deleted = 0',
      orderBy: 'is_default DESC, name ASC',
    );

    return rows.map((Map<String, Object?> row) {
      return _QariEntry(
        id: row['id'] as String,
        name: (row['name'] as String?) ?? 'Unknown',
        country: (row['country'] as String?) ?? '',
      );
    }).toList();
  }

  Future<void> _selectQari(String qariId) async {
    setState(() {
      _selectedQariId = qariId;
    });
    widget.onQariSelected(qariId);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: FutureBuilder<List<_QariEntry>>(
        future: _fetchQaris(),
        builder:
            (BuildContext context, AsyncSnapshot<List<_QariEntry>> snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const SizedBox(
                  height: 200,
                  child: Center(child: CircularProgressIndicator()),
                );
              }

              final List<_QariEntry> qaris =
                  snapshot.data ?? const <_QariEntry>[];

              if (qaris.isEmpty) {
                return const SizedBox(
                  height: 160,
                  child: Center(child: Text('No qaris available.')),
                );
              }

              return RadioGroup<String>(
                groupValue: _selectedQariId,
                onChanged: (String? value) {
                  if (value != null) {
                    _selectQari(value);
                  }
                },
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: qaris.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (BuildContext context, int index) {
                    final _QariEntry qari = qaris[index];
                    return RadioListTile<String>(
                      title: Text(qari.name),
                      subtitle: qari.country.isNotEmpty
                          ? Text(qari.country)
                          : null,
                      value: qari.id,
                    );
                  },
                ),
              );
            },
      ),
    );
  }
}

class _QariEntry {
  final String id;
  final String name;
  final String country;

  const _QariEntry({
    required this.id,
    required this.name,
    required this.country,
  });
}
