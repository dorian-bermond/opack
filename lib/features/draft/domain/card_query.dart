import '../../card_info/domain/card_filter.dart';
import '../../card_info/domain/card_info.dart';
import '../../catalog/domain/models.dart';

/// A search over cards as a drafter types it, Scryfall's way: words
/// looked for in the name and the text, comparisons on a number of the
/// card (`mv>4`, `power=5`, `atk>=2000`, `level<=4`, `cost<3`,
/// `toughness!=2`, `loyalty>3`, `def>=5`), and terms on what the card is
/// (`c:rg` holding red and green, `c=r` red alone, `c<=rg` within red
/// and green, `c:c` colorless, `c:m` multicolored, `t:creature`,
/// `r:rare`, `kw:flying`), any of them denied with a leading `-`. A card
/// must satisfy all of it. Empty, it matches every card.
class CardQuery {
  const CardQuery(this.words, this.comparisons, [this.terms = const []]);

  /// The query [text] parsed: tokens apart, comparisons and terms told
  /// from words.
  factory CardQuery.parse(String text) {
    final words = <String>[];
    final comparisons = <CardComparison>[];
    final terms = <CardTerm>[];
    for (final token in text.trim().toLowerCase().split(RegExp(r'\s+'))) {
      if (token.isEmpty) continue;
      final number = RegExp(r'^([a-z]+)(>=|<=|!=|=|>|<)(-?\d+)$').firstMatch(token);
      final field = number == null ? null : _fields[number.group(1)!];
      if (number != null && field != null) {
        comparisons.add(CardComparison(field, number.group(2)!, int.parse(number.group(3)!)));
        continue;
      }
      final term = RegExp(r'^(-?)([a-z]+)(:|=|<=)([^\s]+)$').firstMatch(token);
      final kind = term == null ? null : _terms[term.group(2)!];
      if (term != null && kind != null) {
        terms.add(CardTerm(kind, term.group(3)!, term.group(4)!, denied: term.group(1)!.isNotEmpty));
        continue;
      }
      words.add(token);
    }
    return CardQuery(words, comparisons, terms);
  }

  final List<String> words;
  final List<CardComparison> comparisons;
  final List<CardTerm> terms;

  bool get isEmpty => words.isEmpty && comparisons.isEmpty && terms.isEmpty;

  /// The names a number goes by.
  static const _fields = {
    'mv': 'manaValue', 'cmc': 'manaValue', 'manavalue': 'manaValue',
    'power': 'power', 'pow': 'power',
    'toughness': 'toughness', 'tou': 'toughness',
    'atk': 'atk', 'def': 'def', 'level': 'level', 'lvl': 'level', 'rank': 'level', 'link': 'link',
    'loyalty': 'loyalty', 'loy': 'loyalty', 'cost': 'cost', 'counter': 'counter', 'life': 'life',
  };

  /// The names a term goes by.
  static const _terms = {
    'c': 'color', 'color': 'color',
    't': 'type', 'type': 'type',
    'r': 'rarity', 'rarity': 'rarity',
    'kw': 'keyword', 'keyword': 'keyword',
  };

  /// The field a query name stands for (`mv` → `manaValue`), null for
  /// a name unknown.
  static String? fieldOf(String name) => _fields[name];

  /// The term a query name stands for (`c` → `color`), null for a name
  /// unknown.
  static String? termOf(String name) => _terms[name];

  /// Whether [item] satisfies the query; [name] is the card's name as
  /// shown, [text] its rules text.
  bool matches(CardWithInfo item, {required String name, required String text}) {
    final haystack = '${name.toLowerCase()}\n${text.toLowerCase()}';
    if (!words.every(haystack.contains)) return false;
    for (final c in comparisons) {
      final value = numberOf(item.info, c.field);
      if (value == null || !c.holds(value)) return false;
    }
    for (final t in terms) {
      if (!t.holds(item)) return false;
    }
    return true;
  }

  /// A number of [info] by [field] (`manaValue`, `power`, `atk`…), `null`
  /// when the card has none.
  static num? numberOf(CardInfo? info, String field) => switch (info) {
        MtgCardInfo(:final manaValue, :final powerValue, :final toughnessValue, :final loyalty, :final defense) =>
          switch (field) {
            'manaValue' => manaValue,
            'power' => powerValue,
            'toughness' => toughnessValue,
            'loyalty' => int.tryParse(loyalty ?? ''),
            'def' => int.tryParse(defense ?? ''),
            _ => null,
          },
        YgoCardInfo(:final atk, :final def, :final level, :final linkRating) => switch (field) {
            'atk' => atk,
            'def' => def,
            'level' => level,
            'link' => linkRating,
            _ => null,
          },
        OpcCardInfo(:final cost, :final power, :final counter, :final life) => switch (field) {
            'cost' => cost,
            'power' => power,
            'counter' => counter,
            'life' => life,
            _ => null,
          },
        _ => null,
      };
}

/// A number of the card held against [value].
class CardComparison {
  const CardComparison(this.field, this.op, this.value);

  final String field;
  final String op;
  final int value;

  bool holds(num actual) => switch (op) {
        '>' => actual > value,
        '<' => actual < value,
        '>=' => actual >= value,
        '<=' => actual <= value,
        '!=' => actual != value,
        _ => actual == value,
      };
}

/// What the card is, held against [value]: its [kind] is `color`, `type`,
/// `rarity` or `keyword`; [op] is `:` (holds, is), `=` (exactly) or `<=`
/// (within), the last two for colors; [denied] turns the term around.
class CardTerm {
  const CardTerm(this.kind, this.op, this.value, {this.denied = false});

  final String kind;
  final String op;
  final String value;
  final bool denied;

  /// The letters of the colors, in the order the game writes them.
  static const colors = ['w', 'u', 'b', 'r', 'g'];

  /// The rarities a term names, by their short and long names.
  static const rarities = {
    'c': Rarity.common, 'common': Rarity.common,
    'u': Rarity.uncommon, 'uncommon': Rarity.uncommon,
    'r': Rarity.rare, 'rare': Rarity.rare,
    'm': Rarity.mythic, 'mythic': Rarity.mythic,
  };

  bool holds(CardWithInfo item) => denied ? !_holds(item) : _holds(item);

  bool _holds(CardWithInfo item) {
    final info = item.info;
    switch (kind) {
      case 'rarity':
        final wanted = rarities[value];
        return wanted != null && item.card.rarity == wanted;
      case 'color':
        if (info is! MtgCardInfo) return false;
        final has = {for (final c in info.colors) c.toLowerCase()};
        if (value == 'c' || value == 'colorless') return has.isEmpty;
        if (value == 'm' || value == 'multi' || value == 'multicolor') return has.length > 1;
        final wanted = {for (final c in value.split('')) if (colors.contains(c)) c};
        if (wanted.isEmpty) return false;
        return switch (op) {
          '=' => has.length == wanted.length && has.containsAll(wanted),
          '<=' => wanted.containsAll(has),
          _ => has.containsAll(wanted),
        };
      case 'type':
        if (info is! MtgCardInfo) return false;
        return info.typeLine.toLowerCase().contains(value.replaceAll('-', ' '));
      case 'keyword':
        if (info is! MtgCardInfo) return false;
        final wanted = value.replaceAll('-', ' ');
        return info.keywords.any((k) => k.toLowerCase() == wanted);
    }
    return false;
  }
}
