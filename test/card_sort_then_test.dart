import 'package:flutter_test/flutter_test.dart';
import 'package:opack/features/card_info/domain/card_filter.dart';
import 'package:opack/features/card_info/domain/card_info.dart';
import 'package:opack/features/catalog/domain/models.dart';

CardWithInfo _monster(String id, String name, {required int level, required int atk, String text = ''}) => (
      card: CardData(id: id, names: {'en': name}, rarity: Rarity.common),
      info: YgoCardInfo(
          name: name, kind: YgoKind.monster, type: 'Effect Monster', frameType: 'effect', level: level, atk: atk, text: text),
      tags: const {},
    );

void main() {
  test('cards a sort reads alike are ordered by the sort chosen then', () {
    final a = _monster('X-1', 'Alpha', level: 4, atk: 1000);
    final b = _monster('X-2', 'Beta', level: 4, atk: 2000);
    final c = _monster('X-3', 'Gamma', level: 6, atk: 500);
    List<String> sorted(CardSort sort, {CardSort? then}) =>
        ([a, b, c]..sort((x, y) => sort.compare(x, y, 'en', then: then))).map((i) => i.card.id).toList();
    // Level alone: the two level 4 by name.
    expect(sorted(CardSort.level), ['X-3', 'X-1', 'X-2']);
    // Level, then ATK: the two level 4 by ATK, best first.
    expect(sorted(CardSort.level, then: CardSort.atk), ['X-3', 'X-2', 'X-1']);
    // The same sort twice changes nothing.
    expect(sorted(CardSort.level, then: CardSort.level), ['X-3', 'X-1', 'X-2']);
  });

  test('a search reads the rules text of a card', () {
    final zombie = _monster('X-1', 'Mezuki', level: 4, atk: 1700, text: 'Banish this card from your GY.');
    expect(cardSearchText(zombie.info), contains('Banish'));
    expect(cardSearchText(null), isEmpty);
    expect(Facet.forGame(Game.ygo), isNot(contains(Facet.set)), reason: 'the set is no filter any more');
    expect(Facet.forGame(Game.mtg), isNot(contains(Facet.set)));
  });
}
