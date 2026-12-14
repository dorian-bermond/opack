import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../catalog/domain/models.dart';
import '../../draft/domain/draft_session.dart';
import '../../play/domain/draft_options.dart';
import '../../packs/domain/pack_source.dart';
import '../../pools/domain/pool.dart';
import '../domain/bot_picker.dart';
import '../domain/multi_draft.dart';
import '../domain/protocol.dart';

/// Whether an IPv4 address is Tailscale's (the 100.64.0.0/10 range it
/// hands out): one that works across the internet, not only on the
/// local network.
bool isTailscaleAddress(String address) {
  final parts = address.split(':').first.split('.');
  if (parts.length != 4) return false;
  final first = int.tryParse(parts[0]);
  final second = int.tryParse(parts[1]);
  return first == 100 && second != null && second >= 64 && second <= 127;
}

/// Where a room stands.
enum RoomPhase { lobby, sealed, draft }

/// The room as the host sees it: the players seated, the game on and
/// what the host's own seat holds.
class RoomState {
  const RoomState({
    required this.phase,
    required this.players,
    this.format,
    this.hostPacks,
    this.hostSeat,
    this.sealedOverview = const [],
  });

  final RoomPhase phase;
  final List<RoomPlayer> players;
  final PlayFormat? format;

  /// The host's packs once sealed is dealt.
  final List<List<CardData>>? hostPacks;

  /// Everyone's sealed packs, to look over.
  final List<SeatPool> sealedOverview;

  /// The host's seat once a draft runs.
  final SeatView? hostSeat;
}

/// A room on the local network: this device deals and passes, the
/// others join by address and code. Seat 0 is the host.
///
/// The others join from the app, or from a browser: given a [page], the
/// host serves it at its address, a light player's side that needs no
/// install, and the cards' pictures with it ([imageOf]).
class RoomHost {
  RoomHost({
    required this.game,
    required this.name,
    required this.hostName,
    this.localNames = const [],
    this.page,
    this.imageOf,
    this.linkOf,
    this.bind = realBind,
    Random? random,
  }) : _random = random ?? Random() {
    code = newRoomCode(_random.nextInt);
  }

  /// Opens the server at [port] (`0` for any free one); null opens none,
  /// the room then playing on this device alone (tests).
  final Future<HttpServer?> Function(int port) bind;

  /// The real thing: a server on every IPv4 address of this device.
  static Future<HttpServer?> realBind(int port) => HttpServer.bind(InternetAddress.anyIPv4, port);

  /// The game played and what the room plays (a pool's name, or how its
  /// boosters come), told to those who join; set as the host chooses, in
  /// the lobby (see [describe]).
  Game game;
  String name;
  final String hostName;

  /// Tells everyone what is played now: [game] and [name] as chosen.
  void describe({required Game game, required String name}) {
    if (this.game == game && this.name == name) return;
    this.game = game;
    this.name = name;
    _broadcast(encodeMessage('game', {'game': game.name, 'pool': name}));
  }

  /// The people sharing this device after the host: they sit right
  /// after the host to begin with; others join after them.
  final List<String> localNames;

  /// The host's seat: 0 until seats are swapped.
  int hostSeat = 0;

  /// The local players' seats, by name.
  late final Map<int, String> _locals = {for (final (i, name) in localNames.indexed) i + 1: name};

  /// How many seats this device holds: the host and [localNames].
  int get localSeats => 1 + localNames.length;

  /// The seats at this device, the host's first, then in seat order.
  List<int> get localSeatList => [hostSeat, ...(_locals.keys.toList()..sort())];

  /// How many seats the table is planned for before a draft starts: the
  /// bots' seats show from then on. Nothing before.
  int _plannedSeats = 0;
  set plannedSeats(int seats) {
    _plannedSeats = seats;
    _publishPlayers();
  }

  /// The colors held: the host's, the locals' and the bots' by seat;
  /// the joiners carry their own.
  int _hostColor = seatPalette.first;
  final _localColors = <int, int>{};
  final _botColors = <int, int>{};

  /// What each bot leans towards, by seat; handed to the draft when it
  /// starts, changed on the fly after.
  final botBiases = <int, BotBias>{};

