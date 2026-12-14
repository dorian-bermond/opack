import 'dart:async';
import 'dart:math';

import '../../catalog/domain/models.dart';
import '../../draft/domain/draft_session.dart';
import 'bot_picker.dart';
import 'protocol.dart';

/// A pack going round the table: its cards, and a number to know it
/// again when it comes back.
class _Pack {
  _Pack(this.id, this.cards) : size = cards.length;

  final int id;
  final List<CardData> cards;

  /// How many cards it came with.
  final int size;
}

/// A booster draft where any seat may be a person ([humans]) and the
/// others are bots. Each person picks from the pack in hand at their own
/// pace. [synchronous], the packs move on together once every person is
/// done with theirs, the bots taking their cards then; otherwise each
/// pack moves on as soon as its holder is done, queueing up at the next
/// seat, the bots picking as packs reach them. Packs pass left on odd
/// rounds and right on even ones, as in [DraftSession].
///
/// Every seat keeps a [history] of the packs it held and what it took
/// from each, and the [wheelFor] a pack coming back: the cards others
/// took from it since the seat last held it.
class MultiDraft {
  MultiDraft(
    this.rounds, {
    required this.seats,
    required this.humans,
    this.synchronous = true,
    Random? random,
    BotPicker? picker,
    Map<int, BotBias> biases = const {},
  }) : _random = random ?? Random(),
       picker = picker ?? HeuristicPicker(random: random),
       biases = {...biases},
       assert(humans.every((s) => s >= 0 && s < seats)) {
    pools = List.generate(seats, (_) => <CardData>[]);
    _startRound();
  }

  final List<DraftRound> rounds;
  final int seats;
  final Set<int> humans;
  final bool synchronous;
  final Random _random;

  /// How the bots choose, and what each one leans towards, by seat.
  final BotPicker picker;
  final Map<int, BotBias> biases;

  /// The bots choosing (and packs moving): picks wait for it.
  Future<void>? _ending;

  /// Whether the bots are choosing right now.
  bool get botsThinking => _ending != null;

  late final List<List<CardData>> pools;

  /// Each seat's packs: the first in hand, the others waiting behind it
  /// (several only when the packs move on their own).
  late List<List<_Pack>> _queues;
  int round = 1;
  int _nextPackId = 0;

  /// Packs each seat is done with this round.
  final _completed = <int, int>{};

  /// Cards each seat took or burned from the pack in hand.
  final _picked = <int, int>{};
  final _burned = <int, int>{};

  /// What each seat did to the pack in hand, in order, to take back.
  final _actions = <int, List<(CardData, bool)>>{};

  /// The packs each seat held, as they came, and what it took from each.
  final history = <int, List<PackSnapshot>>{};

  /// The cards of each pack as each seat last held it, by (pack, seat).
  final _lastSeen = <(int, int), List<CardData>>{};

  /// The cards others took from the pack in hand since the seat last
  /// held it; nothing for a pack never seen.
  final _wheel = <int, List<CardData>>{};

  /// How many cards the pack in hand had lost before [seat] first saw it:
  /// unknown to the seat, by (pack, seat).
  final _unseen = <(int, int), int>{};

  bool get isFinished => round > rounds.length;

  DraftRound get currentRound => rounds[round - 1];

  _Pack? _inHand(int seat) => isFinished ? null : _queues[seat].firstOrNull;

  List<CardData> packFor(int seat) => _inHand(seat)?.cards ?? const [];

  /// The pack in hand's number in the round for [seat]: one past the
  /// packs it is done with.
  int pickOf(int seat) => (_completed[seat] ?? 0) + 1;

  /// The pick everyone is at, the packs moving together; the least far
  /// seat's when they move on their own.
  int get pick => isFinished ? 1 : [for (var s = 0; s < seats; s++) pickOf(s)].reduce(min);

  List<CardData> wheelFor(int seat) => _wheel[seat] ?? const [];

