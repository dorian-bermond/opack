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

/// What is played: a pool's draft or sealed format, or a chaos game whose
/// boosters come from several pools at random.
enum PlayChoice {
  draft,
  sealed,
  chaosDraft,
  chaosSealed;

  bool get chaos => this == chaosDraft || this == chaosSealed;
  FormatKind get kind => this == draft || this == chaosDraft ? FormatKind.draft : FormatKind.sealed;
}

/// The Play page: who plays, then what, then from which pool or pools;
/// solo and hot-seat games start here, online ones go on to host a room.
class PlayScreen extends ConsumerStatefulWidget {
  const PlayScreen({super.key});

  @override
  ConsumerState<PlayScreen> createState() => _PlayScreenState();
}

class _PlayScreenState extends ConsumerState<PlayScreen> {
  PlayWho _who = PlayWho.solo;
  PlayChoice _choice = PlayChoice.draft;
  String? _poolId;
  String? _formatId;
  Game _game = Game.mtg;

  /// Chaos: the pools drawn from, by game; all of them until unticked.
  final Map<Game, Set<String>> _chaosPools = {};
  int _players = 2;
  int _seats = 8;
  int _packs = 6;
  int _rounds = 3;

  List<Pool> _playable(List<Pool> all) => [for (final p in all) if (p.sources.isNotEmpty) p];

  Set<String> _chosenChaos(List<Pool> ofGame) =>
      _chaosPools[_game] ?? {for (final p in ofGame) p.id};