  void setBotBias(int seat, BotBias bias) {
    if (bias.isEmpty) {
      botBiases.remove(seat);
      _draft?.biases.remove(seat);
    } else {
      botBiases[seat] = bias;
      _draft?.biases[seat] = bias;
    }
    _publishPlayers();
  }

  /// The colors held so far, by whoever holds them.
  Set<int> get _colorsHeld => {
    _hostColor,
    ..._localColors.values,
    ..._botColors.values,
    for (final c in _clients.values) c.color,
  };

  /// The first color of the palette no seat holds (the first, failing that).
  int freeColor() {
    final taken = _colorsHeld;
    return seatPalette.where((c) => !taken.contains(c)).firstOrNull ?? seatPalette.first;
  }

  int _colorOfLocal(int seat) => _localColors[seat] ??= freeColor();
  int _colorOfBot(int seat) => _botColors[seat] ??= freeColor();

  /// Gives [seat] a [color]: the host's own, a local player's or a bot's
  /// (a joiner picks their own). Nothing for a color another seat holds.
  void setColor(int seat, int color) {
    if (players.any((p) => p.seat != seat && p.color == color)) return;
    if (seat == hostSeat) {
      _hostColor = color;
    } else if (_locals.containsKey(seat)) {
      _localColors[seat] = color;
    } else if (_clients[seat] case final c?) {
      c.color = color;
    } else {
      _botColors[seat] = color;
    }
    _publishPlayers();
  }

  /// Swaps whoever sits at [a] and [b] (a bot, nobody yet, counts), in
  /// the lobby only: the packs pass in seat order once the game is on.
  void swapSeats(int a, int b) {
    if (a == b || state.value.phase != RoomPhase.lobby) return;
    void swapIn<T>(Map<int, T> map) {
      final (va, vb) = (map.remove(a), map.remove(b));
      if (va != null) map[b] = va;
      if (vb != null) map[a] = vb;
    }

    if (hostSeat == a) {
      hostSeat = b;
    } else if (hostSeat == b) {
      hostSeat = a;
    }
    swapIn(_locals);
    swapIn(_localColors);
    swapIn(_botColors);
    swapIn(botBiases);
    swapIn(_clients);
    for (final MapEntry(key: seat, value: client) in _clients.entries) {
      client.seat = seat;
    }
    _publishPlayers();
  }

  /// The name of a seat: the host's, a local player's, a joiner's, a bot's.
  String nameOf(int seat) => players.where((p) => p.seat == seat).firstOrNull?.name ?? 'Player $seat';
  final Random _random;
  late final String code;

  /// The HTML page a browser gets at the room's address; none, no page.
  final String? page;

  /// The picture file of a card of the pool, for the browsers; `null`
  /// when it has none (they show the card's name instead).
  final Future<File?> Function(CardData card)? imageOf;

  /// The web address a card's picture is downloaded from, for a browser to
  /// get it there itself rather than through this device: the first place
  /// to look at [attempt] 0, the next ones after it; `null` when that
  /// place has none or there is no such place.
  final Future<Uri?> Function(CardData card, int attempt)? linkOf;

  /// The cards dealt so far, by id, to answer for a picture: only those
  /// of the boosters opened in the room, from whichever pools.
  final _cards = <String, CardData>{};

  /// Tells the room of [cards] (dealt, or about to be), for pictures.
  void know(Iterable<CardData> cards) {
    for (final card in cards) {
      _cards[card.id] = card;
    }
  }

  /// The link that opens the room's page in a browser at [address]
  /// (`host:port`), the code filled in.
  String browserLink(String address) => 'http://$address/?code=$code';

  /// The same link at a public [address] (an `https://…` one a tunnel
  /// gave), for players elsewhere.
  String publicLink(Uri address) => address.replace(path: '/', queryParameters: {'code': code}).toString();

  HttpServer? _server;
  final _clients = <int, _Client>{};
  MultiDraft? _draft;

  /// What the draft offers its drafters, as the host chose.
  DraftOptions _options = const DraftOptions();
  List<List<List<CardData>>>? _sealed;

  /// Once stopped, nothing is published any more: sockets still close late.
  bool _closed = false;

  final state = ValueNotifier<RoomState>(const RoomState(phase: RoomPhase.lobby, players: []));

  int get port => _server?.port ?? 0;

  /// Listens on [port] (`0` for any free one).
  Future<void> start({int port = 0}) async {
    final server = await bind(port);
    _server = server;
    server?.listen(_serve, onError: (_) {});
    _publishPlayers();
  }

