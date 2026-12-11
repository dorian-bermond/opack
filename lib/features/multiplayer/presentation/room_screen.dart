import 'package:material_ui/material_ui.dart';

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../core/settings/card_languages.dart';
import '../../../core/settings/saved_setting.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/images/card_image_cache.dart';
import '../../../shared/widgets/folding_card.dart';
import '../../card_text/presentation/card_details_sheet.dart';
import '../../catalog/domain/models.dart';
import '../../draft/presentation/draft_pool_panel.dart';
import '../../pools/domain/play_pool.dart';
import '../../pools/domain/pool.dart';
import '../../play/domain/play_setup.dart';
import '../../play/presentation/play_setup_fields.dart';
import '../../pools/presentation/pool_loader.dart';
import '../../sealed/presentation/sealed_screen.dart';
import '../../card_info/data/card_info_repository.dart';
import '../../card_info/domain/card_info.dart';
import '../data/room_host.dart';
import '../data/room_tunnel.dart';
import '../domain/bot_picker.dart';
import 'draft_table_view.dart';
import 'hotseat_room_views.dart';
import 'room_widgets.dart';

/// Whether the bots of a Magic draft ask CubeCobra's draft bot, over the
/// web, which card to take; off, they take the best by rating.
final cubeCobraBotsProvider = NotifierProvider<SavedBool, bool>(() => SavedBool('cubeCobraBots'));

/// The client the bots ask CubeCobra with; none in tests.
final botClientProvider = Provider<http.Client?>((_) => http.Client());

/// How a room opens its server: the real thing, or nothing at all in
/// tests, which have no network to wait on.
final roomBindProvider = Provider<Future<HttpServer?> Function(int port)>(
  (_) => RoomHost.realBind,
);

/// The page a room serves to browsers; none in tests.
final roomPageProvider = FutureProvider<String?>(
  (_) => rootBundle.loadString('assets/play/join.html'),
);

/// Hosts a room on the local network for [poolId]: the lobby with the
/// address and code others join by, then the game, the host playing seat
/// 0 on this device.
class RoomScreen extends StatefulWidget {
  const RoomScreen({super.key, required this.setup});

  /// What the room plays: a pool and one of its formats, boosters picked
  /// one by one, or chaos among pools; when nothing is chosen yet (from
  /// the Play page), the host sets it here first.
  final PlaySetup setup;

  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends State<RoomScreen> {
  @override
  Widget build(BuildContext context) => _Room(setup: widget.setup);
}

class _Room extends ConsumerStatefulWidget {
  const _Room({required this.setup});

  /// What the host arrived with: who plays, maybe a pool already.
  final PlaySetup setup;

  @override
  ConsumerState<_Room> createState() => _RoomState();
}

class _RoomState extends ConsumerState<_Room> {
  static const _nameKey = 'playerName';

  RoomHost? _host;
  List<String> _addresses = const [];
  String? _error;

  /// Whether this device can open the room to the internet (see [RoomTunnel]).
  bool _canTunnel = false;

  /// The seat tapped first for a swap; the next tap swaps them.
  int? _selectedSeat;

  /// The host's piles, the same from the first pick to the draft complete.
  final _draftLayout = DraftPoolLayout();

  void _tapSeat(RoomHost host, int seat) => setState(() {
    if (_selectedSeat case final first?) {
      host.swapSeats(first, seat);
      _selectedSeat = null;
    } else {
      _selectedSeat = seat;
    }
  });

  /// The host picks a color for their own seat, a local player's or a
  /// bot's; the joiners pick their own.
  Future<void> _holdSeat(RoomHost host, int seat) async {
    final player = host.players.where((p) => p.seat == seat).firstOrNull;
    if (player == null) return;
    final joiner =
        !player.bot &&
        player.seat != host.hostSeat &&
        !host.localSeatList.contains(seat);
    if (joiner) return;
    final color = await pickSeatColor(
      context,
      taken: {
        for (final p in host.players)
          if (p.seat != seat) p.color,
      },
      current: player.color,
    );
    if (color != null) host.setColor(seat, color);
  }

  RoomTunnel? _tunnel;

  /// The room's public address once opened to the internet.
  Uri? _publicAddress;
  bool _tunnelOpening = false;
  String? _tunnelError;

  /// What is played, as set in the lobby; the game starts once chosen.
  late PlaySetup _setup = widget.setup;

