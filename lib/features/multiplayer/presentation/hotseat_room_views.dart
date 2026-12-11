import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/exit_button.dart';
import '../../catalog/domain/models.dart';
import '../../draft/presentation/draft_pool_panel.dart';
import '../../play/presentation/hotseat_cover.dart';
import '../../pools/domain/play_pool.dart';
import '../../sealed/presentation/sealed_screen.dart';
import '../data/room_host.dart';
import 'draft_table_view.dart';

/// A room's sealed deal for the people sharing this device: each in
/// turn takes it, sees their own packs, hands it on.
class HotseatRoomSealed extends StatefulWidget {
  const HotseatRoomSealed({super.key, required this.host, required this.game, required this.play, required this.title});

  final RoomHost host;
  final Game game;
  final PlayPool? play;
  final String title;

  @override
  State<HotseatRoomSealed> createState() => _HotseatRoomSealedState();
}

class _HotseatRoomSealedState extends State<HotseatRoomSealed> {
  int _player = 0;
  bool _shown = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final deals = widget.host.localPacks ?? const [];
    final players = deals.length;
    if (_player >= players) {
      return Scaffold(
        appBar: AppBar(automaticallyImplyLeading: false, title: Text(l10n.sealedPool)),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.hotseatDone),
              const SizedBox(height: 16),
              FilledButton(
                key: const Key('hotseatBack'),
                onPressed: () => context.go(playPath),
                child: Text(l10n.backToPlay),
              ),
            ],
          ),
        ),
      );
    }
    if (!_shown) {
      return HotseatCover(
        player: _player + 1,
        players: players,
        detail: '${widget.title} · ${l10n.packsCount(deals[_player].length)}',
        exitMessage: l10n.exitSealed,
        onShow: () => setState(() => _shown = true),
      );
    }
    final deal = deals[_player];
    return Stack(
      children: [
        SealedView(
          key: ValueKey('hotseatSealed-$_player'),
          game: widget.game,
          play: widget.play,
          title: '${l10n.sealedPool} · ${l10n.playerN(_player + 1)}',
          subtitle: '${widget.title} · ${l10n.packsCount(deal.length)}',
          deal: () => deal,
          canRedeal: false,
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: FilledButton.icon(
            key: const Key('hotseatNext'),
            icon: const Icon(Icons.navigate_next),
            label: Text(_player + 1 < players ? l10n.nextPlayer : l10n.finish),
            onPressed: () => setState(() {
              _player++;
              _shown = false;
            }),
          ),
        ),
      ],
    );
  }
}

/// A room's draft for the people sharing this device: the local seat
/// waited on takes the device, picks, hands it on; everyone else (the
/// players elsewhere, the bots) plays through the room.
class HotseatRoomDraft extends StatefulWidget {
  const HotseatRoomDraft({super.key, required this.host, required this.play, required this.label});

  final RoomHost host;
  final PlayPool? play;
  final String label;

  @override
  State<HotseatRoomDraft> createState() => _HotseatRoomDraftState();
}

class _HotseatRoomDraftState extends State<HotseatRoomDraft> {
  /// The seat holding the device, shown its pack; null between two.
  int? _shown;

  /// Each local seat's piles, as its player sorted them.
  final _layouts = <int, DraftPoolLayout>{};
  DraftPoolLayout _layoutOf(int seat) => _layouts[seat] ??= DraftPoolLayout();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final host = widget.host;
    final locals = host.localSeatList;
    final players = locals.length;
    if (host.draftFinished) return _done(context, l10n, host);
    final waiting = host.waitingLocal;
    final view0 = host.seatView(host.hostSeat);
    final header = l10n.draftHeader(view0.round, view0.rounds, view0.pick);
    if (waiting.isEmpty) {
      // Everyone here is done for the pass: the others are waited on.
      return Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text(header),
          actions: [ExitButton(message: l10n.exitDraft)],
        ),
        body: Center(child: Text(l10n.waitingFor(view0.waiting.join(', ')), key: const Key('hotseatWaiting'))),
      );
    }
    // The device goes round the local seats in their order.
    final next = locals.firstWhere(waiting.contains);
    if (_shown != next) {
      return HotseatCover(
        player: locals.indexOf(next) + 1,
        players: players,
        detail: header,
        exitMessage: l10n.exitDraft,
        onShow: () => setState(() => _shown = next),
      );
    }
    return DraftTableView(
      key: ValueKey('hotseatDraft-$next'),
      seat: host.seatView(next),
      title: '$header · ${host.nameOf(next)}',
      label: widget.label,
      play: widget.play,
      layout: _layoutOf(next),
      players: host.players,
      onUndo: () async {
        await host.undo(next);
        if (mounted) setState(() {});
      },
      onPick: (id) async {
        await host.pick(next, id);
        // Done for the pass: the device goes to the next one waited on.
        if (mounted && (host.draftFinished || !host.waitingLocal.contains(next))) setState(() => _shown = null);
      },
    );
  }

  /// Every pack drafted: each local player's pool to look at in turn.
  Widget _done(BuildContext context, AppLocalizations l10n, RoomHost host) => Scaffold(
    appBar: AppBar(
      automaticallyImplyLeading: false,
      title: Text(l10n.draftDone),
      actions: [ExitButton(message: l10n.exitDraftDone)],
    ),
    body: ListView(
      children: [
        for (final seat in host.localSeatList)
          ListTile(
            key: ValueKey('hotseatPool-$seat'),
            leading: const Icon(Icons.person),
            title: Text(host.nameOf(seat)),
            subtitle: Text(l10n.cardsCount(host.seatView(seat).pool.length)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (context) => DraftTableView(
                  seat: host.seatView(seat),
                  play: widget.play,
                  layout: _layoutOf(seat),
                  onPick: (_) {},
                ),
              ),
            ),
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