  /// The addresses others may reach this device at, IPv4 on the local
  /// network, as `address:port`.
  Future<List<String>> addresses() async {
    if (_server == null) return const [];
    final interfaces = await NetworkInterface.list(type: InternetAddressType.IPv4, includeLoopback: false);
    return [
      for (final i in interfaces)
        for (final a in i.addresses) '${a.address}:$port',
    ];
  }

  /// A plain request, from a browser: the page at the root, a card's
  /// picture at `/card/<id>?code=<code>`, nothing else.
  ///
  /// With `&try=<n>` the picture is not sent but pointed to: a redirect to
  /// the web address it is downloaded from (see [linkOf]), so the browser
  /// gets it from its source, quickly and without this device's upload; a
  /// 404 when that place has none, for the browser to try the next. Without
  /// `try`, this device sends the picture itself (it has or downloads it).
  Future<void> _serveFile(HttpRequest request) async {
    final response = request.response;
    Future<void> refuse(int status) async {
      response.statusCode = status;
      await response.close();
    }

    try {
      if (request.method != 'GET') return await refuse(HttpStatus.methodNotAllowed);
      final segments = request.uri.pathSegments;
      final page = this.page;
      if (page != null && (segments.isEmpty || (segments.length == 1 && segments.single == 'index.html'))) {
        response.headers
          ..contentType = ContentType('text', 'html', charset: 'utf-8')
          ..set(HttpHeaders.cacheControlHeader, 'no-cache');
        response.write(page);
        return await response.close();
      }
      if (segments.length == 2 && segments.first == 'card') {
        // Only for who has the room's code, only cards of the pool.
        if (request.uri.queryParameters['code'] != code) return await refuse(HttpStatus.forbidden);
        final card = _cards[segments[1]];
        if (card != null && request.uri.queryParameters['try'] != null) {
          final attempt = int.tryParse(request.uri.queryParameters['try']!);
          final link = attempt == null || attempt < 0 ? null : await linkOf?.call(card, attempt);
          if (link == null) return await refuse(HttpStatus.notFound);
          response
            ..statusCode = HttpStatus.found
            ..headers.set(HttpHeaders.locationHeader, '$link')
            ..headers.set(HttpHeaders.cacheControlHeader, 'max-age=3600');
          return await response.close();
        }
        final file = card == null ? null : await imageOf?.call(card);
        if (file == null || !await file.exists()) return await refuse(HttpStatus.notFound);
        response.headers
          ..contentType = switch (file.path.split('.').last.toLowerCase()) {
            'png' => ContentType('image', 'png'),
            'webp' => ContentType('image', 'webp'),
            _ => ContentType('image', 'jpeg'),
          }
          ..set(HttpHeaders.cacheControlHeader, 'max-age=3600');
        await response.addStream(file.openRead());
        return await response.close();
      }
      return await refuse(HttpStatus.notFound);
    } on Object {
      // A browser that went away mid-answer, a picture that failed: nothing to tell.
      try {
        await refuse(HttpStatus.internalServerError);
      } on Object {
        // The answer was already on its way.
      }
    }
  }

  Future<void> _serve(HttpRequest request) async {
    if (!WebSocketTransformer.isUpgradeRequest(request)) return _serveFile(request);
    final socket = await WebSocketTransformer.upgrade(request);
    _Client? client;
    socket.listen(
      (data) {
        final message = decodeMessage(data);
        if (message == null) return;
        switch (message['type']) {
          case 'join':
            if (client != null) return;
            if (message['code'] != code) {
              socket.add(encodeMessage('error', {'message': 'code'}));
              socket.close();
              return;
            }
            if (state.value.phase != RoomPhase.lobby) {
              socket.add(encodeMessage('error', {'message': 'started'}));
              socket.close();
              return;
            }
            final seat = _freeSeat();
            client = _Client(seat, '${message['name'] ?? 'Player $seat'}', socket, color: freeColor());
            _clients[seat] = client!;
            socket.add(
              encodeMessage('welcome', {
                'version': protocolVersion,
                'seat': seat,
                'game': game.name,
                'pool': name,
                'players': [for (final p in players) playerToJson(p)],
              }),
            );
            _publishPlayers();
          case 'ready':
            // Said in the lobby, before the game: who is set for the host to start.
            if (client case final c? when state.value.phase == RoomPhase.lobby) {
              c.ready = message['ready'] == true;
              _publishPlayers();
            }
          case 'pick':
            if (client case final c?) pick(c.seat, '${message['card']}');
          case 'undo':
            if (client case final c?) undo(c.seat);
          case 'color':
            // A joiner picks their own color, from what is free.
            if (client case final c? when message['color'] is int) setColor(c.seat, message['color'] as int);
        }
      },
      onDone: () {
        if (client case final c?) {
          c.connected = false;
          if (state.value.phase == RoomPhase.lobby) {
            // Gone before the game: the seat is free again, nobody is dealt in for it.
            _clients.remove(c.seat);
          } else if (_draft case final draft?) {
            // Gone during a draft: the seat is played for them, the others go on.
            draft.leave(c.seat).then((_) {
              if (!_closed) _publishDraft();
            });
          }
          _publishPlayers();
        }
      },
      onError: (_) {},
    );
  }

