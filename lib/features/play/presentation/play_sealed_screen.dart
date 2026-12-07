import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router.dart';
import '../../../l10n/app_localizations.dart';
import '../../catalog/domain/models.dart';
import '../../packs/domain/pack_source.dart';
import '../../pools/domain/play_pool.dart';
import '../../pools/domain/pool.dart';
import '../../pools/presentation/pool_loader.dart';
import '../../pools/presentation/pool_widgets.dart';
import '../../sealed/presentation/sealed_screen.dart';
import '../domain/chaos_pack_source.dart';
import 'hotseat_cover.dart';

/// A sealed game from the Play page: a pool's format, or a chaos deal
/// whose boosters come from several pools at random; for one player, or
/// for several sharing the device in turn.
class PlaySealedScreen extends StatelessWidget {
  const PlaySealedScreen({
    super.key,
    this.poolId,
    this.formatId,
    this.poolIds = const [],
    this.ordered = false,
    this.packs = 6,
    this.players = 1,
  });

  /// The pool and format played; or the pools of the boosters in order
  /// ([ordered]); or, chaos, the pools drawn from and how many boosters
  /// each player gets.
  final String? poolId;
  final String? formatId;
  final List<String> poolIds;
  final bool ordered;
  final int packs;
  final int players;

  @override
  Widget build(BuildContext context) => PoolsLoader(
        poolIds: poolId != null ? [poolId!] : poolIds,
        builder: (context, plays) {
          final l10n = AppLocalizations.of(context);
          final List<List<CardData>> Function() deal;
          final String subtitle;
          final Game game = plays.first.pool.game;
          final PlayPool? play;
          if (poolId != null) {
            play = plays.single;
            final formats = play.pool.playFormats.where((f) => f.kind == FormatKind.sealed);
            final format = formats.where((f) => f.id == formatId).firstOrNull ?? formats.firstOrNull;
            if (format == null || !play.canPlay(format, players: players)) {
              return PoolTooSmall(pool: play, neededPacks: (format?.rounds.length ?? game.sealedPackCount) * players);
            }
            final sources = <String, PackSource>{};
            final pool = play;
            deal = () => [
                  for (final round in format.rounds)
                    (sources[round.booster] ??= pool.boosterPlay(round.booster)!.newSource()).nextPack(),
                ];
            subtitle = [play.name, play.pool.config.label(l10n), l10n.packsCount(format.rounds.length)].join(' · ');
          } else if (ordered) {
            // One source per pool, shared by the boosters it gives.
            play = null;
            final sources = <PlayPool, PackSource>{};
            deal = () => [
                  for (final p in plays)
                    if (p.defaultBooster case final booster?) (sources[p] ??= booster.newSource()).nextPack(),
                ];
            subtitle = [l10n.sourceMultiple, l10n.packsCount(plays.length)].join(' · ');
          } else {
            play = null;
            final chaos = ChaosPackSource([
              for (final p in plays)
                if (p.defaultBooster case final booster?) booster.newSource(),
            ]);
            deal = () => [for (var i = 0; i < packs; i++) chaos.nextPack()];
            subtitle = [l10n.sourceChaos, l10n.packsCount(packs)].join(' · ');
          }
          if (players == 1) {
            return SealedView(game: game, play: play, title: l10n.sealedPool, subtitle: subtitle, deal: deal);
          }
          return _HotseatSealed(game: game, play: play, subtitle: subtitle, deal: deal, players: players);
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
