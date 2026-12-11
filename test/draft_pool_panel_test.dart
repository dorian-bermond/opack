import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opack/features/packs/presentation/sealed_pack.dart';
import 'package:opack/features/card_info/data/card_info_repository.dart';
import 'package:opack/features/card_info/domain/card_filter.dart';
import 'package:opack/features/card_info/domain/card_info.dart';
import 'package:opack/features/card_text/data/card_text_repository.dart';
import 'package:opack/features/catalog/domain/models.dart';
import 'package:opack/features/draft/domain/card_query.dart';
import 'package:opack/features/draft/domain/draft_session.dart';
import 'package:opack/features/draft/presentation/draft_pool_panel.dart';
import 'package:opack/features/draft/presentation/draft_screen.dart';
import 'package:opack/features/draft/presentation/draft_pack_view.dart';
import 'package:opack/features/pools/presentation/pool_view.dart';
import 'package:opack/features/packs/domain/pack_source.dart';
import 'package:opack/features/pools/domain/play_pool.dart';
import 'package:opack/features/pools/domain/pool.dart';
import 'package:opack/l10n/app_localizations.dart';
import 'package:opack/l10n/delegates.dart';
import 'package:opack/shared/images/card_image_cache.dart';
import 'package:opack/shared/widgets/card_tile.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_test.dart' show MemoryCardInfoStore;

/// Hands out the same pack every time.
class _FixedPacks implements PackSource {
  const _FixedPacks(this.cards);
  final List<CardData> cards;
  @override
  List<CardData> nextPack() => List.of(cards);
}

CardWithInfo _mtg(String id, {required double mv, String? power, String text = ''}) => (
      card: CardData(id: id, names: {'en': id}, rarity: Rarity.common),
      info: MtgCardInfo(
        name: id,
        manaValue: mv,
        power: power,
        layout: 'normal',
        faces: [MtgFace(name: id, text: text)],
        setCode: 'x',
        collectorNumber: '1',
      ),
      tags: const {},
    );

