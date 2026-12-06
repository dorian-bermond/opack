import 'package:flutter_test/flutter_test.dart';
import 'package:opack/features/catalog/domain/models.dart';
import 'package:opack/features/packs/domain/asfan.dart';
import 'package:opack/features/pools/domain/play_pool.dart';
import 'package:opack/features/pools/domain/pool.dart';

void main() {
  test("a booster's asfans: each slot's cards by their share of it, adding up to the pack", () {
    final commons = [for (var i = 0; i < 4; i++) CardData(id: 'C$i', names: {'en': 'Common $i'}, rarity: Rarity.common)];
    final rares = [for (var i = 0; i < 2; i++) CardData(id: 'R$i', names: {'en': 'Rare $i'}, rarity: Rarity.rare)];
    final cards = [...commons, ...rares];
    var pool = Pool.empty(Game.mtg, name: 'Pool').withSource(CardsSource(cards), cards: cards);
    pool = pool.copyWith(slots: const [
      PackSlot(3, [SlotOption('rarity:common')]),
      PackSlot(1, [SlotOption('rarity:rare')]),
    ]);
    final play = PlayPool.resolve(pool, sets: const {}, cubes: const {});
    final asfans = packAsfans(play.defaultBooster!.formula!);
    // Three commons among four, one rare among two.
    expect(asfans['C0'], closeTo(0.75, 1e-9));
    expect(asfans['R1'], closeTo(0.5, 1e-9));
    expect(asfans.values.fold(0.0, (a, b) => a + b), closeTo(4, 1e-9));
    // Three boosters opened: three times as many.
    expect(sumAsfans([asfans, asfans, asfans])['R0'], closeTo(1.5, 1e-9));
  });
}
