import 'dart:math';

import '../../../l10n/app_localizations.dart';
import '../../catalog/domain/models.dart';
import '../../draft/domain/draft_session.dart';
import '../../packs/domain/pack_source.dart';
import '../../pools/domain/play_pool.dart';
import '../../pools/domain/pool.dart';
import '../../pools/presentation/pool_widgets.dart';
import 'chaos_pack_source.dart';

/// A game as the Play page set it up: draft or sealed; from one pool and
/// one of its formats ([poolId], [formatId]), or from several pools, one
/// per booster in order ([ordered]) or drawn at random among them
/// (chaos); how many boosters each player gets then ([count]), how many
/// seats a draft has, how many people share the device.
class PlaySetup {
  const PlaySetup({
    required this.kind,
    this.poolId,
    this.formatId,
    this.poolIds = const [],
    this.ordered = false,
    this.count = 6,
    this.seats = 8,
    this.players = 1,
  });

  /// Read back from a route's query, as [toQuery] wrote it.
  factory PlaySetup.fromQuery(Map<String, String> query, {FormatKind? kind}) => PlaySetup(
        kind: kind ?? FormatKind.values.asNameMap()[query['kind']] ?? FormatKind.sealed,
        poolId: query['pool'],
        formatId: query['format'],
        poolIds: [for (final id in (query['pools'] ?? '').split(',')) if (id.isNotEmpty) id],
        ordered: query['ordered'] == '1',
        count: int.tryParse(query['count'] ?? '') ?? 6,
        seats: int.tryParse(query['seats'] ?? '') ?? 8,
        players: int.tryParse(query['players'] ?? '') ?? 1,
      );

  final FormatKind kind;
  final String? poolId;
  final String? formatId;
  final List<String> poolIds;
  final bool ordered;
  final int count;
  final int seats;
  final int players;

  /// One pool, one of its formats.
  bool get single => poolId != null;

  /// The pools to load: the one, or the ones listed.
  List<String> get loadIds => poolId != null ? [poolId!] : poolIds;

  Map<String, String> toQuery() => {
        'kind': kind.name,
        'pool': ?poolId,
        'format': ?formatId,
        if (poolIds.isNotEmpty) 'pools': poolIds.join(','),
        if (ordered) 'ordered': '1',
        'count': '$count',
        'seats': '$seats',
        'players': '$players',
      };

  /// The format of [play] this plays: the one asked for, else its first
  /// of the kind; null when it has none.
  PlayFormat? formatOf(PlayPool play) {
    final formats = play.pool.playFormats.where((f) => f.kind == kind);
    return formats.where((f) => f.id == formatId).firstOrNull ?? formats.firstOrNull;
  }

  /// Whether [plays] can give [players] people their boosters: a single
  /// pool must hold enough for its format; several pools deal on and on.
  bool canPlay(List<PlayPool> plays, {int players = 1, PlayFormat? format}) {
    if (!single) return plays.any((p) => p.defaultBooster != null);
    final play = plays.single;
    final f = format ?? formatOf(play);
    return f != null && play.canPlay(f, players: players);
  }

  /// How many boosters each player gets.
  int countFor(List<PlayPool> plays, {PlayFormat? format}) =>
      single ? (format ?? formatOf(plays.single))?.rounds.length ?? 0 : (ordered ? plays.length : count);

  /// A sealed deal: one player's boosters, fresh each call.
  List<List<CardData>> Function() sealedDeal(List<PlayPool> plays, {PlayFormat? format}) {
    if (single) return dealOf(plays.single, format ?? formatOf(plays.single)!);
    final sources = <PlayPool, PackSource>{};
    if (ordered) {
      return () => [
            for (final p in plays)
              if (p.defaultBooster case final booster?) (sources[p] ??= booster.newSource()).nextPack(),
          ];
    }
    final chaos = ChaosPackSource([
      for (final p in plays)
        if (p.defaultBooster case final booster?) booster.newSource(),
    ]);
    return () => [for (var i = 0; i < count; i++) chaos.nextPack()];
  }

  /// A draft's rounds, their sources fresh each call.
  List<DraftRound> Function() draftRounds(List<PlayPool> plays, {PlayFormat? format}) {
    if (single) return roundsOf(plays.single, format ?? formatOf(plays.single)!);
    if (ordered) {
      return () {
        final sources = <PlayPool, PackSource>{};
        return [
          for (final p in plays)
            if (p.defaultBooster case final booster?) DraftRound(sources[p] ??= booster.newSource()),
        ];
      };
    }
    return () {
      final chaos = ChaosPackSource([
        for (final p in plays)
          if (p.defaultBooster case final booster?) booster.newSource(),
      ]);
      return [for (var i = 0; i < count; i++) DraftRound(chaos)];
    };
  }

  /// The seats of a draft's table: as asked, never fewer than the people,
  /// never more than a single pool can deal to.
  int tableSeats(List<PlayPool> plays, {PlayFormat? format}) {
    final asked = max(seats, players);
    if (!single) return asked.clamp(2, 8);
    final f = format ?? formatOf(plays.single);
    return f == null ? 0 : asked.clamp(0, plays.single.seatsForFormat(f));
  }

  /// What the game is called: the pool's name, or how its boosters come.
  String label(AppLocalizations l10n, List<PlayPool> plays) =>
      single ? plays.single.name : (ordered ? l10n.sourceMultiple : l10n.sourceChaos);

  /// The line under a sealed deal's title.
  String subtitle(AppLocalizations l10n, List<PlayPool> plays, {PlayFormat? format}) => [
        label(l10n, plays),
        if (single) plays.single.pool.config.label(l10n),
        l10n.packsCount(countFor(plays, format: format)),
      ].join(' · ');

  /// [play]'s deal by [format]: one source per booster kind, shared.
  static List<List<CardData>> Function() dealOf(PlayPool play, PlayFormat format) {
    final sources = <String, PackSource>{};
    return () => [
          for (final round in format.rounds)
            (sources[round.booster] ??= play.boosterPlay(round.booster)!.newSource()).nextPack(),
        ];
  }

  /// [play]'s draft rounds by [format].
  static List<DraftRound> Function() roundsOf(PlayPool play, PlayFormat format) => () {
        final sources = <String, PackSource>{};
        return [
          for (final round in format.rounds)
            DraftRound(
              sources[round.booster] ??= play.boosterPlay(round.booster)!.newSource(),
              picks: round.picks,
              burn: round.burn,
            ),
        ];
      };
}
