import 'package:material_ui/material_ui.dart';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/settings/card_languages.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/images/card_image_cache.dart';
import '../../card_text/data/card_text_repository.dart';
import '../../pools/domain/play_pool.dart';
import '../../pools/domain/pool.dart';
import '../../play/domain/play_setup.dart';
import '../../play/presentation/play_setup_form.dart';
import '../../pools/presentation/pool_loader.dart';
import '../../sealed/presentation/sealed_screen.dart';
import '../data/room_host.dart';
import '../data/room_tunnel.dart';
import 'draft_table_view.dart';
import 'hotseat_room_views.dart';
import 'room_widgets.dart';

/// How a room opens its server: the real thing, or nothing at all in
/// tests, which have no network to wait on.
final roomBindProvider = Provider<Future<HttpServer?> Function(int port)>((_) => RoomHost.realBind);

/// The page a room serves to browsers; none in tests.
final roomPageProvider = FutureProvider<String?>((_) => rootBundle.loadString('assets/play/join.html'));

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
  late PlaySetup _setup = widget.setup;

  @override
  Widget build(BuildContext context) {
    if (!_setup.chosen) {
      return PlaySetupForm(initial: _setup, onOpen: (setup) => setState(() => _setup = setup));
    }
    return PoolsLoader(
      poolIds: _setup.loadIds,
      builder: (context, plays) => _Room(setup: _setup, plays: plays),
    );
  }
}

class _Room extends ConsumerStatefulWidget {
  const _Room({required this.setup, required this.plays});

