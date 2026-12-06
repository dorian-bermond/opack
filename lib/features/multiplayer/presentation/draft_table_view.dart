import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/card_tile.dart';
import '../../catalog/domain/models.dart';
import '../../draft/domain/draft_session.dart';
import '../../packs/presentation/booster_to_open.dart';
import '../../pools/domain/play_pool.dart';
import '../domain/protocol.dart';

/// One seat of a draft played with others: the pack in hand to pick
/// from, who the pass waits on, and the pool once it is over. The same
/// for the host and for a player, fed by a [SeatView].
class DraftTableView extends ConsumerStatefulWidget {
  const DraftTableView({super.key, required this.seat, required this.onPick, this.title, this.play, this.label = ''});

  /// The seat as the room last told it, `null` until it does.
  final SeatView? seat;
  final void Function(String cardId) onPick;
  final String? title;

  /// The pool drafted, for its booster's picture; a plain pack showing
  /// [label] without it (a player who only joined).
  final PlayPool? play;
  final String label;

  @override
  ConsumerState<DraftTableView> createState() => _DraftTableViewState();
}

class _DraftTableViewState extends ConsumerState<DraftTableView> {
  /// The last round whose booster this seat opened: each round's first
  /// pack comes sealed (see [openBoostersProvider]), the ones passed do not.
  int _openedRound = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final view = widget.seat;
    final title = widget.title;
    final onPick = widget.onPick;
    return Builder(
      builder: (context) {
        if (view == null) return const Center(child: CircularProgressIndicator());
        if (view.finished) {
          final pool = [...view.pool]..sort((a, b) => b.rarity.index.compareTo(a.rarity.index));
          return Scaffold(
            appBar: AppBar(title: Text('${l10n.draftDone} · ${l10n.cardsCount(pool.length)}')),
            body: CardGrid(itemCount: pool.length, itemBuilder: (context, i) => CardTile(card: pool[i])),
          );
        }
        final waiting = view.remaining == 0;
        final phase = view.phase == DraftPhase.pick ? l10n.pickPhase(view.remaining) : l10n.burnPhase(view.remaining);
        final status = waiting ? l10n.waitingFor(view.waiting.join(', ')) : phase;
        return Scaffold(
          appBar: AppBar(
            title: Text(title ?? l10n.draftHeader(view.round, view.rounds, view.pick)),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(24),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(status, key: const Key('draftStatus'), style: theme.textTheme.labelLarge),
              ),
            ),
            actions: [
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Text('${l10n.yourPool}: ${view.pool.length}'),
                ),
              ),
            ],
          ),
          body: ref.watch(openBoostersProvider) &&
                  view.pick == 1 &&
                  _openedRound < view.round &&
                  !waiting &&
                  view.pack.isNotEmpty
              ? BoosterToOpen(
                  play: widget.play,
                  label: widget.play?.name ?? widget.label,
                  game: widget.play?.pool.game ?? Game.mtg,
                  packKey: ValueKey('draftBooster-${view.round}'),
                  onOpen: () => setState(() => _openedRound = view.round),
                  onTear: () => CardTile(card: view.pack.first),
                )
              : Opacity(
            opacity: waiting ? 0.6 : 1,
            child: CardGrid(
              itemCount: view.pack.length,
              itemBuilder: (context, i) => CardTile(
                card: view.pack[i],
                onTap: waiting ? null : () => onPick(view.pack[i].id),
              ),
            ),
          ),
        );
      },
    );
  }
}
