import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/game_icon.dart';
import '../../card_text/data/card_text_repository.dart';
import '../../catalog/domain/models.dart';
import '../../catalog/presentation/home_screen.dart';
import '../../pools/data/pool_repository.dart';
import '../../pools/domain/pool.dart';
import '../domain/play_setup.dart';

/// Where the boosters come from: one pool and one of its formats; chosen
/// booster by booster, each a pool's and a kind's; or chaos, each booster
/// from a pool drawn at random among those ticked.
enum PlaySource { single, custom, chaos }

/// The room's setup: the host's name, draft or sealed, then where the
/// boosters come from; [onOpen] gets the game set once the host opens
/// the room. [initial] brings who plays from the Play page.
class PlaySetupForm extends ConsumerStatefulWidget {
  const PlaySetupForm({super.key, required this.initial, required this.onOpen});

  final PlaySetup initial;
  final void Function(PlaySetup setup) onOpen;

  @override
  ConsumerState<PlaySetupForm> createState() => _PlaySetupFormState();
}

class _PlaySetupFormState extends ConsumerState<PlaySetupForm> {
  static const _nameKey = 'playerName';

  late final _name = TextEditingController(text: ref.read(sharedPreferencesProvider).getString(_nameKey) ?? '');
  late FormatKind _kind = widget.initial.kind;
  PlaySource _source = PlaySource.single;
  String? _poolId;
  String? _formatId;
  Game _game = Game.mtg;

  /// Chaos: the pools drawn from, by game; all of them until unticked.
  final Map<Game, Set<String>> _chaosPools = {};

  /// Custom: the booster of each pack, in order, by game.
  final Map<Game, List<PlayBooster>> _sequence = {};
  late int _seats = widget.initial.seats;
  int _packs = 6;
  int _rounds = 3;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _draft => _kind == FormatKind.draft;
  int get _count => _draft ? _rounds : _packs;

  List<Pool> _playable(List<Pool> all) => [for (final p in all) if (p.sources.isNotEmpty) p];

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

  PlaySetup _setup(List<Pool> pools) {
    final ofGame = [for (final p in pools) if (p.game == _game) p];
    return widget.initial.copyWith(
      kind: _kind,
      poolId: _source == PlaySource.single ? _poolId : null,
      formatId: _source == PlaySource.single ? _formatId : null,
      boosters: _source == PlaySource.custom ? _chosenSequence(ofGame) : const [],
      chaosPools: _source == PlaySource.chaos
          ? [for (final p in ofGame) if (_chosenChaos(ofGame).contains(p.id)) p.id]
          : const [],
      count: _count,
      seats: _seats,
    );
  }

  bool _canOpen(List<Pool> pools) {
    if (_name.text.trim().isEmpty || pools.isEmpty) return false;
    if (_source == PlaySource.single) return _poolId != null && _formatId != null;
    final ofGame = [for (final p in pools) if (p.game == _game) p];
    if (ofGame.isEmpty) return false;
    return _source == PlaySource.custom
        ? _offered(ofGame).isNotEmpty
        : ofGame.any((p) => _chosenChaos(ofGame).contains(p.id));
  }

  Future<void> _open(List<Pool> pools) async {
    await ref.read(sharedPreferencesProvider).setString(_nameKey, _name.text.trim());
    widget.onOpen(_setup(pools));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.playTogether)),
      body: ref.watch(poolsProvider).when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('$e')),
            data: (all) {
              final pools = _playable(all);
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(l10n.hostRoomHint),
                  const SizedBox(height: 16),
                  TextField(
                    key: const Key('hostName'),
                    controller: _name,
                    decoration: InputDecoration(labelText: l10n.yourName, border: const OutlineInputBorder()),
                  ),
                  const SizedBox(height: 20),
                  // Draft or sealed.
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
                  // Where the boosters come from.
                  Text(l10n.playSource, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  SegmentedButton<PlaySource>(
                    key: const Key('playSource'),
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                          value: PlaySource.single, icon: const Icon(Icons.style), label: Text(l10n.sourceSingle)),
                      ButtonSegment(
                          value: PlaySource.custom, icon: const Icon(Icons.view_carousel), label: Text(l10n.customFormat)),
                      ButtonSegment(value: PlaySource.chaos, icon: const Icon(Icons.shuffle), label: Text(l10n.sourceChaos)),
                    ],
                    selected: {_source},
                    onSelectionChanged: (s) => setState(() => _source = s.single),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    switch (_source) {
                      PlaySource.single => l10n.sourceSingleHint,
                      PlaySource.custom => l10n.customFormatHint,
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
                    key: const Key('hostOpen'),
                    icon: const Icon(Icons.wifi_tethering),
                    label: Text(l10n.openRoom),
                    onPressed: _canOpen(pools) ? () => _open(pools) : null,
                  ),
                ],
              );
            },
          ),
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
      if (_draft) ..._seatsOptions(l10n, theme),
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
    if (!games.contains(_game)) _game = games.first;
    final ofGame = [for (final p in pools) if (p.game == _game) p];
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
                for (final b in offered) DropdownMenuItem(value: b, child: Text(nameOf(b), overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (picked) => setState(() {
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
                onSelected: (on) => setState(() {
                  final next = {..._chosenChaos(ofGame)};
                  on ? next.add(p.id) : next.remove(p.id);
                  _chaosPools[_game] = next;
                }),
              ),
          ],
        ),
      ],
      if (_draft) ..._seatsOptions(l10n, theme),
    ];
  }

  /// A draft's table: bots in the seats nobody takes.
  List<Widget> _seatsOptions(AppLocalizations l10n, ThemeData theme) => [
        const SizedBox(height: 12),
        _counter(
          name: 'playSeats',
          label: l10n.seats,
          value: _seats,
          min: widget.initial.players.clamp(2, 8),
          max: 8,
          onChanged: (v) => setState(() => _seats = v),
        ),
        Text(l10n.seatsHint, style: theme.textTheme.bodySmall),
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
