import 'dart:math';

import '../../catalog/domain/models.dart';
import '../../packs/domain/pack_source.dart';

/// Boosters of a chaos game: each one comes from a source drawn at random
/// among [sources], the pools chosen to play from.
class ChaosPackSource implements PackSource {
  ChaosPackSource(this.sources, {Random? random})
      : assert(sources.isNotEmpty),
        _random = random ?? Random();

  final List<PackSource> sources;
  final Random _random;

  @override
  List<CardData> nextPack() => sources[_random.nextInt(sources.length)].nextPack();
}