void main() {
  packGridTests();
  mtgPiles();
  test('a query reads words and comparisons, every one of which a card must satisfy', () {
    final bolt = _mtg('Bolt', mv: 1, text: 'Deals 3 damage.');
    final wurm = _mtg('Wurm', mv: 6, power: '5', text: 'Trample.');
    bool match(String query, CardWithInfo item) =>
        CardQuery.parse(query).matches(item, name: item.card.id, text: cardSearchText(item.info));
    expect(CardQuery.parse('').isEmpty, isTrue);
    expect(match('', bolt), isTrue);
    expect(match('damage', bolt), isTrue, reason: 'a word of the text');
    expect(match('wurm', wurm), isTrue, reason: 'a word of the name, any case');
    expect(match('damage', wurm), isFalse);
    expect(match('mv>4', wurm), isTrue);
    expect(match('mv>4', bolt), isFalse);
    expect(match('power=5', wurm), isTrue);
    expect(match('power=5', bolt), isFalse, reason: 'no power at all');
    expect(match('mv<=6 trample', wurm), isTrue, reason: 'all of them');
    expect(match('mv<=6 damage', wurm), isFalse);
    expect(match('cmc!=1', bolt), isFalse);
    expect(match('zzz>3', bolt), isFalse, reason: 'an unknown field is a word, found nowhere');
  });

  test('terms hold a card to its colors, type, rarity and keywords, Scryfall\'s way', () {
    CardWithInfo card(String id, {required List<String> colors, Rarity rarity = Rarity.common, List<String> keywords = const []}) => (
          card: CardData(id: id, names: {'en': id}, rarity: rarity),
          info: MtgCardInfo(
            name: id,
            manaValue: 2,
            colors: colors,
            supertypes: const ['Legendary'],
            types: const ['Creature'],
            subtypes: const ['Elf', 'Warrior'],
            keywords: keywords,
            layout: 'normal',
            setCode: 'x',
            collectorNumber: '1',
          ),
          tags: const {},
        );
    final gruul = card('Gruul', colors: ['R', 'G'], rarity: Rarity.rare, keywords: ['Trample', 'First strike']);
    final elf = card('Elf', colors: ['G']);
    final golem = card('Golem', colors: []);
    bool match(String query, CardWithInfo item) => CardQuery.parse(query).matches(item, name: item.card.id, text: '');
    expect(match('c:g', gruul), isTrue, reason: 'holds green');
    expect(match('c:rg', gruul), isTrue, reason: 'holds both');
    expect(match('c:rg', elf), isFalse);
    expect(match('c=g', elf), isTrue, reason: 'green alone');
    expect(match('c=g', gruul), isFalse);
    expect(match('c<=rg', elf), isTrue, reason: 'within red and green');
    expect(match('c<=rg', golem), isTrue, reason: 'colorless is within anything');
    expect(match('c:c', golem), isTrue);
    expect(match('c:m', gruul), isTrue);
    expect(match('-c:r', elf), isTrue, reason: 'denied');
    expect(match('-c:r', gruul), isFalse);
    expect(match('t:creature', elf), isTrue);
    expect(match('t:legendary', elf), isTrue);
    expect(match('t:elf', elf), isTrue, reason: 'a subtype');
    expect(match('t:instant', elf), isFalse);
    expect(match('r:rare', gruul), isTrue);
    expect(match('r:r', gruul), isTrue, reason: 'the short name');
    expect(match('r:common', gruul), isFalse);
    expect(match('kw:trample', gruul), isTrue);
    expect(match('kw:first-strike', gruul), isTrue, reason: 'a dash for the space');
    expect(match('kw:flying', gruul), isFalse);
    expect(match('kw:trample c:r r:rare', gruul), isTrue, reason: 'all together');
    expect(match('def>=5', gruul), isFalse, reason: 'DEF is no Magic number');
  });

  testWidgets('the pool panel folds and unfolds, sorts cards into piles, lights the search', (tester) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      cardImageCacheProvider.overrideWithValue(null),
    ]);
    addTearDown(container.dispose);
    const cards = [
      CardData(id: 'X-1', names: {'en': 'Alpha Wurm'}, rarity: Rarity.common),
      CardData(id: 'X-2', names: {'en': 'Beta Bolt'}, rarity: Rarity.rare),
      CardData(id: 'X-3', names: {'en': 'Gamma Wurm'}, rarity: Rarity.common),
    ];
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(
          body: Stack(children: [Positioned(left: 0, right: 0, bottom: 0, child: DraftPoolPanel(cards: cards))]),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    // Folded: the handle alone, the count on it.
    expect(find.text('Your pool: 3'), findsOneWidget);
    expect(find.byType(CardTile), findsNothing);
    // Pulled up by the handle: the piles, every card in the first.
    await tester.drag(find.byKey(const Key('draftPoolHandle')), const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(find.byType(CardTile), findsNWidgets(3));
    expect(find.byKey(const ValueKey('draftPile-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('draftPile-1')), findsNothing);

    // A card dropped in the void beside the pile starts a pile of its own.
    final voidSpot = tester.getTopRight(find.byKey(const ValueKey('draftPoolVoid-0'))) + const Offset(-100, 60);
    // Grabbed by its top strip: the card after it covers its middle.
    final drop = await tester.startGesture(tester.getTopLeft(find.byKey(const ValueKey('draftPoolCard-0'))) + const Offset(20, 10));
    await tester.pump(const Duration(milliseconds: 100));
    await drop.moveTo(voidSpot);
    await tester.pump();
    await drop.up();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('draftPile-1')), findsOneWidget);
    final pile = find.byKey(const ValueKey('draftPile-1'));
    expect(find.descendant(of: pile, matching: find.byKey(const ValueKey('draftPoolCard-0'))), findsOneWidget);
    // Another dragged into that pile.
    final card = find.byKey(const ValueKey('draftPoolCard-1'));
    final gesture = await tester.startGesture(tester.getTopLeft(card) + const Offset(20, 10));
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.moveTo(tester.getCenter(pile));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.descendant(of: pile, matching: find.byKey(const ValueKey('draftPoolCard-1'))), findsOneWidget);

    // The search lights the matching cards, dims the others.
    await tester.enterText(find.byKey(const Key('draftPoolSearch')), 'wurm');
    await tester.pumpAndSettle();
    double opacityOf(int index) => tester
        .widget<Opacity>(find.descendant(of: find.byKey(ValueKey('draftPoolCard-$index')), matching: find.byType(Opacity)))
        .opacity;
    expect(opacityOf(0), 1);
    expect(opacityOf(2), 1);
    expect(opacityOf(1), lessThan(1), reason: 'Beta Bolt does not match');

    // The advanced search builds the query: words and a condition.
    await tester.tap(find.byKey(const Key('draftPoolAdvanced')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byKey(const Key('advancedWords'))).controller!.text, 'wurm');
    await tester.enterText(find.byKey(const Key('advancedWords')), '');
    await tester.tap(find.byKey(const Key('addCondition')));
    await tester.pumpAndSettle();
    expect(find.text('Mana value'), findsOneWidget, reason: 'the field by its real name');
    await tester.tap(find.byKey(const ValueKey('conditionOp-0-mv')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('>=').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('conditionValue-0')), '4');
    await tester.tap(find.byKey(const Key('advancedApply')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byKey(const Key('draftPoolSearch'))).controller!.text, 'mv>=4');

    // A color condition built from the chips, denied: the query reads it back.
    await tester.tap(find.byKey(const Key('draftPoolAdvanced')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('addCondition')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('conditionField-1-mv')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Color').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('conditionOp-1-c')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('has not').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('color-r')));
    await tester.tap(find.byKey(const ValueKey('color-g')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('advancedApply')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byKey(const Key('draftPoolSearch'))).controller!.text, 'mv>=4 -c:rg');
    // A type, picked from the list.
    await tester.tap(find.byKey(const Key('draftPoolAdvanced')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('addCondition')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('conditionField-2-mv')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Type').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('conditionValue-2')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Creature').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('advancedApply')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byKey(const Key('draftPoolSearch'))).controller!.text, 'mv>=4 -c:rg t:creature');
    await tester.tap(find.byKey(const Key('draftPoolAdvanced')));
    await tester.pumpAndSettle();
    expect(tester.widget<FilterChip>(find.byKey(const ValueKey('color-g'))).selected, isTrue, reason: 'read back');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // A card dragged onto the trash, folded on the right: set aside, counted.
    final trashed = await tester.startGesture(tester.getTopLeft(find.byKey(const ValueKey('draftPoolCard-2'))) + const Offset(20, 10));
    await tester.pump(const Duration(milliseconds: 100));
    await trashed.moveTo(tester.getCenter(find.byKey(const Key('draftTrash'))));
    await tester.pump();
    await trashed.up();
    await tester.pumpAndSettle();
    expect(find.text('Your pool: 2'), findsOneWidget, reason: 'the trash does not count');
    expect(find.descendant(of: find.byKey(const Key('draftTrash')), matching: find.text('1')), findsOneWidget);
    await tester.tap(find.byKey(const Key('draftTrashToggle')));
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byKey(const Key('draftTrash')), matching: find.byKey(const ValueKey('draftPoolCard-2'))),
        findsOneWidget, reason: 'opened: the card shows');
    await tester.tap(find.byKey(const Key('draftTrashToggle')));
    await tester.pumpAndSettle();
    // A new row; the second pile held long enough lifts off to it.
    await tester.tap(find.byKey(const Key('draftPoolNewRow')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('draftPoolVoid-1')), findsOneWidget);
    final pileHandle = find.descendant(of: find.byKey(const ValueKey('draftPile-1')), matching: find.byIcon(Icons.drag_indicator));
    final hold = await tester.startGesture(tester.getCenter(pileHandle));
    await tester.pump(DraftPoolPanel.holdToMove + const Duration(milliseconds: 100));
    await hold.moveTo(tester.getCenter(find.byKey(const ValueKey('draftPoolVoid-1'))));
    await tester.pump();
    await hold.up();
    await tester.pumpAndSettle();
    // The piles are numbered row by row: the moved one is last now, holding its two cards.
    expect(find.descendant(of: find.byKey(const ValueKey('draftPoolVoid-1')), matching: find.byKey(const ValueKey('draftPile-1'))),
        findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('draftPile-1')), matching: find.text('2')), findsOneWidget);

    // Folded again by the button, opened again at the same height.
    await tester.tap(find.byKey(const Key('draftPoolToggle')));
    await tester.pumpAndSettle();
    expect(find.byType(CardTile), findsNothing);
    await tester.tap(find.byKey(const Key('draftPoolToggle')));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(const Key('draftPoolPanel'))).height, DraftPoolPanel.handleHeight + 320);
  });
}

