import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:opack/features/catalog/domain/models.dart';
import 'package:opack/features/packs/domain/pack_generator.dart';

void main() {
  test('a sheet weighing past 2^32 still draws, each card by its share', () {
    const a = CardData(id: 'A', names: {'en': 'A'}, rarity: Rarity.common);
    const b = CardData(id: 'B', names: {'en': 'B'}, rarity: Rarity.common);
    // Weights as MTGJSON hands them for some sets: billions apiece.
    final sheet = BoosterSheet(cards: const [a, b], weights: const [3000000000, 1000000000]);
    final random = Random(1);
    var first = 0;
    for (var i = 0; i < 4000; i++) {
      if (weightedIndex(sheet, random, (_) => true) == 0) first++;
    }
    expect(first, closeTo(3000, 150), reason: 'three times out of four');
    expect(weightedIndex(sheet, random, (i) => i == 1), 1);
    expect(weightedIndex(sheet, random, (_) => false), isNull);
  });
}