  void _start(BuildContext context, List<Pool> pools) {
    final players = _who == PlayWho.hotseat ? _players : 1;
    if (_choice.chaos) {
      final ofGame = [for (final p in pools) if (p.game == _game) p];
      final ids = [for (final p in ofGame) if (_chosenChaos(ofGame).contains(p.id)) p.id];
      final query = {'game': _game.name, 'pools': ids.join(','), 'players': '$players'};
      if (_choice == PlayChoice.chaosSealed) {
        query['packs'] = '$_packs';
      } else {
        query['rounds'] = '$_rounds';
        query['seats'] = '$_seats';
      }
      return context.go(Uri(path: '$playPath/${_choice.kind.name}', queryParameters: query).toString());
    }
    final pool = pools.firstWhere((p) => p.id == _poolId);
    final format = _formatId!;
    switch (_who) {
      case PlayWho.online:
        context.go('${poolModePath(pool.game, pool.id, 'room')}?format=$format');
      case PlayWho.solo:
        context.go('${poolModePath(pool.game, pool.id, _choice.kind.name)}?format=$format');
      case PlayWho.hotseat:
        final query = {'pool': pool.id, 'format': format, 'players': '$players'};
        if (_choice.kind == FormatKind.draft) query['seats'] = '$_seats';
        context.go(Uri(path: '$playPath/${_choice.kind.name}', queryParameters: query).toString());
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
                      // A room plays one pool's format: no chaos online yet.
                      if (_who == PlayWho.online && _choice.chaos) _choice = _choice.kind == FormatKind.draft ? PlayChoice.draft : PlayChoice.sealed;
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
                  // 2. The format.
                  Text(l10n.playFormat, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  SegmentedButton<PlayChoice>(
                    key: const Key('playChoice'),
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(value: PlayChoice.draft, icon: const Icon(Icons.groups), label: Text(l10n.modeDraft)),
                      ButtonSegment(
                          value: PlayChoice.sealed, icon: const Icon(Icons.inventory_2), label: Text(l10n.modeSealed)),
                      ButtonSegment(
                        value: PlayChoice.chaosDraft,
                        icon: const Icon(Icons.shuffle),
                        label: Text(l10n.chaosDraft),
                        enabled: _who != PlayWho.online,
                      ),
                      ButtonSegment(
                        value: PlayChoice.chaosSealed,
                        icon: const Icon(Icons.shuffle),
                        label: Text(l10n.chaosSealed),
                        enabled: _who != PlayWho.online,
                      ),
                    ],
                    selected: {_choice},
                    onSelectionChanged: (s) => setState(() {
                      _choice = s.single;
                      _formatId = null;
                    }),
                  ),
                  if (_who == PlayWho.online) ...[
                    const SizedBox(height: 4),
                    Text(l10n.chaosOnlineHint, style: theme.textTheme.bodySmall),
                  ],
                  const SizedBox(height: 20),
                  // 3. What it is played from.
                  if (pools.isEmpty)
                    Text(l10n.noPools)
                  else if (_choice.chaos)
                    ..._chaosOptions(l10n, theme, pools)
                  else
                    ..._poolOptions(l10n, theme, pools),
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
    if (_choice.chaos) {
      final ofGame = [for (final p in pools) if (p.game == _game) p];
      return ofGame.any((p) => _chosenChaos(ofGame).contains(p.id));
    }
    return _poolId != null && _formatId != null;
  }

  /// A pool, then one of its formats of the kind chosen.
  List<Widget> _poolOptions(AppLocalizations l10n, ThemeData theme, List<Pool> pools) {
    final pool = pools.where((p) => p.id == _poolId).firstOrNull;
    final formats = pool == null ? const <PlayFormat>[] : pool.playFormats.where((f) => f.kind == _choice.kind).toList();
    if (pool != null && _formatId != null && !formats.any((f) => f.id == _formatId)) _formatId = null;
    _formatId ??= formats.firstOrNull?.id;
    return [
      DropdownButtonFormField<String>(
        key: const Key('playPool'),
        initialValue: _poolId,
        isExpanded: true,
        decoration: InputDecoration(labelText: l10n.choosePool, border: const OutlineInputBorder()),
        items: [
          for (final p in pools)
            DropdownMenuItem(
              value: p.id,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GameIcon(p.game, size: 18),
                  const SizedBox(width: 8),
                  Flexible(child: Text(p.name, overflow: TextOverflow.ellipsis)),
                ],
              ),
            ),
        ],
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
                key: ValueKey('playFormat-${pool.id}-${_choice.kind.name}'),
                initialValue: _formatId,
                decoration: InputDecoration(labelText: l10n.playFormat, border: const OutlineInputBorder()),
                items: [
                  for (final f in formats)
                    DropdownMenuItem(value: f.id, child: Text('${f.name} · ${f.rounds.map((r) => r.booster).join(', ')}')),
                ],
                onChanged: (id) => setState(() => _formatId = id),
              ),
      if (_who == PlayWho.hotseat) ..._playersOptions(l10n, theme, draft: _choice.kind == FormatKind.draft),
    ];
  }

  /// Chaos: the game, the pools drawn from, how many boosters.
  List<Widget> _chaosOptions(AppLocalizations l10n, ThemeData theme, List<Pool> pools) {
    final games = {for (final p in pools) p.game};
    if (!games.contains(_game)) _game = games.first;
    final ofGame = [for (final p in pools) if (p.game == _game) p];
    final chosen = _chosenChaos(ofGame);
    final draft = _choice.kind == FormatKind.draft;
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
      Text(l10n.chaosPools, style: theme.textTheme.labelLarge),
      Text(l10n.chaosHint, style: theme.textTheme.bodySmall),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final p in ofGame)
            FilterChip(
              key: ValueKey('chaosPool-${p.id}'),
              label: Text(p.name),
              selected: chosen.contains(p.id),
              onSelected: (on) => setState(() {
                final next = {...chosen};
                on ? next.add(p.id) : next.remove(p.id);
                _chaosPools[_game] = next;
              }),
            ),
        ],
      ),
      const SizedBox(height: 12),
      _counter(
        name: 'chaosCount',
        label: draft ? l10n.draftRounds : l10n.boostersPerPlayer,
        value: draft ? _rounds : _packs,
        min: 1,
        max: 12,
        onChanged: (v) => setState(() => draft ? _rounds = v : _packs = v),
      ),
      if (_who == PlayWho.hotseat || draft) ..._playersOptions(l10n, theme, draft: draft),
    ];
  }

  /// Hot seat: how many people share the device; a draft also seats
  /// bots up to its table.
  List<Widget> _playersOptions(AppLocalizations l10n, ThemeData theme, {required bool draft}) => [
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
        if (draft) ...[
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
