import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../draft/domain/draft_session.dart';
import '../../draft/presentation/draft_pack_view.dart';
import '../../draft/presentation/draft_pool_panel.dart';
import '../../pools/domain/play_pool.dart';
import '../domain/protocol.dart';

/// One seat of a draft played with others: the pack in hand to pick
/// from and the pool so far, who the pass waits on, and the pool once
/// it is over. The same for the host and for a player, fed by a
/// [SeatView].
class DraftTableView extends StatelessWidget {
  const DraftTableView({
    super.key,
    required this.seat,
    required this.onPick,
    this.title,
    this.play,
    this.label = '',
    this.layout,
    this.players,
    this.onUndo,
  });

  /// The seat as the room last told it, `null` until it does.
  final SeatView? seat;
  final void Function(String cardId) onPick;
  final String? title;

  /// The pool drafted, for its booster's picture and the cards' details;
  /// a plain pack showing [label] without it (a player who only joined).
  final PlayPool? play;
  final String label;

  /// The seat's piles as sorted so far, kept by the screen across picks.
  final DraftPoolLayout? layout;

  /// The people at the table, for the synchronous view.
  final List<RoomPlayer>? players;

  /// Takes the seat's last pick back.
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final view = seat;
    if (view == null) return const Center(child: CircularProgressIndicator());
    if (view.finished) {
      return Scaffold(
        appBar: AppBar(title: Text('${l10n.draftDone} · ${l10n.cardsCount(view.pool.length)}')),
        body: DraftPoolPanel(cards: view.pool, play: play, layout: layout, fill: true),
      );
    }
    final waiting = view.remaining == 0;
    final phase = view.phase == DraftPhase.pick ? l10n.pickPhase(view.remaining) : l10n.burnPhase(view.remaining);
    return DraftPackView(
      title: title ?? l10n.draftHeader(view.round, view.rounds, view.pick),
      status: waiting ? l10n.waitingFor(view.waiting.join(', ')) : phase,
      round: view.round,
      pick: view.pick,
      pack: view.pack,
      pool: view.pool,
      play: play,
      label: label,
      enabled: !waiting,
      exitMessage: l10n.exitDraft,
      layout: layout,
      pickedNow: waiting ? view.history.lastOrNull?.taken ?? const [] : const [],
      wheel: view.wheel,
      wheelUnseen: view.wheelUnseen,
      history: view.history,
      overview: view.overview,
      players: players,
      done: view.done.toSet(),
      synchronous: view.synchronous,
      onUndo: view.canUndo && onUndo != null ? onUndo : null,
      onPick: (card) => onPick(card.id),
    );
  }
}
