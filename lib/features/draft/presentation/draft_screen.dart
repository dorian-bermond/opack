import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/card_tile.dart';
import '../../../shared/widgets/exit_button.dart';
import '../../catalog/domain/models.dart';
import '../../packs/domain/pack_source.dart';
import '../../pools/domain/pool.dart';
import '../../pools/domain/play_pool.dart';
import '../../pools/presentation/pool_loader.dart';
import '../domain/draft_session.dart';
import 'draft_pool_panel.dart';

class DraftScreen extends StatelessWidget {
  const DraftScreen({super.key, required this.game, required this.poolId, this.formatId});

  final Game game;
  final String poolId;

  /// The format to play; the pool's first draft format without.
  final String? formatId;

  @override
  Widget build(BuildContext context) => PoolLoader(
        poolId: poolId,
        builder: (context, pool) {
          final formats = pool.pool.playFormats.where((f) => f.kind == FormatKind.draft);
          final format = formats.where((f) => f.id == formatId).firstOrNull ?? formats.firstOrNull;
          if (format == null) return PoolTooSmall(pool: pool, neededPacks: 2 * game.draftRounds);
          final seats = pool.seatsForFormat(format);
          if (seats < 2) return PoolTooSmall(pool: pool, neededPacks: 2 * format.rounds.length);
          return DraftView(
            play: pool,
            newSession: () {
              final sources = <String, PackSource>{};
              return DraftSession.rounds(
                [
                  for (final round in format.rounds)
                    DraftRound(
                      sources[round.booster] ??= pool.boosterPlay(round.booster)!.newSource(),
                      picks: round.picks,
                      burn: round.burn,
                    ),
                ],
                seats: seats,
              );
            },
          );
        },
      );
}

/// Runs a draft from [newSession]; restarting creates a new one.
class DraftView extends StatefulWidget {
  const DraftView({super.key, required this.newSession, this.play});

  final DraftSession Function() newSession;

  /// The pool drafted from, for the cards' details in the pool panel.
  final PlayPool? play;

  @override
  State<DraftView> createState() => _DraftViewState();
}

class _DraftViewState extends State<DraftView> {
  late DraftSession _session = widget.newSession();

  /// The card a click set apart; a second click on it commits the pick.
  CardData? _preselected;

  void _pick(CardData card) => setState(() {
        _session.pickCard(card);
        _preselected = null;
      });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final session = _session;

    if (session.isFinished) {
      final pool = [...session.userPool]
        ..sort((a, b) => b.rarity.index.compareTo(a.rarity.index));
      return Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text('${l10n.draftDone} · ${l10n.cardsCount(pool.length)}'),
          actions: [
            IconButton(
              tooltip: l10n.restart,
              icon: const Icon(Icons.refresh),
              onPressed: () => setState(() => _session = widget.newSession()),
            ),
            ExitButton(message: l10n.exitDraftDone),
          ],
        ),
        body: CardGrid(
          itemCount: pool.length,
          itemBuilder: (context, i) => CardTile(card: pool[i]),
        ),
      );
    }

    final pack = session.currentPack;
    final phase = session.phase == DraftPhase.pick
        ? l10n.pickPhase(session.remainingInPhase)
        : l10n.burnPhase(session.remainingInPhase);
    final plain = session.currentRound.picks == 1 && session.currentRound.burn == 0;
    return Scaffold(
      appBar: AppBar(
        // No way back by the corner: the red exit asks first.
        automaticallyImplyLeading: false,
        title: Text(l10n.draftHeader(session.round, session.rounds, session.pick)),
        bottom: plain
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(24),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(phase, style: Theme.of(context).textTheme.labelLarge),
                ),
              ),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Text('${l10n.yourPool}: ${session.userPool.length}'),
            ),
          ),
          ExitButton(message: l10n.exitDraft),
        ],
      ),
      body: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: DraftPoolPanel.handleHeight),
            child: CardGrid(
              itemCount: pack.length,
              itemBuilder: (context, i) {
                final card = pack[i];
                final chosen = _preselected == card;
                return Container(
                  key: ValueKey('draftPick-${card.id}'),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: chosen ? Border.all(color: Theme.of(context).colorScheme.primary, width: 3) : null,
                  ),
                  child: CardTile(
                    card: card,
                    // A click sets the card apart, a second one picks it; a
                    // right-click opens its details, as anywhere.
                    onTap: () => chosen ? _pick(card) : setState(() => _preselected = card),
                  ),
                );
              },
            ),
          ),
          // The pool picked so far, folded along the bottom.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: DraftPoolPanel(cards: session.userPool, play: widget.play),
          ),
        ],
      ),
    );
  }
}
