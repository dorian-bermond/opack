import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router.dart';
import '../../../l10n/app_localizations.dart';
import '../../catalog/domain/models.dart';
import '../../pools/domain/play_pool.dart';
import '../../pools/presentation/pool_loader.dart';
import '../../sealed/presentation/sealed_screen.dart';
import '../domain/play_setup.dart';
import 'hotseat_cover.dart';

/// A sealed game from the Play page, as [setup] says: one pool's format,
/// or boosters from several pools; for one player, or for several
/// sharing the device in turn.
class PlaySealedScreen extends StatelessWidget {
  const PlaySealedScreen({super.key, required this.setup});

  final PlaySetup setup;

  @override
  Widget build(BuildContext context) => PoolsLoader(
        poolIds: setup.loadIds,
        builder: (context, plays) {
          final l10n = AppLocalizations.of(context);
          final game = plays.first.pool.game;
          final play = setup.single ? plays.single : null;
          if (!setup.canPlay(plays, players: setup.players)) {
            return PoolTooSmall(pool: plays.first, neededPacks: setup.countFor(plays) * setup.players);
          }
          final deal = setup.sealedDeal(plays);
          final subtitle = setup.subtitle(l10n, plays);
          if (setup.players == 1) {
            return SealedView(game: game, play: play, title: l10n.sealedPool, subtitle: subtitle, deal: deal);
          }
          return _HotseatSealed(game: game, play: play, subtitle: subtitle, deal: deal, players: setup.players);
        },
      );
}

/// Several players at one device: each in turn takes it, sees their own
/// deal, and hands it on; the deals are dealt up front, once.
class _HotseatSealed extends StatefulWidget {
  const _HotseatSealed({
    required this.game,
    required this.play,
    required this.subtitle,
    required this.deal,
    required this.players,
  });

  final Game game;
  final PlayPool? play;
  final String subtitle;
  final List<List<CardData>> Function() deal;
  final int players;

  @override
  State<_HotseatSealed> createState() => _HotseatSealedState();
}

class _HotseatSealedState extends State<_HotseatSealed> {
  late final List<List<List<CardData>>> _deals = [for (var p = 0; p < widget.players; p++) widget.deal()];
  int _player = 0;
  bool _shown = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_player >= widget.players) {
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
        players: widget.players,
        detail: widget.subtitle,
        exitMessage: l10n.exitSealed,
        onShow: () => setState(() => _shown = true),
      );
    }
    final deal = _deals[_player];
    return Stack(
      children: [
        SealedView(
          key: ValueKey('hotseatSealed-$_player'),
          game: widget.game,
          play: widget.play,
          title: '${l10n.sealedPool} · ${l10n.playerN(_player + 1)}',
          subtitle: widget.subtitle,
          deal: () => deal,
          canRedeal: false,
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: FilledButton.icon(
            key: const Key('hotseatNext'),
            icon: const Icon(Icons.navigate_next),
            label: Text(_player + 1 < widget.players ? l10n.nextPlayer : l10n.finish),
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