  final PlaySetup setup;
  final List<PlayPool> plays;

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
    final joiner = !player.bot && player.seat != host.hostSeat && !host.localSeatList.contains(seat);
    if (joiner) return;
    final color = await pickSeatColor(
      context,
      taken: {for (final p in host.players) if (p.seat != seat) p.color},
      current: player.color,
    );
    if (color != null) host.setColor(seat, color);
  }
  RoomTunnel? _tunnel;

  /// The room's public address once opened to the internet.
  Uri? _publicAddress;
  bool _tunnelOpening = false;
  String? _tunnelError;
  PlayFormat? _format;
  late int _seats;
  late final _name = TextEditingController(text: ref.read(sharedPreferencesProvider).getString(_nameKey) ?? '');

  @override
  void initState() {
    super.initState();
    // A name already given: the room opens by itself.
    if (_name.text.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _host == null) _open();
      });
    }
    if (widget.setup.single) {
      final formats = widget.plays.single.pool.playFormats;
      _format = formats.where((f) => f.id == widget.setup.formatId).firstOrNull ?? formats.firstOrNull;
      _seats = _format == null ? 2 : widget.plays.single.seatsForFormat(_format!);
    } else {
      _seats = widget.setup.seats;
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
      setState(() {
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
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
          FilledButton(
            key: const Key('tunnelConfirmed'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.roomInternetOpen),
          ),
        ],
      ),
    );
    if (agreed != true || !mounted) return;
    setState(() {
      _tunnelOpening = true;
      _tunnelError = null;
    });
    final support = await getApplicationSupportDirectory();
    final tunnel = RoomTunnel(knownHosts: File('${support.path}/tunnel_known_hosts'))
      ..onDropped = () {
        if (!mounted) return;
        setState(() {
          _tunnel = null;
          _publicAddress = null;
          _tunnelError = AppLocalizations.of(context).roomInternetDropped;
        });
      };
    try {
      final address = await tunnel.open(host.port);
      // The room was left meanwhile: nothing to show the link in.
      if (!mounted || _host != host) return tunnel.close();
      setState(() {
        _tunnel = tunnel;
        _publicAddress = address;
        _tunnelOpening = false;
      });
    } on RoomTunnelException catch (e) {
      if (mounted) {
        setState(() {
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
    final language = ref.read(cardLanguagesProvider).picture ?? Localizations.localeOf(context).languageCode;
    final l10n = AppLocalizations.of(context);
    final label = widget.setup.label(l10n, widget.plays);
    final locals = [for (var p = 2; p <= widget.setup.players; p++) l10n.playerN(p)];
    await ref.read(sharedPreferencesProvider).setString(_nameKey, name);
    // Players may join from a browser: the host hands them the page and
    // the pictures it has or downloads.
    final host = RoomHost(
      game: widget.plays.first.pool.game,
      name: label,
      hostName: name,
      // The others sharing this device sit right after the host.
      localNames: locals,
      bind: ref.read(roomBindProvider),
      page: await ref.read(roomPageProvider.future),
      imageOf: (card) async {
        final source = cardImageSource(card, language: language);
        return source == null ? null : ref.read(cardImageProvider(source).future);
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
      if (_kind == FormatKind.draft) host.plannedSeats = _seats;
      final addresses = await host.addresses();
      setState(() {
        _host = host;
        _addresses = addresses;
      });
    } on Object catch (e) {
      setState(() => _error = '$e');
    }
  }

  /// Draft or sealed: the format's kind for one pool, the setup's else.
  FormatKind get _kind => _format?.kind ?? widget.setup.kind;

  void _start() {
    final host = _host;
    final setup = widget.setup;
    if (host == null || (setup.single && _format == null)) return;
    switch (_kind) {
      case FormatKind.sealed:
        host.startSealed(setup.sealedDeal(widget.plays, format: _format), format: _format);
      case FormatKind.draft:
        host.startDraft(setup.draftRounds(widget.plays, format: _format)(), seats: _seats, format: _format);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final host = _host;
    if (host == null) return _setup(context, l10n);
    return ValueListenableBuilder<RoomState>(
      valueListenable: host.state,
      builder: (context, state, _) => switch (state.phase) {
        RoomPhase.lobby => _lobby(context, l10n, host, state),
        RoomPhase.sealed => host.localSeats > 1
            ? HotseatRoomSealed(
                host: host,
                game: widget.plays.first.pool.game,
                play: widget.setup.mainPlay(widget.plays),
                title: widget.setup.label(l10n, widget.plays),
              )
            : SealedView(
                title: l10n.sealedPool,
                subtitle: widget.setup.subtitle(l10n, widget.plays, format: _format),
                deal: () => state.hostPacks!,
                canRedeal: false,
                game: widget.plays.first.pool.game,
                play: widget.setup.mainPlay(widget.plays),
              ),
        RoomPhase.draft => host.localSeats > 1
            ? HotseatRoomDraft(
                host: host,
                play: widget.setup.mainPlay(widget.plays),
                label: widget.setup.label(l10n, widget.plays),
              )
            : DraftTableView(
                seat: state.hostSeat,
                onPick: (id) => host.pick(host.hostSeat, id),
                play: widget.setup.mainPlay(widget.plays),
                label: widget.setup.label(l10n, widget.plays),
              ),
      },
    );
  }

  Widget _setup(BuildContext context, AppLocalizations l10n) {
    final setup = widget.setup;
    final play = setup.single ? widget.plays.single : null;
    final formats = play?.pool.playFormats ?? const <PlayFormat>[];
    final people = 1;
    // A draft of several pools seats up to eight.
    int maxSeats() => (play == null ? 8 : play.seatsForFormat(_format!)).clamp(2, 8);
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
            decoration: InputDecoration(labelText: l10n.yourName, border: const OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          // Formats are compared by id: the pool builds its defaults anew each time.
          if (play != null)
            DropdownButtonFormField<String>(
              key: const Key('hostFormat'),
              initialValue: _format?.id,
              decoration: InputDecoration(labelText: l10n.formats, border: const OutlineInputBorder()),
              items: [
                for (final f in formats)
                  DropdownMenuItem(
                    value: f.id,
                    child: Text('${f.name} · ${f.kind == FormatKind.sealed ? l10n.modeSealed : l10n.modeDraft}'),
                  ),
              ],
              onChanged: (id) => setState(() {
                final f = formats.where((f) => f.id == id).firstOrNull;
                _format = f;
                if (f != null) _seats = play.seatsForFormat(f).clamp(people, 8);
              }),
            )
          else
            // Several pools: what was set on the Play page.
            Text(_summary(l10n), key: const Key('hostSummary')),
          if (_kind == FormatKind.draft) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Text(l10n.seats),
                Expanded(
                  child: Slider(
                    key: const Key('hostSeats'),
                    min: 2,
                    max: maxSeats().toDouble(),
                    divisions: (maxSeats() - 2).clamp(1, 6),
                    value: _seats.clamp(2, maxSeats()).toDouble(),
                    label: '$_seats',
                    onChanged: (v) => setState(() => _seats = v.round()),
                  ),
                ),
                Text('$_seats'),
              ],
            ),
            Text(l10n.seatsHint, style: Theme.of(context).textTheme.bodySmall),
          ],
          if (_error case final error?) ...[
            const SizedBox(height: 12),
            Text(error, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('hostOpen'),
            icon: const Icon(Icons.wifi_tethering),
            label: Text(l10n.openRoom),
            onPressed: setup.single && _format == null ? null : _open,
          ),
        ],
      ),
    );
  }

  /// What is played, in a line: the format or the pools' way, the kind,
  /// the seats of a draft.
  String _summary(AppLocalizations l10n) => [
        _format?.name ?? widget.setup.label(l10n, widget.plays),
        _kind == FormatKind.sealed ? l10n.modeSealed : l10n.modeDraft,
        if (!widget.setup.single) l10n.packsCount(widget.setup.countFor(widget.plays)),
        if (_kind == FormatKind.draft) l10n.seatsCount(_seats),
      ].join(' · ');

  Widget _lobby(BuildContext context, AppLocalizations l10n, RoomHost host, RoomState state) {
    final theme = Theme.of(context);
    final people = state.players.where((p) => !p.bot).length;
    // A draft seats everyone who joined, also past the seats asked for.
    final canStart = widget.setup.canPlay(
      widget.plays,
      format: _format,
      players: _kind == FormatKind.sealed ? people : (_seats > people ? _seats : people),
    );
    return Scaffold(
      appBar: AppBar(title: Text(l10n.playTogether)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l10n.roomOpenHint, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 12),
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
                  label: Text(_tunnelOpening
                      ? l10n.roomInternetOpening
                      : _tunnel == null
                          ? l10n.roomInternetOpen
                          : l10n.roomInternetClose),
                  onPressed: _tunnelOpening ? null : _toggleTunnel,
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(l10n.roomCode, style: theme.textTheme.labelLarge),
          SelectableText(host.code, key: const Key('roomCode'), style: theme.textTheme.headlineMedium),
          const SizedBox(height: 16),
          Center(
            child: SeatTable(
              players: state.players,
              self: host.hostSeat,
              selected: _selectedSeat,
              onSeatTap: (seat) => _tapSeat(host, seat),
              onSeatHold: (seat) => _holdSeat(host, seat),
            ),
          ),
          Text(l10n.seatTableHint, style: theme.textTheme.bodySmall, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          PlayersList(players: state.players, self: host.hostSeat),
          // Who is set: the game starts once everyone is.
          if (people > 1)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                l10n.readyCount(state.players.where((p) => !p.bot && p.ready).length, people),
                key: const Key('readyCount'),
                style: theme.textTheme.bodySmall,
              ),
            ),
          const SizedBox(height: 16),
          Text(_summary(l10n)),
          if (!canStart)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(l10n.roomTooSmall, style: TextStyle(color: theme.colorScheme.error)),
            )
          else if (!host.everyoneReady)
            // The game waits for everyone to say they are ready.
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(l10n.roomWaitingReady, key: const Key('waitingReady'), style: theme.textTheme.bodySmall),
            ),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const Key('hostStart'),
            icon: const Icon(Icons.play_arrow),
            label: Text(l10n.startGame),
            onPressed: canStart && host.everyoneReady ? _start : null,
          ),
        ],
      ),
    );
  }
}
