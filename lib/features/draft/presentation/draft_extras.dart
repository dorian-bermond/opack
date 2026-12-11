import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/card_tile.dart';
import '../../multiplayer/domain/protocol.dart';
import '../../multiplayer/presentation/room_widgets.dart';
import '../../pools/domain/play_pool.dart';

/// The packs a seat held, each as it came, the cards taken from it
/// marked, the ones burned struck.
Future<void> showDraftHistory(BuildContext context, List<PackSnapshot> history, {PlayPool? play}) {
  final l10n = AppLocalizations.of(context);
  return showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      key: const Key('draftHistory'),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900, maxHeight: 700),
        child: Column(
          children: [
            _bar(
              AppBar(title: Text(l10n.draftHistory), automaticallyImplyLeading: false, actions: [const CloseButton()]),
            ),
            Expanded(
              child: history.isEmpty
                  ? Center(child: Text(l10n.nothingYet))
                  : ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: history.length,
                      itemBuilder: (context, i) {
                        final snapshot = history[history.length - 1 - i];
                        final taken = {for (final c in snapshot.taken) c.id};
                        final burned = {for (final c in snapshot.burned) c.id};
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.packOfRound(snapshot.round, snapshot.pick),
                                style: Theme.of(context).textTheme.labelLarge,
                              ),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (final card in snapshot.cards)
                                    SizedBox(
                                      width: 90,
                                      child: _Marked(
                                        taken: taken.contains(card.id),
                                        burned: burned.contains(card.id),
                                        child: CardTile(card: card),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Everyone's pool, seat by seat, to look over at any time.
Future<void> showPoolsOverview(BuildContext context, List<SeatPool> overview, {PlayPool? play}) {
  final l10n = AppLocalizations.of(context);
  return showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      key: const Key('poolsOverview'),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900, maxHeight: 700),
        child: DefaultTabController(
          length: overview.length,
          child: Column(
            children: [
              _bar(
                AppBar(
                  title: Text(l10n.poolsOverview),
                  automaticallyImplyLeading: false,
                  actions: [const CloseButton()],
                  bottom: TabBar(
                    isScrollable: true,
                    tabs: [
                      for (final seat in overview)
                        Tab(
                          key: ValueKey('overviewTab-${seat.seat}'),
                          icon: Icon(seat.bot ? Icons.smart_toy_outlined : Icons.person_outline, size: 18),
                          text: '${seat.name} · ${seat.cards.length}',
                        ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    for (final seat in overview)
                      seat.cards.isEmpty
                          ? Center(child: Text(l10n.nothingYet))
                          : CardGrid(
                              itemCount: seat.cards.length,
                              itemBuilder: (context, i) => CardTile(card: seat.cards[i]),
                            ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The table while the pass waits: who picked already, ticked green.
Future<void> showSyncTable(BuildContext context, List<RoomPlayer> players, Set<int> done, {int? self}) {
  final l10n = AppLocalizations.of(context);
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      key: const Key('syncTable'),
      title: Text(l10n.synchronousDraft),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SeatTable(players: players, self: self, ticked: done),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final p in players)
                  if (!p.bot)
                    Chip(
                      key: ValueKey('pickedPill-${p.seat}'),
                      avatar: Icon(
                        done.contains(p.seat) ? Icons.check_circle : Icons.hourglass_empty,
                        size: 18,
                        color: done.contains(p.seat) ? Colors.green : Theme.of(context).colorScheme.outline,
                      ),
                      label: Text(p.name),
                      backgroundColor: done.contains(p.seat) ? Colors.green.withValues(alpha: 0.15) : null,
                    ),
              ],
            ),
          ],
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.close))],
    ),
  );
}

/// A card of a pack held, marked as taken (a tick) or burned (struck).
class _Marked extends StatelessWidget {
  const _Marked({required this.taken, required this.burned, required this.child});

  final bool taken;
  final bool burned;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Opacity(opacity: taken || burned ? 1 : 0.45, child: child),
        if (taken)
          Positioned(
            right: 4,
            top: 4,
            child: CircleAvatar(
              radius: 11,
              backgroundColor: theme.colorScheme.primary,
              child: const Icon(Icons.check, size: 14, color: Colors.white),
            ),
          ),
        if (burned)
          Positioned(
            right: 4,
            top: 4,
            child: CircleAvatar(
              radius: 11,
              backgroundColor: theme.colorScheme.error,
              child: const Icon(Icons.local_fire_department, size: 14, color: Colors.white),
            ),
          ),
      ],
    );
  }
}

/// A dialog's bar: sized on its own, no scaffold to size it.
Widget _bar(AppBar bar) => SizedBox(height: bar.preferredSize.height, child: bar);
