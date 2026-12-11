import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../../card_info/domain/card_info.dart';
import '../../catalog/domain/models.dart';

/// What a bot leans towards, set by the host: colors it favors (Magic),
/// tags of the pool it favors (any game: a quality's value, a tag of
/// the host's own), cards it forces, and how strongly ([strength] from
/// 0, not at all, to 1).
class BotBias {
  const BotBias({this.colors = const {}, this.tags = const {}, this.cards = const {}, this.strength = 0.5, this.name});

  /// What the bot is called, given its leaning (made up from it, or the
  /// host's own); null, the plain "Bot n".
  final String? name;

  /// Color letters (W, U, B, R, G) the bot favors; nothing, no leaning.
  final Set<String> colors;

  /// Tags of the pool the bot favors: a card carrying one is rated up.
  final Set<String> tags;

  /// Ids of cards the bot takes over anything, when it sees them.
  final Set<String> cards;
  final double strength;

  bool get isEmpty => colors.isEmpty && tags.isEmpty && cards.isEmpty && name == null;

  /// How strongly it leans, in three steps: 0 slight, 1 plain, 2 strong.
  int get degree => strength < 0.34 ? 0 : (strength < 0.67 ? 1 : 2);

  BotBias copyWith({Set<String>? colors, Set<String>? tags, Set<String>? cards, double? strength, String? name}) =>
      BotBias(
        colors: colors ?? this.colors,
        tags: tags ?? this.tags,
        cards: cards ?? this.cards,
        strength: strength ?? this.strength,
        name: name ?? this.name,
      );

  /// The same leaning under no name of its own.
  BotBias unnamed() => BotBias(colors: colors, tags: tags, cards: cards, strength: strength);

  /// What a card's rating is multiplied by: a forced card well above
  /// everything, a card of the favored colors up, one of other colors
  /// down, colorless and partly on-color cards as they are; a card
  /// carrying a favored tag ([cardTags]) up.
  double factor(CardData card, MtgCardInfo? info, {Iterable<String> cardTags = const []}) {
    var f = 1.0;
    if (cards.contains(card.id)) f *= 1 + 4 * strength;
    if (tags.isNotEmpty && cardTags.any(tags.contains)) f *= 1 + strength;
    final cardColors = info?.colors ?? const <String>[];
    if (colors.isNotEmpty && cardColors.isNotEmpty) {
      final on = cardColors.where(colors.contains).length;
      if (on == cardColors.length) {
        f *= 1 + strength;
      } else if (on == 0) {
        f *= max(0.05, 1 - strength);
      }
    }
    return f;
  }
}

/// One bot's turn: its pack, its pool, how many cards it takes, whether
/// it takes the best (a pick) or the worst (a burn), and its leaning.
typedef BotTurn = ({List<CardData> pack, List<CardData> pool, int count, bool best, BotBias bias});

/// How the bots choose. [pickMany] answers each turn's cards, as many as
/// asked, out of its pack.
abstract class BotPicker {
  Future<List<List<CardData>>> pickMany(List<BotTurn> turns);
}

/// A rating per card of a pack, as a picker sees them; the [count]
/// highest (or lowest) taken.
List<CardData> takeByRating(List<CardData> pack, Map<String, double> ratings, {required int count, required bool best, Random? random}) {
  final rnd = random ?? Random();
  // Ties broken at random: the same shuffle, then a stable sort.
  final shuffled = [...pack]..shuffle(rnd);
  shuffled.sort((a, b) {
    final ra = ratings[a.id] ?? 0, rb = ratings[b.id] ?? 0;
    return best ? rb.compareTo(ra) : ra.compareTo(rb);
  });
  return shuffled.take(count).toList();
}

/// The built-in bot: a card's score when it has one (a cube's rating),
/// else its rarity, the leaning applied on top.
class HeuristicPicker implements BotPicker {
  HeuristicPicker({this.infoOf, this.tagsOf, Random? random}) : _random = random ?? Random();

  final MtgCardInfo? Function(CardData card)? infoOf;

  /// The tags a card carries in its pool, for the leaning.
  final Iterable<String> Function(CardData card)? tagsOf;
  final Random _random;

