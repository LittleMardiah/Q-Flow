import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../domain/usecases/amortisation_service.dart';
import '../../domain/usecases/review_service.dart';
import '../l10n/qflow_l10n.dart';
import '../navigation/qflow_route.dart';
import 'review_screen.dart';

class _HubDeck {
  final String id;
  final String name;
  final String category;
  final int totalCards;
  final int dueCards;

  const _HubDeck({
    required this.id,
    required this.name,
    required this.category,
    required this.totalCards,
    required this.dueCards,
  });
}

/// Tab Review Model 6 (FSRS Memory).
///
/// Menampilkan antrean per deck lalu membuka [ReviewScreen] — kartu bolak-balik
/// interaktif dengan penilaian interval FSRS. Deck yang tidak punya kartu jatuh
/// tempo tetap ditampilkan sebagai antrean kosong yang jujur.
class ReviewHubScreen extends StatefulWidget {
  final Database? db;
  final ValueNotifier<int>? refreshListenable;

  const ReviewHubScreen({super.key, this.db, this.refreshListenable});

  @override
  State<ReviewHubScreen> createState() => _ReviewHubScreenState();
}

class _ReviewHubScreenState extends State<ReviewHubScreen> {
  late Future<List<_HubDeck>> _future;
  int _loadToken = 0;

  @override
  void initState() {
    super.initState();
    widget.refreshListenable?.addListener(_reload);
    _future = _load();
  }

  @override
  void dispose() {
    widget.refreshListenable?.removeListener(_reload);
    super.dispose();
  }

  void _reload() {
    if (mounted) {
      setState(() => _future = _load());
    }
  }

  Future<List<_HubDeck>> _load() async {
    final int token = ++_loadToken;
    final Database? db = widget.db;
    if (db == null) {
      return const <_HubDeck>[];
    }
    final List<Map<String, Object?>> rows = await db.query(
      'decks',
      where: 'is_deleted = 0',
      orderBy: 'created_at_unix ASC, rowid ASC',
    );
    final ReviewService review = ReviewService(db);
    final List<_HubDeck> decks = <_HubDeck>[];
    for (final Map<String, Object?> row in rows) {
      final String id = row['id'] as String;
      await AmortisationService.unfreezeExpiredCards(db, id);
      final int due = await review.getCardsDueCount(id);
      if (token != _loadToken) {
        return decks;
      }
      decks.add(
        _HubDeck(
          id: id,
          name: row['name'] as String? ?? 'Untitled Deck',
          category: row['category'] as String? ?? 'general',
          totalCards: (row['total_cards'] as num?)?.toInt() ?? 0,
          dueCards: due,
        ),
      );
    }
    return decks;
  }

  Future<void> _open(_HubDeck deck) async {
    await Navigator.of(context).push(
      QFlowPageRoute<void>(
        builder: (_) =>
            ReviewScreen(db: widget.db, deckId: deck.id, deckName: deck.name),
      ),
    );
    widget.refreshListenable?.value++;
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return FutureBuilder<List<_HubDeck>>(
      future: _future,
      builder: (BuildContext context, AsyncSnapshot<List<_HubDeck>> snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(QFlowL10n.of(context).reviewQueueLoadFailed),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _reload,
                    icon: const Icon(Icons.refresh),
                    label: Text(QFlowL10n.of(context).reviewQueueTryAgain),
                  ),
                ],
              ),
            ),
          );
        }
        final List<_HubDeck> decks = snapshot.data ?? const <_HubDeck>[];
        final int totalDue = decks.fold<int>(
          0,
          (int sum, _HubDeck deck) => sum + deck.dueCards,
        );
        return ListView(
          key: const ValueKey<String>('review-hub'),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: <Widget>[
            Text(
              QFlowL10n.of(context).reviewHubEyebrow,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
                color: scheme.secondary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              QFlowL10n.of(context).reviewQueueTitle,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 4),
            Text(
              totalDue == 0
                  ? QFlowL10n.of(context).reviewQueueEmpty
                  : QFlowL10n.of(context).reviewQueueDue(totalDue),
              key: const ValueKey<String>('review-hub-summary'),
              style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            if (decks.isEmpty)
              Container(
                key: const ValueKey<String>('review-hub-empty'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 22,
                ),
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Column(
                  children: <Widget>[
                    Icon(
                      Icons.auto_awesome_outlined,
                      size: 32,
                      color: scheme.primary,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      QFlowL10n.of(context).reviewHubEmptyTitle,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      QFlowL10n.of(context).reviewHubEmptyBody,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              )
            else
              for (final _HubDeck deck in decks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(22),
                    child: InkWell(
                      key: ValueKey<String>('review-hub-deck-${deck.id}'),
                      onTap: () => _open(deck),
                      borderRadius: BorderRadius.circular(22),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    deck.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    QFlowL10n.of(context).reviewHubDeckMeta(
                                      deck.category,
                                      deck.totalCards,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: deck.dueCards > 0
                                    ? scheme.primary.withValues(alpha: 0.12)
                                    : scheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                QFlowL10n.of(context).dueBadge(deck.dueCards),
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: deck.dueCards > 0
                                      ? scheme.primary
                                      : scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.chevron_right,
                              size: 18,
                              color: scheme.onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }
}