  /// The seats held by people: the host's, the locals', the joiners'.
  Set<int> get _humanSeats => {hostSeat, ..._locals.keys, ..._clients.keys};

  int _freeSeat() {
    var seat = 0;
    while (_humanSeats.contains(seat)) {
      seat++;
    }
    return seat;
  }

  /// Everyone seated: the host, the people at this device, the joiners,
  /// then the bots of a draft (or of the table planned), in seat order.
  List<RoomPlayer> get players {
    final humans = _humanSeats;
    final seats = _draft?.seats ?? max(_plannedSeats, humans.isEmpty ? 0 : humans.reduce(max) + 1);
    return [
      (seat: hostSeat, name: hostName, bot: false, connected: true, ready: true, color: _hostColor),
      for (final MapEntry(key: seat, value: name) in _locals.entries)
        (seat: seat, name: name, bot: false, connected: true, ready: true, color: _colorOfLocal(seat)),
      for (final c in _clients.values)
        (seat: c.seat, name: c.name, bot: false, connected: c.connected, ready: c.ready, color: c.color),
      for (var seat = 0; seat < seats; seat++)
        if (!humans.contains(seat))
          (
            seat: seat,
            name: botBiases[seat]?.name ?? 'Bot $seat',
            bot: true,
            connected: true,
            ready: true,
            color: _colorOfBot(seat),
          ),
    ]..sort((a, b) => a.seat - b.seat);
  }

  /// Whether everyone seated said they are ready: the game starts only
  /// then. The host is, and so is a room with nobody else in it.
  bool get everyoneReady => _clients.values.every((c) => c.ready);

  void _publishPlayers() {
    final list = players;
    _broadcast(
      encodeMessage('players', {
        'players': [for (final p in list) playerToJson(p)],
      }),
    );
    _set(players: list);
  }

  void _set({
    RoomPhase? phase,
    List<RoomPlayer>? players,
    PlayFormat? format,
    List<List<CardData>>? hostPacks,
    SeatView? hostSeat,
    List<SeatPool>? sealedOverview,
  }) {
    if (_closed) return;
    final s = state.value;
    state.value = RoomState(
      phase: phase ?? s.phase,
      players: players ?? s.players,
      format: format ?? s.format,
      hostPacks: hostPacks ?? s.hostPacks,
      hostSeat: hostSeat ?? s.hostSeat,
      sealedOverview: sealedOverview ?? s.sealedOverview,
    );
  }

  /// Deals everyone seated their packs by [deal] (one player's boosters a
  /// call) and sends each theirs; [format] names the game when one does.
  void startSealed(List<List<CardData>> Function() deal, {PlayFormat? format, bool showOverview = true}) {
    final locals = localSeatList;
    final seats = [...locals, ..._clients.keys];
    final dealt = <List<List<CardData>>>[];
    for (final _ in seats) {
      final packs = deal();
      for (final pack in packs) {
        know(pack);
      }
      dealt.add(packs);
    }
    _sealed = dealt;
    // Everyone's packs, for everyone to look over.
    final names = {for (final p in players) p.seat: p};
    final overview = [
      if (showOverview)
        for (final (i, seat) in seats.indexed)
        SeatPool(
          seat: seat,
          name: names[seat]?.name ?? 'Player $seat',
          bot: false,
          cards: [for (final pack in dealt[i]) ...pack],
        ),
    ];
    for (final (i, seat) in seats.indexed) {
      if (i < locals.length) continue;
      _clients[seat]?.send(
        encodeMessage('sealed', {
          'packs': [for (final pack in dealt[i]) cardsToJson(pack)],
          'overview': [for (final o in overview) o.toJson()],
        }),
      );
    }
    _set(phase: RoomPhase.sealed, format: format, hostPacks: dealt.first, sealedOverview: overview);
  }

