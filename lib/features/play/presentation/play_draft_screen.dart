import 'dart:math';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/exit_button.dart';
import '../../draft/domain/draft_session.dart';
import '../../draft/presentation/draft_screen.dart';
import '../../multiplayer/domain/multi_draft.dart';
import '../../multiplayer/presentation/draft_table_view.dart';
import '../../packs/domain/pack_source.dart';
import '../../pools/domain/play_pool.dart';
import '../../pools/domain/pool.dart';
import '../../pools/presentation/pool_loader.dart';
import '../domain/chaos_pack_source.dart';
import 'hotseat_cover.dart';

/// A draft from the Play page: a pool's format, or a chaos draft whose
/// boosters come from several pools at random; alone against bots, or
/// several players sharing the device in turn, bots in the seats left.
class PlayDraftScreen extends StatelessWidget {
  const PlayDraftScreen({
    super.key,
    this.poolId,
    this.formatId,
    this.poolIds = const [],
    this.ordered = false,
    this.rounds = 3,
    this.seats = 8,
    this.players = 1,
  });

  final String? poolId;
  final String? formatId;
  final List<String> poolIds;

  /// Whether [poolIds] gives the pool of each booster in order; else
  /// chaos draws among them.
  final bool ordered;

  /// Chaos: how many boosters each seat opens.
  final int rounds;
  final int seats;
  final int players;

  @override
  Widget build(BuildContext context) => PoolsLoader(
        poolIds: poolId != null ? [poolId!] : poolIds,
        builder: (context, plays) {
          final l10n = AppLocalizations.of(context);
          final List<DraftRound> Function() newRounds;
          final int tableSeats;
          final PlayPool? play;
          final String label;
          if (poolId != null) {
            play = plays.single;
            final formats = play.pool.playFormats.where((f) => f.kind == FormatKind.draft);
            final format = formats.where((f) => f.id == formatId).firstOrNull ?? formats.firstOrNull;
            if (format == null) return PoolTooSmall(pool: play, neededPacks: 2 * play.pool.game.draftRounds);
            final pool = play;
            tableSeats = max(seats, players).clamp(2, pool.seatsForFormat(format));
            if (tableSeats < 2 || tableSeats < players) {
              return PoolTooSmall(pool: play, neededPacks: players * format.rounds.length);
            }
            newRounds = () {
              final sources = <String, PackSource>{};
              return [
                for (final round in format.rounds)
                  DraftRound(
                    sources[round.booster] ??= pool.boosterPlay(round.booster)!.newSource(),
                    picks: round.picks,
                    burn: round.burn,
                  ),
              ];
            };
            label = play.name;
          } else if (ordered) {
            play = null;
            tableSeats = max(seats, players).clamp(2, 8);
            newRounds = () {
              final sources = <PlayPool, PackSource>{};
              return [
                for (final p in plays)
                  if (p.defaultBooster case final booster?) DraftRound(sources[p] ??= booster.newSource()),
              ];
            };
            label = l10n.sourceMultiple;
          } else {
            play = null;
            tableSeats = max(seats, players).clamp(2, 8);
            newRounds = () {
              final chaos = ChaosPackSource([
                for (final p in plays)
                  if (p.defaultBooster case final booster?) booster.newSource(),
              ]);
              return [for (var i = 0; i < rounds; i++) DraftRound(chaos)];
            };
            label = l10n.sourceChaos;
          }
          if (players == 1) {
            return DraftView(
              play: play,
              newSession: () => DraftSession.rounds(newRounds(), seats: tableSeats),
            );
          }
          return _HotseatDraft(
            play: play,
            label: label,
            draft: MultiDraft(newRounds(), seats: tableSeats, humans: {for (var s = 0; s < players; s++) s}),
            players: players,
          );
        },
      );
}

/// Several players at one device: the seat waited on takes the device,
/// picks, and hands it on; the bots play once every person is done.
class _HotseatDraft extends StatefulWidget {
  const _HotseatDraft({required this.play, required this.label, required this.draft, required this.players});

  final PlayPool? play;
  final String label;
  final MultiDraft draft;
  final int players;

  @override
  State<_HotseatDraft> createState() => _HotseatDraftState();
}

class _HotseatDraftState extends State<_HotseatDraft> {
  /// The seat holding the device, shown its pack; null between two.
  int? _shown;

  String _nameOf(AppLocalizations l10n, int seat) => l10n.playerN(seat + 1);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final draft = widget.draft;
    if (draft.isFinished) return _done(context, l10n);
    final next = draft.waitingOn.reduce(min);
    if (_shown != next) {
      return HotseatCover(
        player: next + 1,
        players: widget.players,
        detail: l10n.draftHeader(draft.round, draft.rounds.length, draft.pick),
        exitMessage: l10n.exitDraft,
        onShow: () => setState(() => _shown = next),
      );
    }
    return DraftTableView(
      key: ValueKey('hotseatDraft-$next'),
      seat: draft.seatView(next, nameOf: (s) => _nameOf(l10n, s)),
      title: '${l10n.draftHeader(draft.round, draft.rounds.length, draft.pick)} · ${_nameOf(l10n, next)}',
      label: widget.label,
      play: widget.play,
      onPick: (id) => setState(() {
        draft.pickFor(next, id);
        // Done for the pass: the device goes to the next one waited on.
        if (draft.isFinished || draft.doneFor(next)) _shown = null;
      }),
    );
  }

  /// Every pack drafted: each player's pool to look at in turn.
  Widget _done(BuildContext context, AppLocalizations l10n) => Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text(l10n.draftDone),
          actions: [ExitButton(message: l10n.exitDraftDone)],
        ),
        body: ListView(
          children: [
            for (var seat = 0; seat < widget.players; seat++)
              ListTile(
                key: ValueKey('hotseatPool-$seat'),
                leading: const Icon(Icons.person),
                title: Text(_nameOf(l10n, seat)),
                subtitle: Text(l10n.cardsCount(widget.draft.pools[seat].length)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (context) => DraftTableView(
                    seat: widget.draft.seatView(seat, nameOf: (s) => _nameOf(l10n, s)),
                    play: widget.play,
                    onPick: (_) {},
                  ),
                )),
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton(
                key: const Key('hotseatBack'),
                onPressed: () => context.go(playPath),
                child: Text(l10n.backToPlay),
              ),
            ),
          ],
        ),
      );
}
