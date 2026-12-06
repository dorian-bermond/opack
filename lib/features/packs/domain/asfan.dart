import '../../catalog/domain/models.dart';

/// How many copies of each card (by id) one booster of [formula] is
/// expected to hold, its "as-fan": over every pack layout by its odds,
/// each slot's cards by their weight on the slot's sheet. Running out of
/// copies is not counted (in a cube dealt whole, every card shows once).
Map<String, double> packAsfans(BoosterFormula formula) {
  final asfans = <String, double>{};
  if (formula.totalWeight <= 0) return asfans;
  for (final variant in formula.variants) {
    final odds = variant.weight / formula.totalWeight;
    for (final MapEntry(key: name, value: count) in variant.contents.entries) {
      final sheet = formula.sheets[name];
      if (sheet == null || count <= 0) continue;
      final weight = sheet.weights.fold(0, (sum, w) => sum + (w > 0 ? w : 0));
      if (weight <= 0) continue;
      for (var i = 0; i < sheet.cards.length; i++) {
        if (sheet.weights[i] <= 0) continue;
        final share = odds * count * sheet.weights[i] / weight;
        asfans.update(sheet.cards[i].id, (a) => a + share, ifAbsent: () => share);
      }
    }
  }
  return asfans;
}

/// [packs] added card by card: what a player opening them all expects.
Map<String, double> sumAsfans(Iterable<Map<String, double>> packs) {
  final total = <String, double>{};
  for (final pack in packs) {
    for (final MapEntry(:key, :value) in pack.entries) {
      total.update(key, (a) => a + value, ifAbsent: () => value);
    }
  }
  return total;
}
