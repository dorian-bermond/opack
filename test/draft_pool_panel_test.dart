import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opack/features/card_info/domain/card_filter.dart';
import 'package:opack/features/card_info/domain/card_info.dart';
import 'package:opack/features/card_text/data/card_text_repository.dart';
import 'package:opack/features/catalog/domain/models.dart';
import 'package:opack/features/draft/domain/card_query.dart';
import 'package:opack/features/draft/presentation/draft_pool_panel.dart';
import 'package:opack/l10n/app_localizations.dart';
import 'package:opack/shared/images/card_image_cache.dart';
import 'package:opack/shared/widgets/card_tile.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
