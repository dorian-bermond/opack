import '../../card_info/domain/card_filter.dart';
import '../../card_info/domain/card_info.dart';

/// A search over cards as a drafter types it: words looked for in the
/// name and the text, and comparisons on a number of the card (`mv>4`,
/// `power=5`, `atk>=2000`, `level<=4`, `cost<3`, `toughness!=2`,
/// `loyalty>3`), all of
/// which a card must satisfy. Empty, it matches every card.
class CardQuery {
  const CardQuery(this.words, this.comparisons);

  /// The query [text] parsed: tokens apart, comparisons told from words.
  factory CardQuery.parse(String text) {
    final words = <String>[];
    final comparisons = <CardComparison>[];
    for (final token in text.trim().toLowerCase().split(RegExp(r'\s+'))) {
      if (token.isEmpty) continue;
      final match = RegExp(r'^([a-z]+)(>=|<=|!=|=|>|<)(-?\d+)$').firstMatch(token);
      if (match == null) {
        words.add(token);
        continue;
      }
      final field = _fields[match.group(1)!];
      if (field == null) {
        words.add(token);
        continue;
      }
      comparisons.add(CardComparison(field, match.group(2)!, int.parse(match.group(3)!)));
    }
    return CardQuery(words, comparisons);
  }

  final List<String> words;
  final List<CardComparison> comparisons;

  bool get isEmpty => words.isEmpty && comparisons.isEmpty;

  /// The names a field goes by.
  static const _fields = {
    'mv': 'manaValue', 'cmc': 'manaValue', 'manavalue': 'manaValue',
    'power': 'power', 'pow': 'power',
    'toughness': 'toughness', 'tou': 'toughness',
    'atk': 'atk', 'def': 'def', 'level': 'level', 'lvl': 'level', 'rank': 'level', 'link': 'link',
    'loyalty': 'loyalty', 'cost': 'cost', 'counter': 'counter', 'life': 'life',
  };

  /// The field a query name stands for (`mv` → `manaValue`), null for
  /// a name unknown.
  static String? fieldOf(String name) => _fields[name];

  /// Whether [item] satisfies the query; [name] is the card's name as
  /// shown, [text] its rules text.
  bool matches(CardWithInfo item, {required String name, required String text}) {
    final haystack = '${name.toLowerCase()}\n${text.toLowerCase()}';
    if (!words.every(haystack.contains)) return false;
    for (final c in comparisons) {
      final value = numberOf(item.info, c.field);
      if (value == null || !c.holds(value)) return false;
    }
    return true;
  }

  /// A number of [info] by [field] (`manaValue`, `power`, `atk`…), `null`
  /// when the card has none.
  static num? numberOf(CardInfo? info, String field) => switch (info) {
        MtgCardInfo(:final manaValue, :final powerValue, :final toughnessValue, :final loyalty) => switch (field) {
            'manaValue' => manaValue,
            'power' => powerValue,
            'toughness' => toughnessValue,
            'loyalty' => int.tryParse(loyalty ?? ''),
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
