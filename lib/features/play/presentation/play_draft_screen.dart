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
import '../../pools/domain/play_pool.dart';
import '../../pools/presentation/pool_loader.dart';
import '../domain/play_setup.dart';
import 'hotseat_cover.dart';

/// A draft from the Play page, as [setup] says: one pool's format, or
/// boosters from several pools; alone against bots, or several players
/// sharing the device in turn, bots in the seats left.
class PlayDraftScreen extends StatelessWidget {
  const PlayDraftScreen({super.key, required this.setup});

  final PlaySetup setup;

  @override
  Widget build(BuildContext context) => PoolsLoader(
        poolIds: setup.loadIds,
        builder: (context, plays) {
          final l10n = AppLocalizations.of(context);
          final play = setup.single ? plays.single : null;
          final seats = setup.tableSeats(plays);
          if (!setup.canPlay(plays) || seats < 2 || seats < setup.players) {
            return PoolTooSmall(pool: plays.first, neededPacks: max(2, setup.players) * setup.countFor(plays));
          }
          final rounds = setup.draftRounds(plays);
          if (setup.players == 1) {
            return DraftView(play: play, newSession: () => DraftSession.rounds(rounds(), seats: seats));
          }
          return _HotseatDraft(
            play: play,
            label: setup.label(l10n, plays),
            draft: MultiDraft(rounds(), seats: seats, humans: {for (var s = 0; s < setup.players; s++) s}),
            players: setup.players,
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