  Map<String, double> ratings(BotTurn turn) => {
        for (final c in turn.pack)
          c.id: (c.score ?? c.rarity.index.toDouble() + 1) *
              turn.bias.factor(c, infoOf?.call(c), cardTags: tagsOf?.call(c) ?? const []),
      };

  @override
  Future<List<List<CardData>>> pickMany(List<BotTurn> turns) async => [
        for (final turn in turns) takeByRating(turn.pack, ratings(turn), count: turn.count, best: turn.best, random: _random),
      ];
}

/// CubeCobra's draft bot, asked over the web which card it would take: a
/// model trained on human picks, given the pack and the pool as Scryfall
/// oracle ids. Cards it does not know, or a service not answering, fall
/// back on the built-in bot for that turn.
class CubeCobraPicker implements BotPicker {
  CubeCobraPicker({
    required this.oracleOf,
    required this.fallback,
    this.infoOf,
    this.tagsOf,
    http.Client? client,
    Uri? endpoint,
    this.timeout = const Duration(seconds: 8),
    Random? random,
  })  : _client = client ?? http.Client(),
        endpoint = endpoint ?? defaultEndpoint,
        _random = random ?? Random();

  static final defaultEndpoint = Uri.parse('https://cubecobra.com/api/draftbots/batchpredict/');

  /// A card's oracle id, null when unknown (no details yet, not a Magic
  /// card): the turn then goes to [fallback].
  final String? Function(CardData card) oracleOf;
  final MtgCardInfo? Function(CardData card)? infoOf;
  final Iterable<String> Function(CardData card)? tagsOf;
  final BotPicker fallback;
  final http.Client _client;
  final Uri endpoint;
  final Duration timeout;
  final Random _random;

  /// The service takes this many turns a call.
  static const batch = 20;

  @override
  Future<List<List<CardData>>> pickMany(List<BotTurn> turns) async {
    final answers = List<List<CardData>?>.filled(turns.length, null);
    // The turns the service can judge: every card of the pack known.
    final askable = [
      for (final (i, t) in turns.indexed)
        if (t.pack.isNotEmpty && t.pack.every((c) => oracleOf(c) != null)) i,
    ];
    for (var at = 0; at < askable.length; at += batch) {
      final slice = askable.sublist(at, min(at + batch, askable.length));
      final ratings = await _ask([for (final i in slice) turns[i]]);
      if (ratings == null) break;
      for (final (j, i) in slice.indexed) {
        final turn = turns[i];
        final byOracle = ratings[j];
        if (byOracle.isEmpty) continue;
        final byId = {
          for (final c in turn.pack)
            c.id: (byOracle[oracleOf(c)] ?? 0) *
                turn.bias.factor(c, infoOf?.call(c), cardTags: tagsOf?.call(c) ?? const []),
        };
        answers[i] = takeByRating(turn.pack, byId, count: turn.count, best: turn.best, random: _random);
      }
    }
    final left = [for (final (i, a) in answers.indexed) if (a == null) i];
    if (left.isNotEmpty) {
      final rest = await fallback.pickMany([for (final i in left) turns[i]]);
      for (final (j, i) in left.indexed) {
        answers[i] = rest[j];
      }
    }
    return [for (final a in answers) a!];
  }

  /// The service's rating of each card of each turn's pack, by oracle
  /// id; null when it did not answer.
  Future<List<Map<String, double>>?> _ask(List<BotTurn> turns) async {
    try {
      final response = await _client
          .post(
            endpoint,
            headers: const {'Content-Type': 'application/json', 'Accept': 'application/json'},
            body: jsonEncode({
              'inputs': [
                for (final t in turns)
                  {
                    'pack': [for (final c in t.pack) oracleOf(c)],
                    'picks': [for (final c in t.pool) ?oracleOf(c)],
                  },
              ],
            }),
          )
          .timeout(timeout);
      if (response.statusCode != 200) return null;
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final results = body['prediction'] as List? ?? const [];
      return [
        for (var i = 0; i < turns.length; i++)
          {
            for (final item in (i < results.length ? results[i] as List? : null) ?? const [])
              (item as Map<String, dynamic>)['oracle'] as String: ((item['rating'] as num?) ?? 0).toDouble(),
          },
      ];
    } on Object {
      return null;
    }
  }
}
