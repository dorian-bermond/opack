import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/game_icon.dart';
import '../../catalog/domain/models.dart';
import '../../catalog/presentation/home_screen.dart';
import '../../pools/data/pool_repository.dart';
import '../../pools/domain/pool.dart';
import '../domain/play_setup.dart';

/// Where the boosters come from: one pool and one of its formats; chosen
/// booster by booster, each a pool's and a kind's; or chaos, each booster
/// from a pool drawn at random among those ticked.
enum PlaySource { single, custom, chaos }

/// The game's setup, in the room's lobby: draft or sealed, then where
/// the boosters come from; [onChanged] gets the game as set at every
/// change, chosen or not yet. [initial] is what the host arrived with.
class PlaySetupFields extends ConsumerStatefulWidget {
  const PlaySetupFields({super.key, required this.initial, required this.onChanged});

  final PlaySetup initial;
  final void Function(PlaySetup setup) onChanged;

  @override
  ConsumerState<PlaySetupFields> createState() => _PlaySetupFieldsState();
}

class _PlaySetupFieldsState extends ConsumerState<PlaySetupFields> {
  late FormatKind _kind = widget.initial.kind;
  late PlaySource _source = widget.initial.ordered
      ? PlaySource.custom
      : widget.initial.chaosPools.isNotEmpty
      ? PlaySource.chaos
      : PlaySource.single;
  late String? _poolId = widget.initial.poolId;
  late String? _formatId = widget.initial.formatId;
  Game _game = Game.mtg;

  /// Chaos: the pools drawn from, by game; all of them until unticked.
  final Map<Game, Set<String>> _chaosPools = {};

  /// Custom: the booster of each pack, in order, by game.
  final Map<Game, List<PlayBooster>> _sequence = {};
  late int _seats = widget.initial.seats;
  late bool _synchronous = widget.initial.synchronous;
  late int _packs = widget.initial.ordered ? widget.initial.boosters.length : 6;
  late int _rounds = widget.initial.ordered ? widget.initial.boosters.length : 3;

  bool get _draft => _kind == FormatKind.draft;
  int get _count => _draft ? _rounds : _packs;

  List<Pool> _playable(List<Pool> all) => [
    for (final p in all)
      if (p.sources.isNotEmpty) p,
  ];

  Set<String> _chosenChaos(List<Pool> ofGame) => _chaosPools[_game] ?? {for (final p in ofGame) p.id};

  /// Every booster the pools of the game offer: a pool's, of a kind (an
  /// older pool without kinds offers its one booster).
  List<PlayBooster> _offered(List<Pool> ofGame) => [
    for (final p in ofGame)
      if (p.boosters.isEmpty)
        (poolId: p.id, booster: BoosterDef.defaultName)
      else
        for (final b in p.boosters) (poolId: p.id, booster: b.name),
  ];

  /// The booster of each pack, the list grown or cut to [_count], the
  /// last one chosen (or the first offered) filling in.
  List<PlayBooster> _chosenSequence(List<Pool> ofGame) {
    final offered = _offered(ofGame);
    if (offered.isEmpty) return const [];
    final chosen = [...?_sequence[_game]]..removeWhere((b) => !offered.contains(b));
    while (chosen.length < _count) {
      chosen.add(chosen.isEmpty ? offered.first : chosen.last);
    }
    return chosen.sublist(0, _count);
  }

  /// The game of the pools: as picked, or the first with pools when
  /// none of the game picked exist.
  Game _gameOf(List<Pool> pools) {
    final games = {for (final p in pools) p.game};
    if (games.isNotEmpty && !games.contains(_game)) _game = games.first;
    return _game;
  }

  /// The game as set, nothing chosen yet when the pool or the game is
  /// still to pick.
  PlaySetup _setup(List<Pool> pools) {
    final game = _gameOf(pools);
    final ofGame = [
      for (final p in pools)
        if (p.game == game) p,
    ];
    final pool = pools.where((p) => p.id == _poolId).firstOrNull;
    return PlaySetup(
      kind: _kind,
      poolId: _source == PlaySource.single && pool != null && _formatId != null ? _poolId : null,
      formatId: _source == PlaySource.single ? _formatId : null,
      boosters: _source == PlaySource.custom ? _chosenSequence(ofGame) : const [],
      chaosPools: _source == PlaySource.chaos
          ? [
              for (final p in ofGame)
                if (_chosenChaos(ofGame).contains(p.id)) p.id,
            ]
          : const [],
      count: _count,
      seats: _seats,
      players: widget.initial.players,
      synchronous: _synchronous,
    );
  }