  late final _name = TextEditingController(
    text: ref.read(sharedPreferencesProvider).getString(_nameKey) ?? '',
  );

  @override
  void initState() {
    super.initState();
    // The button follows the name typed.
    _name.addListener(() => setState(() {}));
    // A name already given: the room opens by itself.
    if (_name.text.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _host == null) _open();
      });
    }
    RoomTunnel.available().then((can) {
      if (mounted && can) setState(() => _canTunnel = true);
    });
  }

  /// Opens the room to players elsewhere, once the host agreed to what
  /// that means; closes it again when it is open.
  Future<void> _toggleTunnel() async {
    final host = _host;
    if (host == null || _tunnelOpening) return;
    if (_tunnel case final open?) {
      open.close();
      _update(() {
        _tunnel = null;
        _publicAddress = null;
      });
      return;
    }
    final l10n = AppLocalizations.of(context);
    final agreed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('tunnelConfirm'),
        title: Text(l10n.roomInternetOpen),
        content: Text(l10n.roomInternetConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const Key('tunnelConfirmed'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.roomInternetOpen),
          ),
        ],
      ),
    );
    if (agreed != true || !mounted) return;
    _update(() {
      _tunnelOpening = true;
      _tunnelError = null;
    });
    final support = await getApplicationSupportDirectory();
    final tunnel =
        RoomTunnel(knownHosts: File('${support.path}/tunnel_known_hosts'))
          ..onDropped = () {
            if (!mounted) return;
            _update(() {
              _tunnel = null;
              _publicAddress = null;
              _tunnelError = AppLocalizations.of(context).roomInternetDropped;
            });
          };
    try {
      final address = await tunnel.open(host.port);
      // The room was left meanwhile: nothing to show the link in.
      if (!mounted || _host != host) return tunnel.close();
      _update(() {
        _tunnel = tunnel;
        _publicAddress = address;
        _tunnelOpening = false;
      });
    } on RoomTunnelException catch (e) {
      if (mounted) {
        _update(() {
          _tunnelOpening = false;
          _tunnelError = l10n.roomInternetFailed('$e');
        });
      }
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _tunnel?.close();
    _host?.stop();
    super.dispose();
  }

  Future<void> _open() async {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    // Read before anything is awaited: the pictures' language for the browsers.
    final language =
        ref.read(cardLanguagesProvider).picture ??
        Localizations.localeOf(context).languageCode;
    final l10n = AppLocalizations.of(context);
    final locals = [
      for (var p = 2; p <= widget.setup.players; p++) l10n.playerN(p),
    ];
    await ref.read(sharedPreferencesProvider).setString(_nameKey, name);
    // Players may join from a browser: the host hands them the page and
    // the pictures it has or downloads.
    // The game is told once chosen, in the lobby.
    final host = RoomHost(
      game: Game.mtg,
      name: '',
      hostName: name,
      // The others sharing this device sit right after the host.
      localNames: locals,
      bind: ref.read(roomBindProvider),
      page: await ref.read(roomPageProvider.future),
      imageOf: (card) async {
        final source = cardImageSource(card, language: language);
        return source == null
            ? null
            : ref.read(cardImageProvider(source).future);
      },
      // A browser first gets a picture from where it lives on the web: the
      // card's picture, then the ones it falls back on, in that order.
      linkOf: (card, attempt) async {
        final cache = ref.read(cardImageCacheProvider);
        if (cache == null || !ref.read(cardImagesEnabledProvider)) return null;
        var source = cardImageSource(card, language: language);
        for (var i = 0; i < attempt && source != null; i++) {
          source = source.fallback;
        }
        return source == null ? null : cache.linkOf(source);
      },
    );
    try {
      await host.start();
      // A draft's table: the bots' seats show, to be swapped around too.
      host.plannedSeats = _setup.kind == FormatKind.draft ? _setup.seats : 0;
      final addresses = await host.addresses();
      setState(() {
        _host = host;
        _addresses = addresses;
      });
    } on Object catch (e) {
      setState(() => _error = '$e');
    }
  }

  /// The format played of a single pool, none otherwise.
  PlayFormat? _format(List<PlayPool> plays) =>
      _setup.single ? _setup.formatOf(plays.single) : null;

  /// The game set in the lobby changed: the table and the joiners told.
  void _changeSetup(RoomHost host, PlaySetup setup) => setState(() {
    _setup = setup;
    host.plannedSeats = setup.kind == FormatKind.draft ? setup.seats : 0;
  });

  /// The pools' cards, once loaded, for a bot's leaning to pick from.
  List<PlayPool> _plays = const [];

  /// A Magic card's details as the pools hold them, for the bots.
  MtgCardInfo? _infoOf(CardData card) {
    for (final play in _plays) {
      final infos = ref.read(poolCardInfoProvider(play.pool.id)).value?.infos;
      if (infos?[card.id] case final MtgCardInfo info) return info;
    }
    return null;
  }

  /// A card's name as shown, by id, among the pools' cards.
  String _cardName(String id) {
    for (final play in _plays) {
      for (final e in play.entries) {
        if (e.card.id == id) return shownName(ref, e.card, dataLanguage(ref, context));
      }
    }
    return id;
  }

  /// The tags a card carries, in whichever pool holds it.
  Iterable<String> _tagsOf(CardData card) => {for (final play in _plays) ...play.tagsOfCard(card.id)};

  /// How the bots choose: CubeCobra's bot for a Magic draft when asked
  /// for and reachable, the built-in one otherwise.
  BotPicker _picker(List<PlayPool> plays) {
    final heuristic = HeuristicPicker(infoOf: _infoOf, tagsOf: _tagsOf);
    final client = ref.read(botClientProvider);
    if (client == null || !ref.read(cubeCobraBotsProvider) || plays.first.pool.game != Game.mtg) return heuristic;
    return CubeCobraPicker(
      client: client,
      oracleOf: (c) => _infoOf(c)?.oracleId,
      infoOf: _infoOf,
      tagsOf: _tagsOf,
      fallback: heuristic,
    );
  }

  void _start(List<PlayPool> plays) {
    final host = _host;
    final setup = _setup;
    final format = _format(plays);
    if (host == null || (setup.single && format == null)) return;
    switch (setup.kind) {
      case FormatKind.sealed:
        host.startSealed(setup.sealedDeal(plays, format: format), format: format);
      case FormatKind.draft:
        host.startDraft(
          setup.draftRounds(plays, format: format)(),
          seats: setup.seats,
          format: format,
          picker: _picker(plays),
        );
    }
  }

  /// The host sets what a bot leans towards: colors, cards to force.
  Future<void> _tuneBot(RoomHost host, int seat) async {
    final bias = await botBiasDialog(
      context,
      current: host.botBiases[seat] ?? const BotBias(),
      cards: [for (final play in _plays) for (final e in play.entries) e.card],
      tags: {for (final play in _plays) ...play.pool.tags.keys}.toList()..sort(),
      game: _plays.firstOrNull?.pool.game,
      infoOf: _infoOf,
    );
    if (bias != null) host.setBotBias(seat, bias);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final host = _host;
    if (host == null) return _nameForm(context, l10n);
    return ValueListenableBuilder<RoomState>(
      valueListenable: host.state,
      builder: (context, state, _) => state.phase == RoomPhase.lobby
          ? _lobby(context, l10n, host, state)
          : PoolsLoader(
              poolIds: _setup.loadIds,
              builder: (context, plays) => switch (state.phase) {
                RoomPhase.lobby => const SizedBox.shrink(),
                RoomPhase.sealed =>
                  host.localSeats > 1
                      ? HotseatRoomSealed(
                          host: host,
                          game: plays.first.pool.game,
                          play: _setup.mainPlay(plays),
                          title: _setup.label(l10n, plays),
                        )
                      : SealedView(
                          title: l10n.sealedPool,
                          subtitle: _setup.subtitle(
                            l10n,
                            plays,
                            format: _format(plays),
                          ),
                          deal: () => state.hostPacks!,
                          canRedeal: false,
                          game: plays.first.pool.game,
                          play: _setup.mainPlay(plays),
                        ),
                RoomPhase.draft =>
                  host.localSeats > 1
                      ? HotseatRoomDraft(
                          host: host,
                          play: _setup.mainPlay(plays),
                          label: _setup.label(l10n, plays),
                        )
                      : DraftTableView(
                          seat: state.hostSeat,
                          layout: _draftLayout,
                          onPick: (id) => host.pick(host.hostSeat, id),
                          play: _setup.mainPlay(plays),
                          label: _setup.label(l10n, plays),
                        ),
              },
            ),
    );
  }

  /// Before the room: the host's name, nothing else (the game is set in
  /// the lobby, the others already in).
  Widget _nameForm(BuildContext context, AppLocalizations l10n) {
    return Scaffold(
      appBar: AppBar(title: Text(l10n.playTogether)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l10n.hostRoomHint),
          const SizedBox(height: 16),
          TextField(
            key: const Key('hostName'),
            controller: _name,
            decoration: InputDecoration(
              labelText: l10n.yourName,
              border: const OutlineInputBorder(),
            ),
          ),
          if (_error case final error?) ...[
            const SizedBox(height: 12),
            Text(
              error,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('hostOpen'),
            icon: const Icon(Icons.wifi_tethering),
            label: Text(l10n.openRoom),
            onPressed: _name.text.trim().isEmpty ? null : _open,
          ),
        ],
      ),
    );
  }

  /// What is played, in a line: the format or the pools' way, the kind,
  /// the seats of a draft.
  String _summary(AppLocalizations l10n, List<PlayPool> plays) => [
    _format(plays)?.name ?? _setup.label(l10n, plays),
    _setup.kind == FormatKind.sealed ? l10n.modeSealed : l10n.modeDraft,
    if (!_setup.single) l10n.packsCount(_setup.countFor(plays)),
    if (_setup.kind == FormatKind.draft) l10n.seatsCount(_setup.seats),
  ].join(' · ');

  /// The game as set, once its pools are loaded: what it is, whether it
  /// can start, the button to.
  Widget _startSection(
    BuildContext context,
    AppLocalizations l10n,
    RoomHost host,
    RoomState state,
  ) {
    final theme = Theme.of(context);
    if (!_setup.chosen) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.chooseGameFirst, style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const Key('hostStart'),
            icon: const Icon(Icons.play_arrow),
            label: Text(l10n.startGame),
            onPressed: null,
          ),
        ],
      );
    }
    // Bounded: the loader's own screens would fill the list without end.
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 220),
      child: PoolsLoader(
        poolIds: _setup.loadIds,
        builder: (context, plays) {
          _plays = plays;
          // The joiners learn what is played as the host settles it.
          host.describe(
            game: plays.first.pool.game,
            name: _setup.label(l10n, plays),
          );
          final people = state.players.where((p) => !p.bot).length;
          // A draft seats everyone who joined, also past the seats asked for.
          final canStart = _setup.canPlay(
            plays,
            format: _format(plays),
            players: _setup.kind == FormatKind.sealed
                ? people
                : (_setup.seats > people ? _setup.seats : people),
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_summary(l10n, plays), key: const Key('hostSummary')),
              if (!canStart)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    l10n.roomTooSmall,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                )
              else if (!host.everyoneReady)
                // The game waits for everyone to say they are ready.
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    l10n.roomWaitingReady,
                    key: const Key('waitingReady'),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              const SizedBox(height: 12),
              FilledButton.icon(
                key: const Key('hostStart'),
                icon: const Icon(Icons.play_arrow),
                label: Text(l10n.startGame),
                onPressed: canStart && host.everyoneReady
                    ? () => _start(plays)
                    : null,
              ),
            ],
          );
        },
      ),
    );
  }

  /// Refreshes the share sheet, when open, along with the screen.
  void Function(void Function())? _sheetSetState;

  void _update(void Function() change) {
    setState(change);
    _sheetSetState?.call(() {});
  }

  /// The ways in, to hand to the players: the addresses on the network,
  /// the browser links, the internet link and the code.
  Future<void> _showShare(BuildContext context, RoomHost host) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (context) => StatefulBuilder(
          builder: (context, setSheetState) {
            _sheetSetState = setSheetState;
            final l10n = AppLocalizations.of(context);
            final theme = Theme.of(context);
            return SafeArea(
              child: ListView(
                key: const Key('shareSheet'),
                shrinkWrap: true,
                padding: const EdgeInsets.all(16),
                children: [
                  Text(l10n.roomOpenHint, style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 12),
                  Text(l10n.roomCode, style: theme.textTheme.labelLarge),
                  SelectableText(host.code, style: theme.textTheme.headlineMedium),
                  const SizedBox(height: 8),
                  Text(l10n.roomAddress, style: theme.textTheme.labelLarge),
                  for (final address in _addresses)
                    ListTile(
                      key: ValueKey('address-$address'),
                      dense: true,
                      title: SelectableText(address, style: theme.textTheme.titleMedium),
                      subtitle: Text(isTailscaleAddress(address) ? l10n.addressTailscale : l10n.addressLocal),
                      trailing: IconButton(
                        tooltip: l10n.copy,
                        icon: const Icon(Icons.copy),
                        onPressed: () => Clipboard.setData(ClipboardData(text: address)),
                      ),
                    ),
                  if (_addresses.isEmpty) Text(l10n.noAddress, style: TextStyle(color: theme.colorScheme.error)),
                  if (_addresses.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(l10n.roomBrowserLink, style: theme.textTheme.labelLarge),
                    Text(l10n.roomBrowserHint, style: theme.textTheme.bodySmall),
                    for (final address in _addresses)
                      ListTile(
                        key: ValueKey('browserLink-$address'),
                        dense: true,
                        title: SelectableText(host.browserLink(address)),
                        trailing: IconButton(
                          tooltip: l10n.copy,
                          icon: const Icon(Icons.copy),
                          onPressed: () => Clipboard.setData(ClipboardData(text: host.browserLink(address))),
                        ),
                      ),
                  ],
                  if (_canTunnel) ...[
                    const SizedBox(height: 8),
                    Text(l10n.roomInternet, style: theme.textTheme.labelLarge),
                    Text(l10n.roomInternetHint, style: theme.textTheme.bodySmall),
                    if (_publicAddress case final address?)
                      ListTile(
                        key: const Key('publicLink'),
                        dense: true,
                        title: SelectableText(host.publicLink(address)),
                        trailing: IconButton(
                          tooltip: l10n.copy,
                          icon: const Icon(Icons.copy),
                          onPressed: () => Clipboard.setData(ClipboardData(text: host.publicLink(address))),
                        ),
                      ),
                    if (_tunnelError case final error?)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(error, style: TextStyle(color: theme.colorScheme.error)),
                      ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: OutlinedButton.icon(
                          key: const Key('tunnelToggle'),
                          icon: _tunnelOpening
                              ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                              : Icon(_tunnel == null ? Icons.public : Icons.public_off),
                          label: Text(
                            _tunnelOpening
                                ? l10n.roomInternetOpening
                                : _tunnel == null
                                    ? l10n.roomInternetOpen
                                    : l10n.roomInternetClose,
                          ),
                          onPressed: _tunnelOpening ? null : _toggleTunnel,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ).whenComplete(() => _sheetSetState = null);

  Widget _lobby(
    BuildContext context,
    AppLocalizations l10n,
    RoomHost host,
    RoomState state,
  ) {
    final theme = Theme.of(context);
    final people = state.players.where((p) => !p.bot).length;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.playTogether),
            Text(
              '${l10n.roomCode} ${host.code}',
              key: const Key('roomCode'),
              style: theme.textTheme.labelMedium,
            ),
          ],
        ),
        actions: [
          // How to come in: the addresses, the links, the internet.
          IconButton(
            key: const Key('roomShare'),
            tooltip: l10n.shareRoom,
            icon: const Icon(Icons.share),
            onPressed: () => _showShare(context, host),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // The game, set here while the others come in.
          FoldingCard(
            key: const Key('formatSection'),
            title: l10n.playFormat,
            children: [
              PlaySetupFields(
                initial: widget.setup,
                onChanged: (setup) => _changeSetup(host, setup),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Center(
            child: SeatTable(
              players: state.players,
              self: host.hostSeat,
              selected: _selectedSeat,
              onSeatTap: (seat) => _tapSeat(host, seat),
              onSeatHold: (seat) => _holdSeat(host, seat),
            ),
          ),
          Text(
            l10n.seatTableHint,
            style: theme.textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          FoldingCard(
            key: const Key('playersSection'),
            title: l10n.players,
            children: [
              PlayersList(
                players: state.players,
                self: host.hostSeat,
                biased: host.botBiases.keys.toSet(),
                canTune: _plays.isNotEmpty,
                leanings: {
                  for (final MapEntry(key: seat, value: bias) in host.botBiases.entries)
                    seat: ?botLeaningLine(l10n, bias, nameOf: _cardName),
                },
                onTune: (seat) => _tuneBot(host, seat),
              ),
              // Who is set: the game starts once everyone is.
              if (people > 1)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    l10n.readyCount(
                      state.players.where((p) => !p.bot && p.ready).length,
                      people,
                    ),
                    key: const Key('readyCount'),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          _startSection(context, l10n, host, state),
        ],
      ),
    );
  }
}