  /// How many cards others took from the pack in hand before [seat] ever
  /// saw it: cards it cannot know.
  int unseenFor(int seat) {
    final pack = _inHand(seat);
    return pack == null ? 0 : _unseen[(pack.id, seat)] ?? 0;
  }

  int _picksDue(int seat) => min(currentRound.picks, packFor(seat).length + (_picked[seat] ?? 0));
  int _burnsDue(int seat) => min(currentRound.burn, packFor(seat).length + (_burned[seat] ?? 0));

  DraftPhase phaseFor(int seat) => (_picked[seat] ?? 0) < _picksDue(seat) ? DraftPhase.pick : DraftPhase.burn;

  /// Cards [seat] still has to pick (or burn) from the pack in hand; `0`
  /// once done, or with no pack in hand.
  int remainingFor(int seat) {
    if (isFinished || _inHand(seat) == null) return 0;
    return phaseFor(seat) == DraftPhase.pick
        ? _picksDue(seat) - (_picked[seat] ?? 0)
        : _burnsDue(seat) - (_burned[seat] ?? 0);
  }

  bool doneFor(int seat) => remainingFor(seat) == 0;

  /// The people still to pick from the pack in hand.
  Set<int> get waitingOn => isFinished
      ? const {}
      : {
          for (final seat in humans)
            if (!doneFor(seat)) seat,
        };

  /// The people done with the pack in hand (or holding none yet).
  Set<int> get doneSeats => isFinished
      ? const {}
      : {
          for (final seat in humans)
            if (doneFor(seat)) seat,
        };

  /// Whether [seat] may take back what it did to the pack in hand: it
  /// did something, and the pack is still there to put it back in.
  bool canUndo(int seat) => !isFinished && (_actions[seat]?.isNotEmpty ?? false) && _inHand(seat) != null;

  /// The people who left: their seat is played for them from then on.
  final _left = <int>{};

  /// [seat]'s player is gone: the hand in progress is finished as a bot
  /// would (the best cards picked, the worst burned), and so is every
  /// later one, so the others are not left waiting on it.
  Future<void> leave(int seat) async {
    if (_ending case final ending?) await ending;
    if (isFinished || !humans.contains(seat) || !_left.add(seat)) return;
    await _advance();
  }

  /// [seat] takes (or burns) the card [cardId] from the pack in hand.
  /// Answers whether something happened: nothing while the seat is done
  /// with the pack or the card is not in hand.
  Future<bool> pickFor(int seat, String cardId) async {
    // The bots still choosing: the pick waits for them.
    if (_ending case final ending?) await ending;
    if (isFinished || !humans.contains(seat) || doneFor(seat)) return false;
    final card = packFor(seat).where((c) => c.id == cardId).firstOrNull;
    if (card == null || _left.contains(seat)) return false;
    _apply(seat, card);
    await _advance();
    return true;
  }

  /// [seat] takes back the last thing it did to the pack in hand: the
  /// card picked goes back from its pool, the card burned back in.
  /// Answers whether something was taken back.
  Future<bool> undoFor(int seat) async {
    if (_ending case final ending?) await ending;
    if (!canUndo(seat) || !humans.contains(seat) || _left.contains(seat)) return false;
    final (card, picked) = _actions[seat]!.removeLast();
    final pack = _inHand(seat)!;
    if (picked) {
      pools[seat].remove(card);
      _picked[seat] = (_picked[seat] ?? 1) - 1;
      history[seat]?.lastOrNull?.taken.remove(card);
    } else {
      _burned[seat] = (_burned[seat] ?? 1) - 1;
      history[seat]?.lastOrNull?.burned.remove(card);
    }
    pack.cards.add(card);
    return true;
  }

