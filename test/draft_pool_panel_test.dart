import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opack/features/card_info/data/card_info_repository.dart';
import 'package:opack/features/card_info/domain/card_filter.dart';
import 'package:opack/features/card_info/domain/card_info.dart';
import 'package:opack/features/card_text/data/card_text_repository.dart';
import 'package:opack/features/catalog/domain/models.dart';
import 'package:opack/features/draft/domain/card_query.dart';
import 'package:opack/features/draft/domain/draft_session.dart';
import 'package:opack/features/draft/presentation/draft_pool_panel.dart';
import 'package:opack/features/draft/presentation/draft_screen.dart';
import 'package:opack/features/packs/domain/pack_source.dart';
import 'package:opack/features/pools/domain/play_pool.dart';
import 'package:opack/features/pools/domain/pool.dart';
import 'package:opack/l10n/app_localizations.dart';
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
        localizationsDelegates: AppLocalizations.localizationsDelegates,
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
    await tester.drag(find.byKey(const Key('draftPoolHandle')), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.byType(CardTile), findsNWidgets(3));
    expect(find.byKey(const ValueKey('draftPile-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('draftPile-1')), findsNothing);

    // A new pile, a card dragged into it.
    await tester.tap(find.byKey(const Key('draftPoolNewPile')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('draftPile-1')), findsOneWidget);
    final card = find.byKey(const ValueKey('draftPoolCard-1'));
    final pile = find.byKey(const ValueKey('draftPile-1'));
    // Grabbed by its top strip: the card after it covers its middle.
    final gesture = await tester.startGesture(tester.getTopLeft(card) + const Offset(20, 10));
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.moveTo(tester.getCenter(pile));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.descendant(of: pile, matching: find.byKey(const ValueKey('draftPoolCard-1'))), findsOneWidget);

    // A card dropped in the void beside the piles starts a pile of its own.
    final voidSpot = tester.getTopRight(find.byKey(const Key('draftPoolVoid'))) + const Offset(-40, 60);
    final drop = await tester.startGesture(tester.getTopLeft(find.byKey(const ValueKey('draftPoolCard-0'))) + const Offset(20, 10));
    await tester.pump(const Duration(milliseconds: 100));
    await drop.moveTo(voidSpot);
    await tester.pump();
    await drop.up();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('draftPile-2')), findsOneWidget);
    expect(
        find.descendant(of: find.byKey(const ValueKey('draftPile-2')), matching: find.byKey(const ValueKey('draftPoolCard-0'))),
        findsOneWidget);

    // The search lights the matching cards, dims the others.
    await tester.enterText(find.byKey(const Key('draftPoolSearch')), 'wurm');
    await tester.pumpAndSettle();
    double opacityOf(int index) => tester
        .widget<Opacity>(find.descendant(of: find.byKey(ValueKey('draftPoolCard-$index')), matching: find.byType(Opacity)))
        .opacity;
    expect(opacityOf(0), 1);
    expect(opacityOf(2), 1);
    expect(opacityOf(1), lessThan(1), reason: 'Beta Bolt does not match');

    // Folded again on a tap of the handle.
    await tester.tap(find.byKey(const Key('draftPoolHandle')));
    await tester.pumpAndSettle();
    expect(find.byType(CardTile), findsNothing);
  });
}

Future<ProviderContainer> _mtgContainer(WidgetTester tester, Map<String, CardInfo> infos) async {
  SharedPreferences.setMockInitialValues({});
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
        localizationsDelegates: AppLocalizations.localizationsDelegates,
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
    await tester.tap(find.byKey(const Key('draftPoolHandle')));
    await tester.pumpAndSettle();
    // Columns 1, 2, 6 in that order, the two one-drops together.
    expect(tester.widget<Text>(find.byKey(const ValueKey('draftPileMv-0'))).data, '1');
    expect(tester.widget<Text>(find.byKey(const ValueKey('draftPileMv-1'))).data, '2');
    expect(tester.widget<Text>(find.byKey(const ValueKey('draftPileMv-2'))).data, '6');
    expect(find.byKey(const ValueKey('draftPile-3')), findsNothing);
    final ones = find.byKey(const ValueKey('draftPile-0'));
    expect(find.descendant(of: ones, matching: find.byKey(const ValueKey('draftPoolCard-1'))), findsOneWidget);
    expect(find.descendant(of: ones, matching: find.byKey(const ValueKey('draftPoolCard-3'))), findsOneWidget);
    expect(
        find.descendant(of: find.byKey(const ValueKey('draftPile-2')), matching: find.byKey(const ValueKey('draftPoolCard-0'))),
        findsOneWidget);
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
    expect(find.text('Your pool: 0'), findsNWidgets(2), reason: 'the app bar and the handle');
    // Clicked: set apart, not yet picked.
    await tester.tap(pick('X-2'));
    await tester.pumpAndSettle();
    expect(borderOf('X-2'), isNotNull);
    expect(borderOf('X-1'), isNull);
    expect(find.text('Your pool: 0'), findsNWidgets(2));
    // Clicked elsewhere: the choice moves.
    await tester.tap(pick('X-3'));
    await tester.pumpAndSettle();
    expect(borderOf('X-2'), isNull);
    expect(borderOf('X-3'), isNotNull);
    // A right-click opens the details, picks nothing.
    await tester.tap(pick('X-1'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Your pool: 0'), findsNWidgets(2));
    await tester.tapAt(const Offset(500, 20));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(borderOf('X-3'), isNotNull, reason: 'still set apart');
    // A second click on the chosen card picks it.
    await tester.tap(pick('X-3'));
    await tester.pumpAndSettle();
    expect(find.text('Your pool: 1'), findsNWidgets(2), reason: 'the app bar and the handle');
    expect(pick('X-3'), findsNothing);
    expect(borderOf('X-1'), isNull, reason: 'nothing set apart in the next pack');
  });
}
