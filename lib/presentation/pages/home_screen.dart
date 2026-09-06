import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../domain/usecases/amortisation_service.dart';
import '../../domain/usecases/review_service.dart';
import 'review_screen.dart';

class _HomeData {
  final List<_DeckRow> decks;
  final int frozenCards;
  final DateTime? frozenUntil;

  const _HomeData({
    required this.decks,
    required this.frozenCards,
    this.frozenUntil,
  });
}

class _DeckRow {
  final String id;
  final String name;
  final int totalCards;
  final int dueCards;
  final int newCards;
  final String colorHex;
  final String iconEmoji;

  const _DeckRow({
    required this.id,
    required this.name,
    required this.totalCards,
    required this.dueCards,
    required this.newCards,
    required this.colorHex,
    required this.iconEmoji,
  });
}

class HomeScreen extends StatefulWidget {
  final Database? db;

  const HomeScreen({super.key, this.db});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Future<_HomeData> _loadHomeData() async {
    final Database? db = widget.db;
    if (db == null) {
      return const _HomeData(decks: <_DeckRow>[], frozenCards: 0);
    }

    final List<Map<String, Object?>> rows = await db.query(
      'decks',
      where: 'is_deleted = 0',
      orderBy: 'created_at_unix ASC',
    );

    final ReviewService reviewService = ReviewService(db);
    final List<_DeckRow> decks = <_DeckRow>[];

    for (final Map<String, Object?> row in rows) {
      final String deckId = row['id'] as String;

      // F008 finalization: bersihkan freeze yang sudah lewat kadaluarsanya.
      await AmortisationService.unfreezeExpiredCards(db, deckId);

      final int dueCount = await reviewService.getCardsDueCount(deckId);
      decks.add(
        _DeckRow(
          id: deckId,
          name: row['name'] as String? ?? 'Untitled Deck',
          totalCards: (row['total_cards'] as num?)?.toInt() ?? 0,
          dueCards: dueCount,
          newCards: (row['new_cards'] as num?)?.toInt() ?? 0,
          colorHex: row['color_hex'] as String? ?? '#3498DB',
          iconEmoji: row['icon_emoji'] as String? ?? '📚',
        ),
      );
    }

    final int now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final List<Map<String, Object?>> frozen = await db.rawQuery(
      '''
      SELECT COUNT(*) as cnt, COALESCE(MAX(frozen_until_unix), 0) as mx
      FROM cards
      WHERE frozen_until_unix IS NOT NULL
        AND frozen_until_unix > ?
        AND is_deleted = 0
      ''',
      <Object?>[now],
    );

    final int frozenCards =
        (frozen.first['cnt'] as num?)?.toInt() ?? 0;
    final int maxFrozen = (frozen.first['mx'] as num?)?.toInt() ?? 0;

    return _HomeData(
      decks: decks,
      frozenCards: frozenCards,
      frozenUntil: maxFrozen > 0
          ? DateTime.fromMillisecondsSinceEpoch(maxFrozen * 1000)
          : null,
    );
  }

  Future<void> _onDeckTap(_DeckRow deck) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReviewScreen(db: widget.db, deckId: deck.id, deckName: deck.name),
      ),
    );
  }

  void _onCreateNewDeck() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Create New Deck coming soon (Phase 4)')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _onCreateNewDeck,
        icon: const Icon(Icons.add),
        label: const Text('Create New Deck'),
      ),
      body: FutureBuilder<_HomeData>(
        future: _loadHomeData(),
        builder:
            (BuildContext context, AsyncSnapshot<_HomeData> snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final _HomeData data = snapshot.data ??
              const _HomeData(decks: <_DeckRow>[], frozenCards: 0);
          final List<_DeckRow> decks = data.decks;

          if (decks.isEmpty) {
            return const Center(
              child: Text('No decks yet. Tap "Create New Deck" to begin.'),
            );
          }

          return ListView(
            padding: const EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: 88,
            ),
            children: <Widget>[
              if (data.frozenCards > 0)
                _FrozenBanner(
                  count: data.frozenCards,
                  until: data.frozenUntil,
                ),
              for (final _DeckRow deck in decks)
                _DeckCard(
                  deck: deck,
                  onTap: () => _onDeckTap(deck),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _FrozenBanner extends StatelessWidget {
  final int count;
  final DateTime? until;

  const _FrozenBanner({required this.count, this.until});

  @override
  Widget build(BuildContext context) {
    final String date = _formatDate(until);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3E0),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFFB74D)),
      ),
      child: Row(
        children: <Widget>[
          const Icon(Icons.ac_unit, color: Color(0xFFE65100)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '$count cards frozen until $date — auto-unfrozen when the '
              'interval expires.',
              style: const TextStyle(
                color: Color(0xFFE65100),
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _formatDate(DateTime? date) {
    if (date == null) {
      return 'later';
    }
    final String y = date.year.toString().padLeft(4, '0');
    final String m = date.month.toString().padLeft(2, '0');
    final String d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}

class _DeckCard extends StatelessWidget {
  final _DeckRow deck;
  final VoidCallback onTap;

  const _DeckCard({required this.deck, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: <Widget>[
              CircleAvatar(
                backgroundColor: _parseHex(deck.colorHex).withValues(alpha: 0.15),
                child: Text(deck.iconEmoji, style: const TextStyle(fontSize: 20)),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      deck.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${deck.totalCards} cards',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: deck.dueCards > 0
                      ? const Color(0xFFE53935).withValues(alpha: 0.1)
                      : const Color(0xFF2E7D32).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  deck.dueCards > 0 ? '${deck.dueCards} due' : 'All caught up',
                  style: TextStyle(
                    color: deck.dueCards > 0
                        ? const Color(0xFFE53935)
                        : const Color(0xFF2E7D32),
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Color _parseHex(String hex) {
    String cleaned = hex.replaceAll('#', '');
    if (cleaned.length == 6) {
      cleaned = 'FF$cleaned';
    }
    final int? value = int.tryParse(cleaned, radix: 16);
    return value != null ? Color(value) : const Color(0xFF3498DB);
  }
}
