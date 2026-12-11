import 'dart:math';

import '../../../l10n/app_localizations.dart';
import '../../catalog/domain/models.dart';
import '../../draft/domain/draft_session.dart';
import '../../packs/domain/pack_source.dart';
import '../../pools/domain/play_pool.dart';
import '../../pools/domain/pool.dart';
import '../../pools/presentation/pool_widgets.dart';
import 'chaos_pack_source.dart';

/// One booster of a custom game: a pool's, of one of its kinds (the
/// pool's first without).
typedef PlayBooster = ({String poolId, String? booster});

/// A game as the Play page and the room set it up: draft or sealed; from
/// one pool and one of its formats ([poolId], [formatId]); or booster by
/// booster, each a pool's and a kind's ([boosters]); or chaos, each
/// booster from a pool drawn at random among [chaosPools]; how many
/// boosters each player gets then ([count]), how many seats a draft has,
/// how many people share the device.
class PlaySetup {
  const PlaySetup({
    required this.kind,
    this.poolId,
    this.formatId,
    this.boosters = const [],
    this.chaosPools = const [],
    this.count = 6,
    this.seats = 8,
    this.players = 1,
    this.synchronous = true,
  });

  /// Read back from a route's query, as [toQuery] wrote it.
  factory PlaySetup.fromQuery(Map<String, String> query, {FormatKind? kind}) => PlaySetup(
    kind: kind ?? FormatKind.values.asNameMap()[query['kind']] ?? FormatKind.sealed,
    poolId: query['pool'],
    formatId: query['format'],
    boosters: [
      for (final part in (query['boosters'] ?? '').split(',').where((p) => p.isNotEmpty))
        () {
          final [pool, ...rest] = part.split('|');
          return (
            poolId: Uri.decodeComponent(pool),
            booster: rest.isEmpty ? null : Uri.decodeComponent(rest.join('|')),
          );
        }(),
    ],
    chaosPools: [
      for (final id in (query['pools'] ?? '').split(','))
        if (id.isNotEmpty) Uri.decodeComponent(id),
    ],
    count: int.tryParse(query['count'] ?? '') ?? 6,
    seats: int.tryParse(query['seats'] ?? '') ?? 8,
    players: int.tryParse(query['players'] ?? '') ?? 1,
    synchronous: query['sync'] != '0',
  );

  final FormatKind kind;
  final String? poolId;
  final String? formatId;
  final List<PlayBooster> boosters;
  final List<String> chaosPools;
  final int count;
  final int seats;
  final int players;

  /// Whether a draft's packs move on together, everyone waited for; else
  /// each pack moves on as its holder is done, queueing up.
  final bool synchronous;

  /// One pool, one of its formats.
  bool get single => poolId != null;

  /// Booster by booster, as listed.
  bool get ordered => boosters.isNotEmpty;

  /// Whether the game is set: a pool, boosters or chaos pools chosen.
  bool get chosen => single || ordered || chaosPools.isNotEmpty;

  /// The pools to load: the one, the boosters' (each once), or chaos's.
  List<String> get loadIds => single
      ? [poolId!]
      : ordered
      ? {for (final b in boosters) b.poolId}.toList()
      : chaosPools;

  PlaySetup copyWith({
    FormatKind? kind,
    String? poolId,
    String? formatId,
    List<PlayBooster>? boosters,
    List<String>? chaosPools,
    int? count,
    int? seats,
    int? players,
    bool? synchronous,
  }) => PlaySetup(
    kind: kind ?? this.kind,
    poolId: poolId ?? this.poolId,
    formatId: formatId ?? this.formatId,
    boosters: boosters ?? this.boosters,
    chaosPools: chaosPools ?? this.chaosPools,
    count: count ?? this.count,
    seats: seats ?? this.seats,
    players: players ?? this.players,
    synchronous: synchronous ?? this.synchronous,
  );

  Map<String, String> toQuery() => {
    'kind': kind.name,
    'pool': ?poolId,
    'format': ?formatId,
    if (boosters.isNotEmpty)
      'boosters': [
        for (final b in boosters)
          [Uri.encodeComponent(b.poolId), if (b.booster case final name?) Uri.encodeComponent(name)].join('|'),
      ].join(','),
    if (chaosPools.isNotEmpty) 'pools': chaosPools.map(Uri.encodeComponent).join(','),
    'count': '$count',
    'seats': '$seats',
    'players': '$players',
    if (!synchronous) 'sync': '0',
  };

  /// The format of [play] this plays: the one asked for, else its first
  /// of the kind; null when it has none.
  PlayFormat? formatOf(PlayPool play) {
    final formats = play.pool.playFormats.where((f) => f.kind == kind);
    return formats.where((f) => f.id == formatId).firstOrNull ?? formats.firstOrNull;
  }

  /// The pool the game is of, when it is of one: the single pool, or the
  /// one every booster comes from.
  PlayPool? mainPlay(List<PlayPool> plays) => plays.length == 1 ? plays.single : null;

  PlayPool _playOf(List<PlayPool> plays, String id) => plays.firstWhere((p) => p.pool.id == id);

  /// Whether [plays] can give [players] people their boosters: a single
  /// pool must hold enough for its format; several pools deal on and on.
  bool canPlay(List<PlayPool> plays, {int players = 1, PlayFormat? format}) {
    if (ordered) return boosters.every((b) => _playOf(plays, b.poolId).boosterPlay(b.booster ?? '') != null);
    if (!single) return plays.any((p) => p.defaultBooster != null);
    final play = plays.single;
    final f = format ?? formatOf(play);
    return f != null && play.canPlay(f, players: players);
  }

  /// How many boosters each player gets.
  int countFor(List<PlayPool> plays, {PlayFormat? format}) => single
      ? (format ?? formatOf(plays.single))?.rounds.length ?? 0
      : ordered
      ? boosters.length
      : count;

  /// The sources of the boosters listed, one per pool and kind, shared.
  List<PackSource> _orderedSources(List<PlayPool> plays) {
    final sources = <PlayBooster, PackSource>{};
    return [
      for (final b in boosters) sources[b] ??= _playOf(plays, b.poolId).boosterPlay(b.booster ?? '')!.newSource(),
    ];
  }

  /// A sealed deal: one player's boosters, fresh each call.
  List<List<CardData>> Function() sealedDeal(List<PlayPool> plays, {PlayFormat? format}) {
    if (single) return dealOf(plays.single, format ?? formatOf(plays.single)!);
    if (ordered) {
      final sources = _orderedSources(plays);
      return () => [for (final source in sources) source.nextPack()];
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
    if (ordered) return () => [for (final source in _orderedSources(plays)) DraftRound(source)];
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

  /// What the game is called: the pool's name (a custom pick of its
  /// boosters told so), or how its boosters come.
  String label(AppLocalizations l10n, List<PlayPool> plays) {
    if (single) return plays.single.name;
    if (ordered) {
      final main = mainPlay(plays);
      return main == null ? l10n.sourceMultiple : '${main.name} · ${l10n.customFormat}';
    }
    return l10n.sourceChaos;
  }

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
