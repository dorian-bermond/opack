import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/game_icon.dart';
import '../../catalog/domain/models.dart';
import '../../catalog/presentation/home_screen.dart';
import '../../pools/data/pool_repository.dart';
import '../../pools/domain/pool.dart';

/// Who plays: alone against bots, several at this device in turn, or a
/// room others join.
enum PlayWho { solo, hotseat, online }

/// Where the boosters come from: one pool and one of its formats; several
/// pools, one chosen for each booster in order; or chaos, each booster
/// from a pool drawn at random among those ticked.
enum PlaySource { single, multiple, chaos }

/// The Play page: who plays, then draft or sealed, then from where;
/// solo and hot-seat games start here, online ones go on to host a room.
class PlayScreen extends ConsumerStatefulWidget {
  const PlayScreen({super.key});

  @override
  ConsumerState<PlayScreen> createState() => _PlayScreenState();
}

class _PlayScreenState extends ConsumerState<PlayScreen> {
  PlayWho _who = PlayWho.solo;
  FormatKind _kind = FormatKind.draft;
  PlaySource _source = PlaySource.single;
  String? _poolId;
  String? _formatId;
  Game _game = Game.mtg;

  /// Chaos: the pools drawn from, by game; all of them until unticked.
  final Map<Game, Set<String>> _chaosPools = {};

  /// Several pools: the pool of each booster, in order, by game.
  final Map<Game, List<String>> _sequence = {};
  int _players = 2;
  int _seats = 8;
  int _packs = 6;
  int _rounds = 3;

  bool get _draft => _kind == FormatKind.draft;
  int get _count => _draft ? _rounds : _packs;

  List<Pool> _playable(List<Pool> all) => [for (final p in all) if (p.sources.isNotEmpty) p];

  Set<String> _chosenChaos(List<Pool> ofGame) => _chaosPools[_game] ?? {for (final p in ofGame) p.id};

  /// The pool of each booster, the list grown or cut to [_count], the
  /// last one chosen (or the game's first pool) filling in.
  List<String> _chosenSequence(List<Pool> ofGame) {
    final chosen = [...?_sequence[_game]];
    chosen.removeWhere((id) => !ofGame.any((p) => p.id == id));
    while (chosen.length < _count) {
      chosen.add(chosen.isEmpty ? ofGame.first.id : chosen.last);
    }
    return chosen.sublist(0, _count);
  }