  /// Starts a draft of [rounds] with [seats] seats: the people, bots for
  /// the rest; [format] names the game when one does.
  void startDraft(
    List<DraftRound> rounds, {
    required int seats,
    PlayFormat? format,
    BotPicker? picker,
    DraftOptions options = const DraftOptions(),
  }) {
    _options = options;
    final humans = _humanSeats;
    final total = [seats, humans.length, humans.reduce(max) + 1, _plannedSeats].reduce(max);
    _draft = MultiDraft(
      [for (final round in rounds) DraftRound(_Noted(round.source, know), picks: round.picks, burn: round.burn)],
      seats: total,
      humans: humans,
      synchronous: options.synchronous,
      random: _random,
      picker: picker,
      biases: botBiases,
    );
    _set(phase: RoomPhase.draft, format: format);
    _publishPlayers();
    _publishDraft();
  }

  /// [seat] picks [cardId]; the host's own seat is 0.
  Future<void> pick(int seat, String cardId) async {
    final draft = _draft;
    if (draft == null) return;
    final took = await draft.pickFor(seat, cardId);
    if (_closed) return;
    if (took) _publishDraft();
  }

  /// [seat] takes its last pick back, while it still can.
  Future<void> undo(int seat) async {
    final draft = _draft;
    if (draft == null) return;
    final undone = await draft.undoFor(seat);
    if (_closed) return;
    if (undone) _publishDraft();
  }

  SeatView seatView(int seat) {
    final draft = _draft!;
    final names = {for (final p in players) p.seat: p.name};
    return draft.seatView(
      seat,
      nameOf: (s) => names[s] ?? 'Player $s',
      history: _options.history,
      wheel: _options.wheel,
      overview: _options.overview,
      undo: _options.undo,
    );
  }

  void _publishDraft() {
    for (final c in _clients.values) {
      c.send(encodeMessage('draft', seatView(c.seat).toJson()));
    }
    _set(hostSeat: seatView(hostSeat));
  }

  void _broadcast(String message) {
    if (_closed) return;
    for (final c in _clients.values) {
      c.send(message);
    }
  }

  /// Closes the room: every player is told and dropped.
  Future<void> stop() async {
    if (_closed) return;
    _closed = true;
    for (final c in _clients.values) {
      await c.socket.close();
    }
    _clients.clear();
    await _server?.close(force: true);
    _server = null;
    state.dispose();
  }

  /// The sealed packs dealt to everyone, by seat order (tests).
  @visibleForTesting
  List<List<List<CardData>>>? get sealedDeals => _sealed;

  /// The packs of the seats at this device, the host's first then in seat
  /// order (as [localSeatList]), once dealt.
  List<List<List<CardData>>>? get localPacks => _sealed?.sublist(0, localSeats);

  /// The local seats the draft waits on: the ones still to pick.
  Set<int> get waitingLocal {
    final locals = localSeatList.toSet();
    return {
      for (final s in _draft?.waitingOn ?? const <int>{})
        if (locals.contains(s)) s,
    };
  }

  bool get draftFinished => _draft?.isFinished ?? false;
}

/// A source whose packs are told to [note] as they are dealt.
class _Noted implements PackSource {
  const _Noted(this.source, this.note);

  final PackSource source;
  final void Function(Iterable<CardData> cards) note;

  @override
  List<CardData> nextPack() {
    final pack = source.nextPack();
    note(pack);
    return pack;
  }
}

class _Client {
  _Client(this.seat, this.name, this.socket, {required this.color});

  /// Changes when the host swaps seats in the lobby.
  int seat;
  final String name;
  final WebSocket socket;
  int color;
  bool connected = true;

  /// Whether the player said they are ready for the game to start.
  bool ready = false;

  void send(String message) {
    if (connected) socket.add(message);
  }
}
