import 'dart:math';

import '../../catalog/domain/models.dart';
import '../../draft/domain/draft_session.dart';
import 'bot_picker.dart';
import 'protocol.dart';

/// A booster draft where any seat may be a person ([humans]) and the
/// others are bots. Each person picks from their own pack at their own
/// pace; once every person is done with the pass, the bots take their
/// cards and the packs move on. Packs pass left on odd rounds and right
/// on even ones, as in [DraftSession].
class MultiDraft {
  MultiDraft(
    this.rounds, {
    required this.seats,
    required this.humans,
    Random? random,
    BotPicker? picker,
    Map<int, BotBias> biases = const {},
  })  : _random = random ?? Random(),
        picker = picker ?? HeuristicPicker(random: random),
        biases = {...biases},
        assert(humans.every((s) => s >= 0 && s < seats)) {
    pools = List.generate(seats, (_) => <CardData>[]);
    _startRound();
  }

  final List<DraftRound> rounds;
  final int seats;
  final Set<int> humans;
  final Random _random;

  /// How the bots choose, and what each one leans towards, by seat.
  final BotPicker picker;
  final Map<int, BotBias> biases;

  /// The pass being ended, the bots choosing: picks wait for it.
  Future<void>? _ending;

  /// Whether the bots are choosing right now.
  bool get botsThinking => _ending != null;

  late final List<List<CardData>> pools;
  late List<List<CardData>> _packs;
  int round = 1;
  int pick = 1;

  /// Cards each person took or burned from the pack in hand this pass.
  final _picked = <int, int>{};
  final _burned = <int, int>{};

  bool get isFinished => round > rounds.length;

  DraftRound get currentRound => rounds[round - 1];

  List<CardData> packFor(int seat) => isFinished ? const [] : _packs[seat];

  int _picksDue(int seat) => min(currentRound.picks, _packs[seat].length + (_picked[seat] ?? 0));
  int _burnsDue(int seat) => min(currentRound.burn, _packs[seat].length + (_burned[seat] ?? 0));

  DraftPhase phaseFor(int seat) => (_picked[seat] ?? 0) < _picksDue(seat) ? DraftPhase.pick : DraftPhase.burn;

  /// Cards [seat] still has to pick (or burn) this pass; `0` once done.
  int remainingFor(int seat) {
    if (isFinished) return 0;
    return phaseFor(seat) == DraftPhase.pick
        ? _picksDue(seat) - (_picked[seat] ?? 0)
        : _burnsDue(seat) - (_burned[seat] ?? 0);
  }

  bool doneFor(int seat) => remainingFor(seat) == 0;

  /// The people the pass still waits on.
  Set<int> get waitingOn => isFinished ? const {} : {for (final seat in humans) if (!doneFor(seat)) seat};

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

  /// Plays the hands of those who left, then ends the pass once nobody is
  /// waited on, as often as that holds (everyone may be gone).
  Future<void> _advance() async {
    while (!isFinished) {
      for (final seat in _left) {
        while (!doneFor(seat)) {
          _apply(seat, _botChoice(_packs[seat], best: phaseFor(seat) == DraftPhase.pick));
        }
      }
      if (waitingOn.isNotEmpty) return;
      final ending = _endPass();
      _ending = ending;
      try {
        await ending;
      } finally {
        _ending = null;
      }
    }
  }

  /// [seat] takes [card] from its pack, or burns it, as its phase says.
  void _apply(int seat, CardData card) {
    if (phaseFor(seat) == DraftPhase.pick) {
      _take(seat, card);
      _picked[seat] = (_picked[seat] ?? 0) + 1;
    } else {
      _packs[seat].remove(card);
      _burned[seat] = (_burned[seat] ?? 0) + 1;
    }
  }

  /// [seat] takes (or burns) the card [cardId] from the pack in hand.
  /// Answers whether something happened: nothing while the seat is done
  /// for the pass or the card is not in hand.
  Future<bool> pickFor(int seat, String cardId) async {
    // The bots still choosing: the pick waits for the next pass.
    if (_ending case final ending?) await ending;
    if (isFinished || !humans.contains(seat) || doneFor(seat)) return false;
    final card = _packs[seat].where((c) => c.id == cardId).firstOrNull;
    if (card == null || _left.contains(seat)) return false;
    _apply(seat, card);
    await _advance();
    return true;
  }

  /// The bots take their cards, by [picker], then burn; then the packs
  /// move on.
  Future<void> _endPass() async {
    final bots = [for (var seat = 0; seat < seats; seat++) if (!humans.contains(seat) && _packs[seat].isNotEmpty) seat];
    BotTurn turnOf(int seat, {required int count, required bool best}) => (
          pack: [..._packs[seat]],
          pool: [...pools[seat]],
          count: count,
          best: best,
          bias: biases[seat] ?? const BotBias(),
        );
    if (currentRound.picks > 0) {
      final picks = await picker.pickMany([for (final s in bots) turnOf(s, count: currentRound.picks, best: true)]);
      for (final (i, seat) in bots.indexed) {
        for (final card in picks[i]) {
          if (_packs[seat].contains(card)) _take(seat, card);
        }
      }
    }
    if (currentRound.burn > 0) {
      final burning = [for (final s in bots) if (_packs[s].isNotEmpty) s];
      final burns = await picker.pickMany([for (final s in burning) turnOf(s, count: currentRound.burn, best: false)]);
      for (final (i, seat) in burning.indexed) {
        for (final card in burns[i]) {
          _packs[seat].remove(card);
        }
      }
    }
    _pass();
    pick++;
    _picked.clear();
    _burned.clear();
    if (_packs.every((p) => p.isEmpty)) {
      round++;
      pick = 1;
      if (!isFinished) _startRound();
    }
  }

  void _startRound() => _packs = List.generate(seats, (_) => currentRound.source.nextPack());

  void _take(int seat, CardData card) {
    _packs[seat].remove(card);
    pools[seat].add(card);
  }

  CardData _botChoice(List<CardData> pack, {required bool best}) {
    double value(CardData c) => c.score ?? c.rarity.index.toDouble();
    final target = best ? pack.map(value).reduce(max) : pack.map(value).reduce(min);
    final candidates = pack.where((c) => value(c) == target).toList();
    return candidates[_random.nextInt(candidates.length)];
  }

  void _pass() {
    final left = round.isOdd;
    _packs = List.generate(seats, (seat) {
      final from = left ? seat - 1 : seat + 1;
      return _packs[from % seats];
    });
  }
}

/// What a seat of the draft sees, as the room sends it to its player and
/// as a hot seat shows it: the pack in hand, the pool, who is waited on.
extension MultiDraftViews on MultiDraft {
  SeatView seatView(int seat, {required String Function(int seat) nameOf}) => SeatView(
        round: min(round, rounds.length),
        rounds: rounds.length,
        pick: pick,
        phase: isFinished ? DraftPhase.pick : phaseFor(seat),
        remaining: remainingFor(seat),
        pack: packFor(seat),
        pool: pools[seat],
        waiting: [for (final s in waitingOn) if (s != seat) nameOf(s)],
        finished: isFinished,
      );
}