  /// [seat] takes [card] from the pack in hand, or burns it, as its phase
  /// says; remembered to take back, and in the history.
  void _apply(int seat, CardData card) {
    final pack = _inHand(seat)!;
    final picking = phaseFor(seat) == DraftPhase.pick;
    if (picking) {
      pack.cards.remove(card);
      pools[seat].add(card);
      _picked[seat] = (_picked[seat] ?? 0) + 1;
      history[seat]?.lastOrNull?.taken.add(card);
    } else {
      pack.cards.remove(card);
      _burned[seat] = (_burned[seat] ?? 0) + 1;
      history[seat]?.lastOrNull?.burned.add(card);
    }
    (_actions[seat] ??= []).add((card, picking));
  }

  /// Plays the hands of those who left, has the bots play theirs, moves
  /// the packs on as the mode says, as long as anything moves.
  Future<void> _advance() async {
    final ending = _run();
    _ending = ending;
    try {
      await ending;
    } finally {
      _ending = null;
    }
  }

  Future<void> _run() async {
    while (!isFinished) {
      for (final seat in _left) {
        while (!doneFor(seat)) {
          _apply(seat, _botChoice(packFor(seat), best: phaseFor(seat) == DraftPhase.pick));
        }
      }
      if (synchronous) {
        if (waitingOn.isNotEmpty) return;
        await _botsPlay([
          for (var s = 0; s < seats; s++)
            if (!humans.contains(s)) s,
        ]);
        _passAll();
      } else {
        // The bots with a pack in hand pick, then every pack done moves on.
        await _botsPlay([
          for (var s = 0; s < seats; s++)
            if (!humans.contains(s) && !doneFor(s)) s,
        ]);
        var moved = false;
        for (var s = 0; s < seats; s++) {
          if (_inHand(s) != null && doneFor(s)) {
            _passOne(s);
            moved = true;
          }
        }
        if (!moved) return;
      }
      _endRoundIfOver();
    }
  }

  /// The bots of [bots] take their cards from the packs in hand, by
  /// [picker], then burn.
  Future<void> _botsPlay(List<int> bots) async {
    final playing = [
      for (final s in bots)
        if (packFor(s).isNotEmpty && !doneFor(s)) s,
    ];
    if (playing.isEmpty) return;
    BotTurn turnOf(int seat, {required int count, required bool best}) => (
      pack: [...packFor(seat)],
      pool: [...pools[seat]],
      count: count,
      best: best,
      bias: biases[seat] ?? const BotBias(),
    );
    if (currentRound.picks > 0) {
      final picks = await picker.pickMany([for (final s in playing) turnOf(s, count: remainingFor(s), best: true)]);
      for (final (i, seat) in playing.indexed) {
        for (final card in picks[i]) {
          if (packFor(seat).contains(card) && phaseFor(seat) == DraftPhase.pick) _apply(seat, card);
        }
      }
    }
    if (currentRound.burn > 0) {
      final burning = [
        for (final s in playing)
          if (packFor(s).isNotEmpty && !doneFor(s)) s,
      ];
      if (burning.isNotEmpty) {
        final burns = await picker.pickMany([for (final s in burning) turnOf(s, count: remainingFor(s), best: false)]);
        for (final (i, seat) in burning.indexed) {
          for (final card in burns[i]) {
            if (packFor(seat).contains(card) && !doneFor(seat)) _apply(seat, card);
          }
        }
      }
    }
  }

  /// The seat a pack goes to after [seat]: left on odd rounds.
  int _next(int seat) => (round.isOdd ? seat + 1 : seat - 1) % seats;

  /// Every pack moves on at once, the packs' cards left permitting.
  void _passAll() {
    final leaving = [for (var s = 0; s < seats; s++) _queues[s].removeAt(0)];
    for (var s = 0; s < seats; s++) {
      _leftHand(s);
      final pack = leaving[s];
      _lastSeen[(pack.id, s)] = [...pack.cards];
      if (pack.cards.isNotEmpty) _queues[_next(s)].add(pack);
    }
    for (var s = 0; s < seats; s++) {
      _receive(s);
    }
  }