Future<ProviderContainer> _mtgContainer(WidgetTester tester, Map<String, CardInfo> infos,
    {bool openBoosters = false}) async {
  SharedPreferences.setMockInitialValues({'openBoosters': openBoosters});
  final prefs = await SharedPreferences.getInstance();
  final store = MemoryCardInfoStore();
  await store.save('p', infos);
  final container = ProviderContainer(overrides: [
    sharedPreferencesProvider.overrideWithValue(prefs),
    cardInfoStoreProvider.overrideWithValue(store),
    cardInfoFetcherProvider.overrideWithValue(null),
    cardImageCacheProvider.overrideWithValue(null),
  ]);
  addTearDown(container.dispose);
  await tester.runAsync(() => container.read(poolCardInfoProvider('p').future));
  return container;
}

Widget _app(ProviderContainer container, Widget home) => UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    );

void mtgPiles() {
  testWidgets('Magic picks go each to the column of its mana value, in order', (tester) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final cards = [_mtg('Wurm', mv: 6, power: '5'), _mtg('Bolt', mv: 1), _mtg('Bear', mv: 2), _mtg('Bolt2', mv: 1)];
    final pool = Pool.empty(Game.mtg, name: 'p', id: 'p')
        .withSource(CardsSource([for (final c in cards) c.card]), cards: [for (final c in cards) c.card]);
    final container = await _mtgContainer(tester, {for (final c in cards) c.card.id: c.info!});
    final play = PlayPool.resolve(pool, sets: const {}, cubes: const {});
    await tester.pumpWidget(_app(
      container,
      Scaffold(
        body: Stack(children: [
          Positioned(
              left: 0, right: 0, bottom: 0, child: DraftPoolPanel(cards: [for (final c in cards) c.card], play: play)),
        ]),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('draftPoolToggle')));
    await tester.pumpAndSettle();
    // Ten columns from the start, mana value 0 to 9; the two one-drops
    // together in the second, the wurm in the seventh.
    expect(find.byKey(const ValueKey('draftPile-9')), findsOneWidget);
    expect(find.byKey(const ValueKey('draftPile-10')), findsNothing);
    expect(
        find.descendant(of: find.byKey(const ValueKey('draftPile-2')), matching: find.byKey(const ValueKey('draftPoolCard-2'))),
        findsOneWidget);
    final ones = find.byKey(const ValueKey('draftPile-1'));
    expect(find.descendant(of: ones, matching: find.byKey(const ValueKey('draftPoolCard-1'))), findsOneWidget);
    expect(find.descendant(of: ones, matching: find.byKey(const ValueKey('draftPoolCard-3'))), findsOneWidget);
    expect(
        find.descendant(of: find.byKey(const ValueKey('draftPile-6')), matching: find.byKey(const ValueKey('draftPoolCard-0'))),
        findsOneWidget);
  });

  testWidgets("each round's booster comes sealed, torn open before its cards are picked", (tester) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const pack = [
      CardData(id: 'X-1', names: {'en': 'Alpha'}, rarity: Rarity.common),
      CardData(id: 'X-2', names: {'en': 'Beta'}, rarity: Rarity.common),
    ];
    final container = await _mtgContainer(tester, const {}, openBoosters: true);
    await tester.pumpWidget(_app(
      container,
      DraftView(newSession: () => DraftSession(const _FixedPacks(pack), rounds: 2, seats: 2)),
    ));
    await tester.pumpAndSettle();
    Finder pick(String id) => find.byKey(ValueKey('draftPick-$id'));
    Future<void> take(String id) async {
      await tester.tap(pick(id));
      await tester.pumpAndSettle();
      await tester.tap(pick(id));
      await tester.pumpAndSettle();
    }

    // Round 1: sealed, nothing to pick until it is torn open.
    expect(find.byType(SealedPack), findsOneWidget);
    expect(pick('X-1'), findsNothing);
    await tester.tap(find.byType(SealedPack));
    await tester.pumpAndSettle();
    expect(find.byType(SealedPack), findsNothing);
    await take('X-1');
    // The pack passed on comes open.
    expect(find.byType(SealedPack), findsNothing);
    await take(tester.widgetList(pick('X-1')).isEmpty ? 'X-2' : 'X-1');
    // Round 2: a new booster, sealed again.
    expect(find.byType(SealedPack), findsOneWidget);
    expect(pick('X-1'), findsNothing);
    await tester.tap(find.byType(SealedPack));
    await tester.pumpAndSettle();
    expect(pick('X-1'), findsOneWidget);
  });

  testWidgets('Yu-Gi-Oh! picks go to the pile of their level or kind; the extra deck gets a row of its own', (tester) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    YgoCardInfo info(String name, String type, String frame, {int level = 4}) => YgoCardInfo.fromYgoprodeck({
          'id': 1,
          'name': name,
          'type': type,
          'frameType': frame,
          'desc': '.',
          if (frame == 'spell' || frame == 'trap')
            'race': 'Normal'
          else ...{'race': 'Zombie', 'attribute': 'EARTH', 'level': level, 'atk': 1, 'def': 1},
        });
    const cards = [
      CardData(id: 'Y-1', names: {'en': 'Mezuki'}, rarity: Rarity.common),
      CardData(id: 'Y-2', names: {'en': 'Pot'}, rarity: Rarity.common),
      CardData(id: 'Y-3', names: {'en': 'Hole'}, rarity: Rarity.common),
      CardData(id: 'Y-4', names: {'en': 'Gozuki'}, rarity: Rarity.common),
      CardData(id: 'Y-5', names: {'en': 'Big'}, rarity: Rarity.common),
      CardData(id: 'Y-6', names: {'en': 'Fused'}, rarity: Rarity.common),
    ];
    final pool = Pool.empty(Game.ygo, name: 'p', id: 'p').withSource(const CardsSource(cards), cards: cards);
    final container = await _mtgContainer(tester, {
      'Y-1': info('Mezuki', 'Effect Monster', 'effect'),
      'Y-2': info('Pot', 'Spell Card', 'spell'),
      'Y-3': info('Hole', 'Trap Card', 'trap'),
      'Y-4': info('Gozuki', 'Effect Monster', 'effect'),
      'Y-5': info('Big', 'Effect Monster', 'effect', level: 7),
      'Y-6': info('Fused', 'Fusion Monster', 'fusion', level: 6),
    });
    final play = PlayPool.resolve(pool, sets: const {}, cubes: const {});
    // The layout handed in: the piles outlast the zone.
    final layout = DraftPoolLayout();
    await tester.pumpWidget(_app(
      container,
      Scaffold(body: DraftPoolPanel(cards: cards, play: play, layout: layout, fill: true)),
    ));
    await tester.pumpAndSettle();
    Finder inPile(int pile, int card) =>
        find.descendant(of: find.byKey(ValueKey('draftPile-$pile')), matching: find.byKey(ValueKey('draftPoolCard-$card')));
    expect(inPile(0, 0), findsOneWidget, reason: 'a level 4 monster');
    expect(inPile(0, 3), findsOneWidget);
    expect(inPile(2, 4), findsOneWidget, reason: 'a level 7 monster');
    expect(inPile(3, 1), findsOneWidget, reason: 'a spell');
    expect(inPile(4, 2), findsOneWidget, reason: 'a trap');
    expect(find.text('Lv 1-4'), findsOneWidget);
    // The fusion monster: a row of its own, a Fusion pile in it.
    expect(layout.rows.length, 2);
    expect(inPile(5, 5), findsOneWidget);
    expect(find.text('Fusion'), findsOneWidget);
    expect(layout.rows.first.map((p) => p.cards.length), [2, 0, 1, 1, 1]);
    // A pile held and dropped on another goes right before it.
    final grip = find.descendant(of: find.byKey(const ValueKey('draftPile-3')), matching: find.byIcon(Icons.drag_indicator));
    final hold = await tester.startGesture(tester.getCenter(grip));
    await tester.pump(DraftPoolPanel.holdToMove + const Duration(milliseconds: 100));
    await hold.moveTo(tester.getCenter(find.byKey(const ValueKey('draftPile-0'))));
    await tester.pump();
    await hold.up();
    await tester.pumpAndSettle();
    expect(layout.rows.first.map((p) => p.label), ['Spell', 'Lv 1-4', 'Lv 5-6', 'Lv 7+', 'Trap']);
    // The divider between the rows dragged gives the first row more.
    final before = tester.getSize(find.byKey(const ValueKey('draftPoolVoid-0'))).height;
    await tester.drag(find.byKey(const ValueKey('draftRowDivider-1')), const Offset(0, 80));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(const ValueKey('draftPoolVoid-0'))).height, greaterThan(before + 60));
    expect(layout.weights.first, greaterThan(layout.weights.last));
    // The same layout in a new zone: the piles as they were.
    await tester.pumpWidget(_app(container, const SizedBox()));
    await tester.pumpWidget(_app(
      container,
      Scaffold(body: DraftPoolPanel(cards: cards, play: play, layout: layout, fill: true)),
    ));
    await tester.pumpAndSettle();
    expect(inPile(4, 2), findsOneWidget, reason: 'kept, the piles as reordered');
  });

  testWidgets('a click sets a card of the pack apart, a second click picks it, a right-click shows it', (tester) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const pack = [
      CardData(id: 'X-1', names: {'en': 'Alpha'}, rarity: Rarity.common),
      CardData(id: 'X-2', names: {'en': 'Beta'}, rarity: Rarity.common),
      CardData(id: 'X-3', names: {'en': 'Gamma'}, rarity: Rarity.common),
    ];
    final container = await _mtgContainer(tester, const {});
    await tester.pumpWidget(_app(
      container,
      DraftView(newSession: () => DraftSession(const _FixedPacks(pack), rounds: 1, seats: 2)),
    ));
    await tester.pumpAndSettle();
    Finder pick(String id) => find.byKey(ValueKey('draftPick-$id'));
    BoxBorder? borderOf(String id) => (tester.widget<Container>(pick(id)).decoration! as BoxDecoration).border;
    expect(find.text('Your pool: 0'), findsOneWidget);
    // Clicked: set apart, not yet picked.
    await tester.tap(pick('X-2'));
    await tester.pumpAndSettle();
    expect(borderOf('X-2'), isNotNull);
    expect(borderOf('X-1'), isNull);
    expect(find.text('Your pool: 0'), findsOneWidget);
    // Clicked elsewhere: the choice moves.
    await tester.tap(pick('X-3'));
    await tester.pumpAndSettle();
    expect(borderOf('X-2'), isNull);
    expect(borderOf('X-3'), isNotNull);
    // Dragged before the first card: the pack reordered, for this seat alone.
    final reorder = await tester.startGesture(tester.getCenter(pick('X-3')));
    await tester.pump(const Duration(milliseconds: 100));
    await reorder.moveTo(tester.getCenter(pick('X-1')));
    await tester.pump();
    await reorder.up();
    await tester.pumpAndSettle();
    List<String> shown() => [
          for (final w in tester.widgetList<Container>(find.byWidgetPredicate(
              (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('draftPick-'))))
            (w.key! as ValueKey<String>).value,
        ];
    expect(shown(), ['draftPick-X-3', 'draftPick-X-1', 'draftPick-X-2']);
    expect(borderOf('X-3'), isNotNull, reason: 'still set apart');
    // A right-click opens the details, picks nothing.
    await tester.tap(pick('X-1'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Your pool: 0'), findsOneWidget);
    await tester.tapAt(const Offset(500, 20));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(borderOf('X-3'), isNotNull, reason: 'still set apart');
    // A second click on the chosen card picks it: the card flies to the
    // pool zone, gone once landed.
    await tester.tap(pick('X-3'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('draftFlight')), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('draftFlight')), findsNothing);
    expect(find.text('Your pool: 1'), findsOneWidget);
    // The next pack: what the other seat left of its own, two cards,
    // nothing set apart.
    final picks = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('draftPick-'));
    expect(picks, findsNWidgets(2));
    for (final w in tester.widgetList<Container>(picks)) {
      expect((w.decoration! as BoxDecoration).border, isNull);
    }
  });
}

void packGridTests() {
  test('the pack fits the room: never wider than the slider allows, never taller than the room', () {
    const grid = DraftPackGrid(aspect: 63 / 88, itemCount: 2, itemBuilder: _noTile);
    // Two cards in a wide, tall room: capped by the slider's top, laid
    // out from that width.
    expect(grid.fit(1200, 900, 8), (0, GalleryCardWidthSetting.max));
    // A low room: no taller than it, laid out from that width.
    final (columns, width) = grid.fit(1200, 300, 8);
    expect(columns, 0);
    expect(width, closeTo(300 * 63 / 88, 0.01));
    // Fifteen cards in a tiny room: small enough to all show, never taller than it.
    final (many, small) = const DraftPackGrid(aspect: 63 / 88, itemCount: 15, itemBuilder: _noTile).fit(200, 100, 8);
    expect(many, greaterThan(0));
    expect(small, lessThanOrEqualTo(100 * 63 / 88));
    // Nothing fits (a wide gap in no room): as tall as the room, as many a row as fit.
    expect(const DraftPackGrid(aspect: 63 / 88, itemCount: 15, itemBuilder: _noTile).fit(50, 10, 24).$1, 0);
  });
}

Widget _noTile(BuildContext context, int index) => const SizedBox();