  void _start(BuildContext context, List<Pool> pools) {
    final players = _who == PlayWho.hotseat ? _players : 1;
    if (_source != PlaySource.single) {
      final ofGame = [for (final p in pools) if (p.game == _game) p];
      final ids = _source == PlaySource.chaos
          ? [for (final p in ofGame) if (_chosenChaos(ofGame).contains(p.id)) p.id]
          : _chosenSequence(ofGame);
      final query = {'game': _game.name, 'pools': ids.join(','), 'players': '$players'};
      if (_source == PlaySource.multiple) query['ordered'] = '1';
      if (_draft) {
        query['rounds'] = '$_rounds';
        query['seats'] = '$_seats';
      } else {
        query['packs'] = '$_packs';
      }
      return context.go(Uri(path: '$playPath/${_kind.name}', queryParameters: query).toString());
    }
    final pool = pools.firstWhere((p) => p.id == _poolId);
    final format = _formatId!;
    switch (_who) {
      case PlayWho.online:
        context.go('${poolModePath(pool.game, pool.id, 'room')}?format=$format');
      case PlayWho.solo:
        context.go('${poolModePath(pool.game, pool.id, _kind.name)}?format=$format');
      case PlayWho.hotseat:
        final query = {'pool': pool.id, 'format': format, 'players': '$players'};
        if (_draft) query['seats'] = '$_seats';
        context.go(Uri(path: '$playPath/${_kind.name}', queryParameters: query).toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.play)),
      body: ref.watch(poolsProvider).when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('$e')),
            data: (all) {
              final pools = _playable(all);
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // 1. Who plays.
                  Text(l10n.playWho, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  SegmentedButton<PlayWho>(
                    key: const Key('playWho'),
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(value: PlayWho.solo, icon: const Icon(Icons.person), label: Text(l10n.playSolo)),
                      ButtonSegment(
                          value: PlayWho.hotseat, icon: const Icon(Icons.group), label: Text(l10n.playHotseat)),
                      ButtonSegment(
                          value: PlayWho.online, icon: const Icon(Icons.wifi_tethering), label: Text(l10n.playOnline)),
                    ],
                    selected: {_who},
                    onSelectionChanged: (s) => setState(() {
                      _who = s.single;
                      // A room plays one pool's format: nothing else online yet.
                      if (_who == PlayWho.online) _source = PlaySource.single;
                    }),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    switch (_who) {
                      PlayWho.solo => l10n.playSoloHint,
                      PlayWho.hotseat => l10n.playHotseatHint,
                      PlayWho.online => l10n.playOnlineHint,
                    },
                    style: theme.textTheme.bodySmall,
                  ),
                  if (_who == PlayWho.online)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        key: const Key('playJoin'),
                        icon: const Icon(Icons.login),
                        label: Text(l10n.joinRoom),
                        onPressed: () => context.go(joinPath),
                      ),
                    ),
                  const SizedBox(height: 20),
                  // 2. Draft or sealed.
                  Text(l10n.playFormat, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  SegmentedButton<FormatKind>(
                    key: const Key('playKind'),
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(value: FormatKind.draft, icon: const Icon(Icons.groups), label: Text(l10n.modeDraft)),
                      ButtonSegment(
                          value: FormatKind.sealed, icon: const Icon(Icons.inventory_2), label: Text(l10n.modeSealed)),
                    ],
                    selected: {_kind},
                    onSelectionChanged: (s) => setState(() {
                      _kind = s.single;
                      _formatId = null;
                    }),
                  ),
                  const SizedBox(height: 20),
                  // 3. Where the boosters come from.
                  Text(l10n.playSource, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  SegmentedButton<PlaySource>(
                    key: const Key('playSource'),
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                          value: PlaySource.single, icon: const Icon(Icons.style), label: Text(l10n.sourceSingle)),
                      ButtonSegment(
                        value: PlaySource.multiple,
                        icon: const Icon(Icons.view_carousel),
                        label: Text(l10n.sourceMultiple),
                        enabled: _who != PlayWho.online,
                      ),
                      ButtonSegment(
                        value: PlaySource.chaos,
                        icon: const Icon(Icons.shuffle),
                        label: Text(l10n.sourceChaos),
                        enabled: _who != PlayWho.online,
                      ),
                    ],
                    selected: {_source},
                    onSelectionChanged: (s) => setState(() => _source = s.single),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _who == PlayWho.online
                        ? l10n.chaosOnlineHint
                        : switch (_source) {
                            PlaySource.single => l10n.sourceSingleHint,
                            PlaySource.multiple => l10n.sourceMultipleHint,
                            PlaySource.chaos => l10n.chaosHint,
                          },
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  if (pools.isEmpty)
                    Text(l10n.noPools)
                  else if (_source == PlaySource.single)
                    ..._poolOptions(l10n, theme, pools)
                  else
                    ..._gameOptions(l10n, theme, pools),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    key: const Key('playStart'),
                    icon: Icon(_who == PlayWho.online ? Icons.wifi_tethering : Icons.play_arrow),
                    label: Text(_who == PlayWho.online ? l10n.hostRoom : l10n.startPlaying),
                    onPressed: _canStart(pools) ? () => _start(context, pools) : null,
                  ),
                ],
              );
            },
          ),
    );
  }

  bool _canStart(List<Pool> pools) {
    if (pools.isEmpty) return false;
    if (_source == PlaySource.single) return _poolId != null && _formatId != null;
    final ofGame = [for (final p in pools) if (p.game == _game) p];
    if (ofGame.isEmpty) return false;
    return _source == PlaySource.multiple || ofGame.any((p) => _chosenChaos(ofGame).contains(p.id));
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
        onChanged: (id) => setState(() {
          _poolId = id;
          _formatId = null;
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
                    DropdownMenuItem(value: f.id, child: Text('${f.name} · ${f.rounds.map((r) => r.booster).join(', ')}')),
                ],
                onChanged: (id) => setState(() => _formatId = id),
              ),
      if (_who == PlayWho.hotseat) ..._playersOptions(l10n, theme),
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

  /// Several pools or chaos: the game, how many boosters, then the pool
  /// of each booster in order, or the pools drawn from.
  List<Widget> _gameOptions(AppLocalizations l10n, ThemeData theme, List<Pool> pools) {
    final games = {for (final p in pools) p.game};
    if (!games.contains(_game)) _game = games.first;
    final ofGame = [for (final p in pools) if (p.game == _game) p];
    return [
      SegmentedButton<Game>(
        key: const Key('playGame'),
        showSelectedIcon: false,
        segments: [
          for (final g in Game.values)
            ButtonSegment(value: g, icon: GameIcon(g, size: 18), label: Text(g.shortLabel), enabled: games.contains(g)),
        ],
        selected: {_game},
        onSelectionChanged: (s) => setState(() => _game = s.single),
      ),
      const SizedBox(height: 12),
      _counter(
        name: 'chaosCount',
        label: _draft ? l10n.draftRounds : l10n.boostersPerPlayer,
        value: _count,
        min: 1,
        max: 12,
        onChanged: (v) => setState(() => _draft ? _rounds = v : _packs = v),
      ),
      const SizedBox(height: 8),
      if (_source == PlaySource.multiple) ...[
        for (final (i, id) in _chosenSequence(ofGame).indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: DropdownButtonFormField<String>(
              key: ValueKey('sequencePool-$i'),
              initialValue: id,
              isExpanded: true,
              decoration: InputDecoration(labelText: l10n.boosterOf(i + 1, _count), border: const OutlineInputBorder()),
              items: [for (final p in ofGame) _poolItem(p)],
              onChanged: (chosen) => setState(() {
                final next = _chosenSequence(ofGame);
                next[i] = chosen ?? id;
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
                onSelected: (on) => setState(() {
                  final next = {..._chosenChaos(ofGame)};
                  on ? next.add(p.id) : next.remove(p.id);
                  _chaosPools[_game] = next;
                }),
              ),
          ],
        ),
      ],
      if (_who == PlayWho.hotseat || _draft) ..._playersOptions(l10n, theme),
    ];
  }

  /// Hot seat: how many people share the device; a draft also seats
  /// bots up to its table.
  List<Widget> _playersOptions(AppLocalizations l10n, ThemeData theme) => [
        const SizedBox(height: 12),
        if (_who == PlayWho.hotseat)
          _counter(
            name: 'playPlayers',
            label: l10n.players,
            value: _players,
            min: 2,
            max: 8,
            onChanged: (v) => setState(() {
              _players = v;
              if (_seats < v) _seats = v;
            }),
          ),
        if (_draft) ...[
          _counter(
            name: 'playSeats',
            label: l10n.seats,
            value: _seats,
            min: _who == PlayWho.hotseat ? _players : 2,
            max: 8,
            onChanged: (v) => setState(() => _seats = v),
          ),
          Text(l10n.seatsHint, style: theme.textTheme.bodySmall),
        ],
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
  }) =>
      Row(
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
