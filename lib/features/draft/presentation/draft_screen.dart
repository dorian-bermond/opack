import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/exit_button.dart';
import '../../catalog/domain/models.dart';
import '../../packs/domain/pack_source.dart';
import '../../pools/domain/pool.dart';
import '../../pools/domain/play_pool.dart';
import '../../pools/presentation/pool_loader.dart';
import '../domain/draft_session.dart';
import 'draft_pack_view.dart';
import 'draft_pool_panel.dart';

export 'draft_pack_view.dart' show draftAutoSizeProvider;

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

/// Runs a draft from [newSession] alone against bots; restarting creates
/// a new one.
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

  /// The pool's piles, the same from the first pick to the draft complete.
  var _layout = DraftPoolLayout();

  // Every way back asks first, as the red exit does.
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ExitGuard(
      message: _session.isFinished ? l10n.exitDraftDone : l10n.exitDraft,
      child: _screen(context),
    );
  }

  Widget _screen(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final session = _session;

    if (session.isFinished) {
      final pool = session.userPool;
      return Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text('${l10n.draftDone} · ${l10n.cardsCount(pool.length)}'),
          actions: [
            IconButton(
              tooltip: l10n.restart,
              icon: const Icon(Icons.refresh),
              onPressed: () => setState(() {
                _session = widget.newSession();
                _layout = DraftPoolLayout();
              }),
            ),
            ExitButton(message: l10n.exitDraftDone),
          ],
        ),
        body: DraftPoolPanel(cards: pool, play: widget.play, layout: _layout, fill: true),
      );
    }

    final phase = session.phase == DraftPhase.pick
        ? l10n.pickPhase(session.remainingInPhase)
        : l10n.burnPhase(session.remainingInPhase);
    final plain = session.currentRound.picks == 1 && session.currentRound.burn == 0;
    return DraftPackView(
      title: l10n.draftHeader(session.round, session.rounds, session.pick),
      status: plain ? null : phase,
      round: session.round,
      pick: session.pick,
      pack: session.currentPack,
      pool: session.userPool,
      play: widget.play,
      exitMessage: l10n.exitDraft,
      layout: _layout,
      onPick: (card) => setState(() => session.pickCard(card)),
    );
  }
}
