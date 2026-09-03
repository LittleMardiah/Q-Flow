import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../domain/usecases/review_service.dart';
import 'review_screen.dart';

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
  Future<List<_DeckRow>> _loadDecks() async {
    final Database? db = widget.db;
    if (db == null) {
      return const <_DeckRow>[];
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

    return decks;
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
      body: FutureBuilder<List<_DeckRow>>(
        future: _loadDecks(),
        builder:
            (BuildContext context, AsyncSnapshot<List<_DeckRow>> snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final List<_DeckRow> decks = snapshot.data ?? const <_DeckRow>[];

          if (decks.isEmpty) {
            return const Center(
              child: Text('No decks yet. Tap "Create New Deck" to begin.'),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: 88,
            ),
            itemCount: decks.length,
            itemBuilder: (BuildContext context, int index) {
              final _DeckRow deck = decks[index];
              return _DeckCard(
                deck: deck,
                onTap: () => _onDeckTap(deck),
              );
            },
          );
        },
      ),
    );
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