  /// The pack in hand of [seat], done with, moves on to the next seat.
  void _passOne(int seat) {
    final pack = _queues[seat].removeAt(0);
    _lastSeen[(pack.id, seat)] = [...pack.cards];
    _leftHand(seat);
    if (pack.cards.isNotEmpty) {
      final next = _next(seat);
      final wasEmpty = _queues[next].isEmpty;
      _queues[next].add(pack);
      if (wasEmpty) _receive(next);
    }
    _receive(seat);
  }

  /// [seat]'s pack left its hand: a pack done with.
  void _leftHand(int seat) {
    _completed[seat] = (_completed[seat] ?? 0) + 1;
    _picked.remove(seat);
    _burned.remove(seat);
    _actions.remove(seat);
    _wheel.remove(seat);
  }

  /// The pack now in hand at [seat], if any, noted: what came back from
  /// it (against how it left the hand last time), how it looks for the
  /// history.
  void _receive(int seat) {
    final pack = _inHand(seat);
    if (pack == null) return;
    final seen = _lastSeen[(pack.id, seat)];
    _unseen[(pack.id, seat)] ??= pack.size - pack.cards.length;
    if (seen != null) {
      final now = {for (final c in pack.cards) c.id};
      _wheel[seat] = [
        for (final c in seen)
          if (!now.contains(c.id)) c,
      ];
    }
    (history[seat] ??= []).add(PackSnapshot(round: round, pick: pickOf(seat), cards: [...pack.cards]));
  }

  void _endRoundIfOver() {
    if (_queues.any((q) => q.isNotEmpty)) return;
    round++;
    if (!isFinished) _startRound();
  }

  void _startRound() {
    _completed.clear();
    _picked.clear();
    _burned.clear();
    _actions.clear();
    _wheel.clear();
    _queues = List.generate(seats, (_) => [_Pack(_nextPackId++, currentRound.source.nextPack())]);
    for (var s = 0; s < seats; s++) {
      _receive(s);
    }
  }

  CardData _botChoice(List<CardData> pack, {required bool best}) {
    double value(CardData c) => c.score ?? c.rarity.index.toDouble();
    final target = best ? pack.map(value).reduce(max) : pack.map(value).reduce(min);
    final candidates = pack.where((c) => value(c) == target).toList();
    return candidates[_random.nextInt(candidates.length)];
  }
}

/// What a seat of the draft sees, as the room sends it to its player and
/// as a hot seat shows it: the pack in hand, the pool, who is waited on,
/// the history and the wheel, everyone's pool.
extension MultiDraftViews on MultiDraft {
  /// What [seat] sees; [history], [wheel], [overview] and [undo] left out
  /// when the host does not offer them.
  SeatView seatView(
    int seat, {
    required String Function(int seat) nameOf,
    bool history = true,
    bool wheel = true,
    bool overview = true,
    bool undo = true,
  }) => SeatView(
    round: min(round, rounds.length),
    rounds: rounds.length,
    pick: isFinished ? 1 : pickOf(seat),
    phase: isFinished ? DraftPhase.pick : phaseFor(seat),
    remaining: remainingFor(seat),
    pack: packFor(seat),
    pool: pools[seat],
    waiting: [
      for (final s in waitingOn)
        if (s != seat) nameOf(s),
    ],
    finished: isFinished,
    done: doneSeats.toList()..sort(),
    canUndo: undo && canUndo(seat),
    synchronous: synchronous,
    wheel: wheel ? wheelFor(seat) : const [],
    wheelUnseen: wheel ? unseenFor(seat) : 0,
    history: history ? this.history[seat] ?? const [] : const [],
    overview: [
      if (overview)
        for (var s = 0; s < seats; s++) SeatPool(seat: s, name: nameOf(s), bot: !humans.contains(s), cards: pools[s]),
    ],
  );
}
