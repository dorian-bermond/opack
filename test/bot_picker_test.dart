import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:opack/features/card_info/domain/card_info.dart';
import 'package:opack/features/catalog/domain/models.dart';
import 'package:opack/features/multiplayer/domain/bot_picker.dart';

CardData _card(String id, {Rarity rarity = Rarity.common, double? score}) =>
    CardData(id: id, names: {'en': id}, rarity: rarity, score: score);

MtgCardInfo _info(List<String> colors, {String? oracle}) => MtgCardInfo(
      name: 'x',
      manaValue: 1,
      colors: colors,
      layout: 'normal',
      setCode: 'x',
      collectorNumber: '1',
      oracleId: oracle,
    );

void main() {
  test('a leaning lifts the favored colors and forced cards, lowers the other colors', () {
    const bias = BotBias(colors: {'R'}, cards: {'forced'}, strength: 0.5);
    expect(bias.factor(_card('a'), _info(['R'])), 1.5);
    expect(bias.factor(_card('a'), _info(['U'])), 0.5);
    expect(bias.factor(_card('a'), _info(['R', 'U'])), 1, reason: 'partly on color: as it is');
    expect(bias.factor(_card('a'), _info([])), 1, reason: 'colorless: as it is');
    expect(bias.factor(_card('a'), null), 1, reason: 'no details: as it is');
    expect(bias.factor(_card('forced'), _info(['U'])), 3 * 0.5, reason: 'forced, yet off color');
    expect(const BotBias().isEmpty, isTrue);
    // A tag favored lifts the cards carrying it, whatever the game.
    const tagged = BotBias(tags: {'rarity:rare'}, strength: 1);
    expect(tagged.factor(_card('a'), null, cardTags: ['rarity:rare', 'mine']), 2);
    expect(tagged.factor(_card('a'), null, cardTags: ['rarity:common']), 1);
    expect(tagged.isEmpty, isFalse);
  });

  test('the built-in bot takes the best by score or rarity, the worst to burn, the leaning on top', () async {
    final picker = HeuristicPicker(random: Random(1), infoOf: (c) => c.id == 'blue' ? _info(['U']) : _info(['R']));
    final pack = [_card('c', rarity: Rarity.common), _card('r', rarity: Rarity.rare), _card('blue', rarity: Rarity.mythic)];
    final plain = await picker.pickMany([(pack: pack, pool: const [], count: 1, best: true, bias: const BotBias())]);
    expect(plain.single.single.id, 'blue', reason: 'the mythic');
    final red = await picker.pickMany([(pack: pack, pool: const [], count: 1, best: true, bias: const BotBias(colors: {'R'}, strength: 1))]);
    expect(red.single.single.id, 'r', reason: 'blue cut down to nothing, the red rare over the red common');
    final burn = await picker.pickMany([(pack: pack, pool: const [], count: 2, best: false, bias: const BotBias())]);
    expect(burn.single.map((c) => c.id), ['c', 'r']);
  });

  test('CubeCobra\'s bot is asked by oracle id, in one call for every seat; unknown cards fall back', () async {
    final oracles = {'a': 'oa', 'b': 'ob', 'c': 'oc'};
    final asked = <Map<String, dynamic>>[];
    final client = MockClient((request) async {
      expect(request.url.path, '/api/draftbots/batchpredict/');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      asked.add(body);
      final inputs = body['inputs'] as List;
      return http.Response(
        jsonEncode({
          'prediction': [
            for (final input in inputs)
              [
                // The last card of each pack rated best.
                for (final (i, o) in (input['pack'] as List).indexed) {'oracle': o, 'rating': (i + 1) / 10},
              ],
          ],
        }),
        200,
      );
    });
    final picker = CubeCobraPicker(
      client: client,
      oracleOf: (c) => oracles[c.id],
      fallback: HeuristicPicker(random: Random(1)),
      random: Random(1),
    );
    final known = [_card('a'), _card('b'), _card('c')];
    final unknown = [_card('a'), _card('zzz', rarity: Rarity.rare)];
    final picks = await picker.pickMany([
      (pack: known, pool: [_card('b')], count: 1, best: true, bias: const BotBias()),
      (pack: unknown, pool: const [], count: 1, best: true, bias: const BotBias()),
      (pack: known, pool: const [], count: 1, best: false, bias: const BotBias()),
    ]);
    expect(picks[0].single.id, 'c', reason: 'rated best');
    expect(picks[1].single.id, 'zzz', reason: 'a card the service does not know: the built-in bot, by rarity');
    expect(picks[2].single.id, 'a', reason: 'burning the worst');
    expect(asked, hasLength(1), reason: 'one call for the seats it can judge');
    expect((asked.single['inputs'] as List).length, 2);
    expect(((asked.single['inputs'] as List).first as Map)['picks'], ['ob']);
    // A leaning still weighs on what the service said.
    final forced = await picker.pickMany([
      (pack: known, pool: const [], count: 1, best: true, bias: const BotBias(cards: {'a'}, strength: 1)),
    ]);
    expect(forced.single.single.id, 'a');
  });

  test('the service failing, the built-in bot picks instead', () async {
    final picker = CubeCobraPicker(
      client: MockClient((_) async => http.Response('down', 503)),
      oracleOf: (c) => 'o-${c.id}',
      fallback: HeuristicPicker(random: Random(1)),
    );
    final picks = await picker.pickMany([
      (pack: [_card('c'), _card('r', rarity: Rarity.rare)], pool: const [], count: 1, best: true, bias: const BotBias()),
    ]);
    expect(picks.single.single.id, 'r');
  });
}