  /// Applies [change] and tells of the game as set then.
  void _change(List<Pool> pools, void Function() change) {
    setState(change);
    widget.onChanged(_setup(pools));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return ref
        .watch(poolsProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Text('$e'),
          data: (all) {
            final pools = _playable(all);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Draft or sealed.
                Text(l10n.playFormat, style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                SegmentedButton<FormatKind>(
                  key: const Key('playKind'),
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(value: FormatKind.draft, icon: const Icon(Icons.groups), label: Text(l10n.modeDraft)),
                    ButtonSegment(
                      value: FormatKind.sealed,
                      icon: const Icon(Icons.inventory_2),
                      label: Text(l10n.modeSealed),
                    ),
                  ],
                  selected: {_kind},
                  onSelectionChanged: (s) => _change(pools, () {
                    _kind = s.single;
                    _formatId = null;
                  }),
                ),
                const SizedBox(height: 20),
                // Where the boosters come from.
                Text(l10n.playSource, style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                SegmentedButton<PlaySource>(
                  key: const Key('playSource'),
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: PlaySource.single,
                      icon: const Icon(Icons.style),
                      label: Text(l10n.sourceSingle),
                    ),
                    ButtonSegment(
                      value: PlaySource.custom,
                      icon: const Icon(Icons.view_carousel),
                      label: Text(l10n.customFormat),
                    ),
                    ButtonSegment(
                      value: PlaySource.chaos,
                      icon: const Icon(Icons.shuffle),
                      label: Text(l10n.sourceChaos),
                    ),
                  ],
                  selected: {_source},
                  onSelectionChanged: (s) => _change(pools, () => _source = s.single),
                ),
                const SizedBox(height: 4),
                Text(switch (_source) {
                  PlaySource.single => l10n.sourceSingleHint,
                  PlaySource.custom => l10n.customFormatHint,
                  PlaySource.chaos => l10n.chaosHint,
                }, style: theme.textTheme.bodySmall),
                const SizedBox(height: 12),
                if (pools.isEmpty)
                  Text(l10n.noPools)
                else if (_source == PlaySource.single)
                  ..._poolOptions(l10n, theme, pools)
                else
                  ..._gameOptions(l10n, theme, pools),
              ],
            );
          },
        );
  }

  /// A pool, then one of its formats of the kind chosen.
  List<Widget> _poolOptions(AppLocalizations l10n, ThemeData theme, List<Pool> pools) {
    final pool = pools.where((p) => p.id == _poolId).firstOrNull;
    final formats = pool == null ? const <PlayFormat>[] : pool.playFormats.where((f) => f.kind == _kind).toList();
    if (pool != null && _formatId != null && !formats.any((f) => f.id == _formatId)) _formatId = null;
    _formatId ??= formats.firstOrNull?.id;
    return [
      DropdownButtonFormField<String>(
        key: const Key('playPool'),
        initialValue: _poolId,
        isExpanded: true,
        decoration: InputDecoration(labelText: l10n.choosePool, border: const OutlineInputBorder()),
        items: [for (final p in pools) _poolItem(p)],
        onChanged: (id) => _change(pools, () {
          _poolId = id;
          final chosen = pools.where((p) => p.id == id).firstOrNull;
          _formatId = chosen?.playFormats.where((f) => f.kind == _kind).firstOrNull?.id;
        }),
      ),
      const SizedBox(height: 12),
      if (pool != null)
        formats.isEmpty
            ? Text(l10n.noFormatOfKind, style: TextStyle(color: theme.colorScheme.error))
            : DropdownButtonFormField<String>(
                key: ValueKey('playFormat-${pool.id}-${_kind.name}'),
                initialValue: _formatId,
                decoration: InputDecoration(labelText: l10n.playFormat, border: const OutlineInputBorder()),
                items: [
                  for (final f in formats)
                    DropdownMenuItem(
                      value: f.id,
                      child: Text('${f.name} · ${f.rounds.map((r) => r.booster).join(', ')}'),
                    ),
                ],
                onChanged: (id) => _change(pools, () => _formatId = id),
              ),
      if (_draft) ..._seatsOptions(l10n, theme, pools),
    ];
  }

  DropdownMenuItem<String> _poolItem(Pool p) => DropdownMenuItem(
    value: p.id,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GameIcon(p.game, size: 18),
        const SizedBox(width: 8),
        Flexible(child: Text(p.name, overflow: TextOverflow.ellipsis)),
      ],
    ),
  );

  /// Custom or chaos: the game, how many boosters, then the booster of
  /// each pack in order, or the pools drawn from.
  List<Widget> _gameOptions(AppLocalizations l10n, ThemeData theme, List<Pool> pools) {
    final games = {for (final p in pools) p.game};
    final game = _gameOf(pools);
    final ofGame = [
      for (final p in pools)
        if (p.game == game) p,
    ];
    final offered = _offered(ofGame);
    String nameOf(PlayBooster b) => '${ofGame.firstWhere((p) => p.id == b.poolId).name} · ${b.booster}';
    return [
      SegmentedButton<Game>(
        key: const Key('playGame'),
        showSelectedIcon: false,
        segments: [
          for (final g in Game.values)
            ButtonSegment(value: g, icon: GameIcon(g, size: 18), label: Text(g.shortLabel), enabled: games.contains(g)),
        ],
        selected: {_game},
        onSelectionChanged: (s) => _change(pools, () => _game = s.single),
      ),
      const SizedBox(height: 12),
      _counter(
        name: 'chaosCount',
        label: _draft ? l10n.draftRounds : l10n.boostersPerPlayer,
        value: _count,
        min: 1,
        max: 12,
        onChanged: (v) => _change(pools, () => _draft ? _rounds = v : _packs = v),
      ),
      const SizedBox(height: 8),
      if (_source == PlaySource.custom) ...[
        for (final (i, chosen) in _chosenSequence(ofGame).indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: DropdownButtonFormField<PlayBooster>(
              key: ValueKey('sequencePool-$i'),
              initialValue: chosen,
              isExpanded: true,
              decoration: InputDecoration(labelText: l10n.boosterOf(i + 1, _count), border: const OutlineInputBorder()),
              items: [
                for (final b in offered)
                  DropdownMenuItem(
                    value: b,
                    child: Text(nameOf(b), overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (picked) => _change(pools, () {
                final next = _chosenSequence(ofGame);
                next[i] = picked ?? chosen;
                _sequence[_game] = next;
              }),
            ),
          ),
      ] else ...[
        Text(l10n.chaosPools, style: theme.textTheme.labelLarge),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final p in ofGame)
              FilterChip(
                key: ValueKey('chaosPool-${p.id}'),
                label: Text(p.name),
                selected: _chosenChaos(ofGame).contains(p.id),
                onSelected: (on) => _change(pools, () {
                  final next = {..._chosenChaos(ofGame)};
                  on ? next.add(p.id) : next.remove(p.id);
                  _chaosPools[_game] = next;
                }),
              ),
          ],
        ),
      ],
      if (_draft) ..._seatsOptions(l10n, theme, pools),
    ];
  }

  /// A draft's table: bots in the seats nobody takes.
  List<Widget> _seatsOptions(AppLocalizations l10n, ThemeData theme, List<Pool> pools) => [
    const SizedBox(height: 12),
    _counter(
      name: 'playSeats',
      label: l10n.seats,
      value: _seats,
      min: widget.initial.players.clamp(2, 8),
      max: 8,
      onChanged: (v) => _change(pools, () => _seats = v),
    ),
    Text(l10n.seatsHint, style: theme.textTheme.bodySmall),
    SwitchListTile(
      key: const Key('playSynchronous'),
      contentPadding: EdgeInsets.zero,
      title: Text(l10n.synchronousDraft),
      subtitle: Text(l10n.synchronousDraftHint),
      value: _synchronous,
      onChanged: (on) => _change(pools, () => _synchronous = on),
    ),
  ];

  /// A number stepped by two buttons, `<name>-less`, `<name>-more`, the
  /// value under `<name>-value`.
  Widget _counter({
    required String name,
    required String label,
    required int value,
    required int min,
    required int max,
    required ValueChanged<int> onChanged,
  }) => Row(
    key: Key(name),
    children: [
      Expanded(child: Text(label)),
      IconButton(
        key: Key('$name-less'),
        icon: const Icon(Icons.remove),
        onPressed: value > min ? () => onChanged(value - 1) : null,
      ),
      Text('$value', key: Key('$name-value')),
      IconButton(
        key: Key('$name-more'),
        icon: const Icon(Icons.add),
        onPressed: value < max ? () => onChanged(value + 1) : null,
      ),
    ],
  );
}
