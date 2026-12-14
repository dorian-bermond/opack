import 'dart:convert';

import '../../catalog/domain/models.dart';
import '../../draft/domain/draft_session.dart';

/// What the host and the players say to each other, as JSON lines over a
/// WebSocket. Every message is a map with a `type`.
///
/// Player to host: `join` {name, code, version}, `ready` {ready}, `pick`
/// {card}. The page
/// the host serves to browsers (`assets/play/join.html`) speaks it too.
/// Host to player: `welcome` {seat, game, pool, players}, `players`
/// {players}, `sealed` {packs}, `draft` {seat view}, `error` {message}.
const protocolVersion = 1;

/// One seat of the room: a person by name, a bot, whether the person is
/// connected, and whether they said they are ready for the host to start
/// (the host and the bots always are).
typedef RoomPlayer = ({int seat, String name, bool bot, bool connected, bool ready, int color});

/// The colors a seat may take, each one seat's at a time: eight, for
/// the eight seats of a table.
const seatPalette = [0xFFE57373, 0xFF64B5F6, 0xFF81C784, 0xFFFFD54F, 0xFFBA68C8, 0xFFFF8A65, 0xFF4DD0E1, 0xFFA1887F];

Map<String, Object?> playerToJson(RoomPlayer p) => {
  'seat': p.seat,
  'name': p.name,
  'bot': p.bot,
  'connected': p.connected,
  'ready': p.ready,
  'color': p.color,
};

RoomPlayer playerFromJson(Map<String, dynamic> json) => (
  seat: json['seat'] as int,
  name: json['name'] as String,
  bot: json['bot'] as bool? ?? false,
  connected: json['connected'] as bool? ?? true,
  ready: json['ready'] as bool? ?? false,
  color: json['color'] as int? ?? seatPalette.first,
);

/// A pack as a seat held it: its cards as it came, and what the seat
/// took and burned from it.
class PackSnapshot {
  PackSnapshot({
    required this.round,
    required this.pick,
    required this.cards,
    List<CardData>? taken,
    List<CardData>? burned,
  }) : taken = taken ?? [],
       burned = burned ?? [];

  factory PackSnapshot.fromJson(Map<String, dynamic> json) => PackSnapshot(
    round: json['round'] as int,
    pick: json['pick'] as int,
    cards: cardsFromJson(json['cards']),
    taken: cardsFromJson(json['taken']),
    burned: cardsFromJson(json['burned']),
  );

  final int round;
  final int pick;
  final List<CardData> cards;
  final List<CardData> taken;
  final List<CardData> burned;

  Map<String, Object?> toJson() => {
    'round': round,
    'pick': pick,
    'cards': cardsToJson(cards),
    'taken': cardsToJson(taken),
    'burned': cardsToJson(burned),
  };
}

/// A seat's pool, for everyone to look over.
class SeatPool {
  const SeatPool({required this.seat, required this.name, required this.bot, required this.cards});

  factory SeatPool.fromJson(Map<String, dynamic> json) => SeatPool(
    seat: json['seat'] as int,
    name: json['name'] as String,
    bot: json['bot'] as bool? ?? false,
    cards: cardsFromJson(json['cards']),
  );

  final int seat;
  final String name;
  final bool bot;
  final List<CardData> cards;

  Map<String, Object?> toJson() => {'seat': seat, 'name': name, 'bot': bot, 'cards': cardsToJson(cards)};
}

/// What a seat sees of a draft: the pack in hand, the pool so far, where
/// the draft is and whom it waits on; the packs it held, what came back,
/// everyone's pool.
class SeatView {
  const SeatView({
    required this.round,
    required this.rounds,
    required this.pick,
    required this.phase,
    required this.remaining,
    required this.pack,
    required this.pool,
    required this.waiting,
    required this.finished,
    this.done = const [],
    this.canUndo = false,
    this.synchronous = true,
    this.wheel = const [],
    this.wheelUnseen = 0,
    this.history = const [],
    this.overview = const [],
  });

  factory SeatView.fromJson(Map<String, dynamic> json) => SeatView(
    round: json['round'] as int,
    rounds: json['rounds'] as int,
    pick: json['pick'] as int,
    phase: DraftPhase.values.byName(json['phase'] as String),
    remaining: json['remaining'] as int,
    pack: cardsFromJson(json['pack']),
    pool: cardsFromJson(json['pool']),
    waiting: (json['waiting'] as List? ?? const []).cast<String>(),
    finished: json['finished'] as bool? ?? false,
    done: (json['done'] as List? ?? const []).cast<int>(),
    canUndo: json['canUndo'] as bool? ?? false,
    synchronous: json['synchronous'] as bool? ?? true,
    wheel: cardsFromJson(json['wheel']),
    wheelUnseen: json['wheelUnseen'] as int? ?? 0,
    history: [
      for (final h in (json['history'] as List? ?? const []).cast<Map<String, dynamic>>()) PackSnapshot.fromJson(h),
    ],
    overview: [
      for (final o in (json['overview'] as List? ?? const []).cast<Map<String, dynamic>>()) SeatPool.fromJson(o),
    ],
  );

  final int round;
  final int rounds;
  final int pick;
  final DraftPhase phase;

  /// Cards still to pick or burn this pass; `0` while waiting on others.
  final int remaining;
  final List<CardData> pack;
  final List<CardData> pool;

  /// The names of the people the pass waits on (oneself left out).
  final List<String> waiting;
  final bool finished;

  /// The seats of the people done with the pack in hand.
  final List<int> done;

  /// Whether the last pick may be taken back.
  final bool canUndo;

  /// Whether the packs move on together, everyone waited for.
  final bool synchronous;

  /// The cards others took from the pack in hand since it was last held.
  final List<CardData> wheel;

  /// How many cards others took from the pack in hand before it was ever
  /// seen: cards that cannot be known.
  final int wheelUnseen;

  /// The packs held so far, as they came, with what was taken from each.
  final List<PackSnapshot> history;

  /// Everyone's pool so far.
  final List<SeatPool> overview;

  Map<String, Object?> toJson() => {
    'round': round,
    'rounds': rounds,
    'pick': pick,
    'phase': phase.name,
    'remaining': remaining,
    'pack': cardsToJson(pack),
    'pool': cardsToJson(pool),
    'waiting': waiting,
    'finished': finished,
    'done': done,
    'canUndo': canUndo,
    'synchronous': synchronous,
    'wheel': cardsToJson(wheel),
    'wheelUnseen': wheelUnseen,
    'history': [for (final h in history) h.toJson()],
    'overview': [for (final o in overview) o.toJson()],
  };
}

List<Map<String, Object?>> cardsToJson(List<CardData> cards) => [
  for (final c in cards) {...c.toJson(), if (c.foil) 'foil': true},
];

List<CardData> cardsFromJson(Object? json) => [
  for (final c in (json as List? ?? const []).cast<Map<String, dynamic>>())
    c['foil'] == true ? CardData.fromJson(c).asFoil() : CardData.fromJson(c),
];

String encodeMessage(String type, Map<String, Object?> body) => jsonEncode({'type': type, ...body});

/// A message read back; `null` when it is not one.
Map<String, dynamic>? decodeMessage(Object? data) {
  if (data is! String) return null;
  try {
    final json = jsonDecode(data);
    return json is Map<String, dynamic> && json['type'] is String ? json : null;
  } on FormatException {
    return null;
  }
}

/// A room code: four letters easy to read out.
String newRoomCode(int Function(int) nextInt) {
  const letters = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
  return [for (var i = 0; i < 4; i++) letters[nextInt(letters.length)]].join();
}
