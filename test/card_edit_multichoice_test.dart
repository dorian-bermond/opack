import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:opack/features/card_info/data/card_info_repository.dart';
import 'package:opack/features/card_info/domain/card_info.dart';
import 'package:opack/features/card_text/data/card_text_repository.dart';
import 'package:opack/features/card_text/domain/card_text.dart';
import 'package:opack/features/catalog/domain/models.dart';
import 'package:opack/features/pools/domain/play_pool.dart';
import 'package:opack/features/pools/data/pool_repository.dart';
import 'package:opack/features/pools/domain/pool.dart';
import 'package:opack/features/pools/presentation/card_edit_sheet.dart';
import 'package:opack/features/pools/presentation/card_field_icons.dart';
import 'package:opack/l10n/app_localizations.dart';
import 'package:opack/shared/images/artwork_picker.dart' show LanguageFlag;
import 'package:opack/shared/images/card_image_cache.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_test.dart' show MemoryCardInfoStore, MemoryPoolStore;

void main() {
  testWidgets('a card with details opens in the editor, its subtypes picked by word', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    const card = CardData(id: 'X-1', names: {'en': 'Mezuki'}, rarity: Rarity.common, passcode: '92826944');
    final pool = Pool.empty(Game.ygo, name: 'p', id: 'p').withSource(const CardsSource([card]), cards: [card]);
    final info = YgoCardInfo.fromYgoprodeck(const {
      'id': 92826944,
      'name': 'Mezuki',
      'type': 'Effect Monster',
      'frameType': 'effect',
      'race': 'Zombie',
      'attribute': 'EARTH',
      'level': 4,
      'atk': 1700,
      'def': 800,
      'desc': 'Text.',
    });
    final store = MemoryCardInfoStore();
    await store.save('p', {'X-1': info});
    final container = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      cardInfoStoreProvider.overrideWithValue(store),
      cardInfoFetcherProvider.overrideWithValue(null),
      cardImageCacheProvider.overrideWithValue(null),
    ]);
    addTearDown(container.dispose);
    // The sheet reads the details already loaded.
    await tester.runAsync(() => container.read(poolCardInfoProvider('p').future));

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: CardEditSheet(play: PlayPool.resolve(pool, sets: const {}, cubes: const {}), card: card),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // The card is drawn beside its fields, as they make it.
    expect(find.byKey(const Key('editDrawnCard')), findsOneWidget);
    // It takes the height there is, the fields keeping their width.
    final drawnSize = tester.getSize(find.byKey(const Key('editDrawnCard')));
    expect(drawnSize.width, closeTo(1200 - 16 - 480, 1), reason: 'the fields keep 480 px');
    expect(drawnSize.height, greaterThan(1000));
    expect(find.descendant(of: find.byKey(const Key('editDrawnCard')), matching: find.text('1700')), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('field-atk')), '2400');
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byKey(const Key('editDrawnCard')), matching: find.text('2400')), findsOneWidget);

    // The fields come in the order the card shows them.
    double top(String key) => tester.getTopLeft(find.byKey(ValueKey('field-$key'))).dy;
    // One name is edited, the data language's, first of the fields.
    expect(find.byKey(const ValueKey('field-card.name.en')), findsOneWidget);
    expect(find.byKey(const ValueKey('field-card.name.fr')), findsNothing, reason: 'the other languages stay');
    expect(find.text('Name'), findsOneWidget);
    expect(top('card.name.en'), lessThan(top('supertype')));
    // The drawn card shows the name typed, and a click on it sends the focus there.
    await tester.tap(find.byKey(const ValueKey('ygoPart-name')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byKey(const ValueKey('field-card.name.en'))).focusNode!.hasFocus, isTrue);
    await tester.enterText(find.byKey(const ValueKey('field-card.name.en')), 'Horse Zombie');
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byKey(const Key('editDrawnCard')), matching: find.text('Horse Zombie')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('custom-card.name.en')), findsOneWidget);
    tester.binding.focusManager.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    // The supertype comes first: the kind, one of the game's four.
    expect(find.text('Supertype'), findsOneWidget);
    expect(tester.widget<TextField>(find.byKey(const ValueKey('field-supertype'))).controller!.text, 'Monster');
    expect(top('supertype'), lessThan(top('attribute')));
    expect(top('attribute'), lessThan(top('level')));
    expect(top('level'), lessThan(top(ygoSubtypesKey)));
    expect(top(ygoSubtypesKey), lessThan(top('text')));
    expect(top('text'), lessThan(top('atk')));
    // ATK and DEF share a line, ATK first.
    expect(top('atk'), top('def'));
    expect(tester.getTopLeft(find.byKey(const ValueKey('field-atk'))).dx,
        lessThan(tester.getTopLeft(find.byKey(const ValueKey('field-def'))).dx));
    // The rarities and "has effect" are not edited here.
    for (final key in ['card.rarity', 'card.printedRarity', 'hasEffect']) {
      expect(find.byKey(ValueKey('field-$key')), findsNothing, reason: key);
    }

    // The drawn card is edited by clicking it: the attribute opens its
    // list, the whole of it with a search box over it, like the other
    // choices...
    await tester.tap(find.byKey(const ValueKey('ygoPart-attribute')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('choicePicker-attribute')), findsOneWidget);
    expect(find.byKey(const ValueKey('choice-attribute-WIND')), findsOneWidget, reason: 'every attribute listed');
    expect(tester.widget<ListTile>(find.byKey(const ValueKey('choice-attribute-EARTH'))).selected, isTrue);
    await tester.enterText(find.byKey(const Key('choiceSearch')), 'FI');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('choice-attribute-WIND')), findsNothing, reason: 'narrowed as one types');
    await tester.tap(find.byKey(const ValueKey('choice-attribute-FIRE')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('choicePicker-attribute')), findsNothing);
    expect(tester.widget<TextField>(find.byKey(const ValueKey('field-attribute'))).controller!.text, 'FIRE');
    tester.binding.focusManager.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    // ...the level in a dialog...
    await tester.tap(find.byKey(const ValueKey('ygoPart-level')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('level-7')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byKey(const ValueKey('field-level'))).controller!.text, '7');
    expect(find.byKey(const ValueKey('ygoStar-6')), findsOneWidget, reason: 'seven stars drawn');
    // ...and the other parts send the focus to their field.
    await tester.tap(find.byKey(const ValueKey('ygoPart-text')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byKey(const ValueKey('field-text'))).focusNode!.hasFocus, isTrue);
    await tester.tap(find.byKey(const ValueKey('ygoPart-def')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byKey(const ValueKey('field-def'))).focusNode!.hasFocus, isTrue);
    tester.binding.focusManager.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    // The tribe is a field of its own, above the subtypes: a monster has one.
    final tribe = find.byKey(const ValueKey('field-race'));
    String? tribeNow() => tester.widget<TextField>(tribe).controller!.text;
    expect(find.text('Tribe'), findsOneWidget);
    expect(tribeNow(), 'Zombie');
    // The set code sits above the tribe, one line labelled once, its set
    // and number typed as set-code; the set name is not edited.
    expect(top('level'), lessThan(top('set')));
    expect(top('set'), top('code'), reason: 'on one line');
    expect(tester.getTopLeft(find.byKey(const ValueKey('field-set'))).dx,
        lessThan(tester.getTopLeft(find.byKey(const ValueKey('field-code'))).dx));
    expect(top('code'), lessThan(top('race')));
    expect(find.text('Set code'), findsOneWidget);
    expect(find.text('Set'), findsNothing);
    expect(find.byKey(const ValueKey('field-setName')), findsNothing);
    // What does not apply is not shown: no link rating, markers nor scale
    // on an effect monster; once a Link, its rating instead of a level.
    for (final key in ['linkRating', 'linkMarkers', 'scale']) {
      expect(find.byKey(ValueKey('field-$key')), findsNothing, reason: key);
    }
    expect(find.byKey(const ValueKey('field-level')), findsOneWidget);
    expect(find.byKey(const ValueKey('field-setCode')), findsNothing, reason: 'edited as its two parts');
    // A click on either part of the drawn print code sends the focus there,
    // and what is typed is printed.
    await tester.tap(find.byKey(const ValueKey('ygoPart-set')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byKey(const ValueKey('field-set'))).focusNode!.hasFocus, isTrue);
    await tester.enterText(find.byKey(const ValueKey('field-set')), 'SR08');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('ygoPart-code')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byKey(const ValueKey('field-code'))).focusNode!.hasFocus, isTrue);
    await tester.enterText(find.byKey(const ValueKey('field-code')), 'EN015');
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byKey(const Key('editDrawnCard')), matching: find.text('SR08')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('editDrawnCard')), matching: find.text('EN015')), findsOneWidget);
    tester.binding.focusManager.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    expect(top('race'), lessThan(top(ygoSubtypesKey)));

    // The subtypes hold the rest, in printed order (Tuner before Effect).
    List<String> chips() => [
          for (final chip in tester.widgetList<InputChip>(find.byType(InputChip))) (chip.label as Text).data!,
        ];
    final subtypes = find.byKey(const ValueKey('field-$ygoSubtypesKey'));
    Future<void> pick(String typed, String option) async {
      await tester.ensureVisible(subtypes);
      await tester.enterText(subtypes, typed);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, option));
      await tester.pumpAndSettle();
    }

    expect(chips(), ['Effect']);
    await pick('Tun', 'Tuner');
    await pick('Synch', 'Synchro');
    expect(chips(), ['Synchro', 'Tuner', 'Effect'], reason: 'the frame, then Tuner, then Effect');
    // No tribe is offered among the subtypes.
    await tester.enterText(subtypes, 'Drag');
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Dragon'), findsNothing);
    await tester.enterText(subtypes, '');
    await tester.pumpAndSettle();
    // The type line they make with the tribe reads just under them.
    expect(tester.widget<Text>(find.byKey(const Key('typeLine'))).data, 'Zombie / Synchro / Tuner / Effect');
    final line = tester.getTopLeft(find.byKey(const Key('typeLine'))).dy;
    expect(line, greaterThan(tester.getTopLeft(subtypes).dy));
    expect(line, lessThan(tester.getTopLeft(find.byKey(const ValueKey('field-text'))).dy));

    // The tribe is changed in its field: a click lists every tribe of the
    // game, a search box narrowing them...
    await tester.ensureVisible(tribe);
    await tester.tap(tribe);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('choiceSearch')), 'winged');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('choice-race-Winged Beast')), findsOneWidget,
        reason: 'every tribe, also one no card of the pool has');
    await tester.enterText(find.byKey(const Key('choiceSearch')), 'Drag');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('choice-race-Dragon')));
    await tester.pumpAndSettle();
    expect(tribeNow(), 'Dragon');
    expect(chips(), ['Synchro', 'Tuner', 'Effect'], reason: 'the subtypes stay');
    expect(tester.widget<Text>(find.byKey(const Key('typeLine'))).data, 'Dragon / Synchro / Tuner / Effect');
    expect(find.descendant(of: find.byKey(const Key('editDrawnCard')), matching: find.textContaining('Dragon')),
        findsOneWidget, reason: 'the drawn type line follows');
    // ...or by a click on the drawn card's type line, which opens that list.
    tester.binding.focusManager.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('ygoPart-type')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('choicePicker-race')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('choice-race-Zombie')));
    await tester.pumpAndSettle();
    expect(tribeNow(), 'Zombie');
    tester.binding.focusManager.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    Future<void> remove(String word) async {
      tester.widget<InputChip>(find.byKey(ValueKey('pick-$ygoSubtypesKey-$word'))).onDeleted!();
      await tester.pumpAndSettle();
    }

    await remove('Synchro');
    await remove('Tuner');
    expect(chips(), ['Effect']);
    // A word taken out can be put back at once, as often as wanted.
    await pick('Tun', 'Tuner');
    expect(chips(), ['Tuner', 'Effect']);
    await remove('Tuner');
    await pick('Tun', 'Tuner');
    await remove('Tuner');
    await remove('Effect');
    await pick('Eff', 'Effect');
    expect(chips(), ['Effect']);
    // Without typing either: the open list offers the word again once removed.
    await tester.tap(subtypes);
    await tester.pumpAndSettle();
    // (Fusion is near the head of the list, in view without scrolling.)
    await tester.tap(find.widgetWithText(ListTile, 'Fusion'));
    await tester.pumpAndSettle();
    expect(chips(), ['Fusion', 'Effect']);
    expect(find.widgetWithText(ListTile, 'Fusion'), findsNothing, reason: 'picked: no longer offered');
    await remove('Fusion');
    expect(find.widgetWithText(ListTile, 'Fusion'), findsOneWidget, reason: 'offered again at once');
    await tester.tap(find.widgetWithText(ListTile, 'Fusion'));
    await tester.pumpAndSettle();
    expect(chips(), ['Fusion', 'Effect']);
    await remove('Fusion');
    expect(chips(), ['Effect']);
    tester.binding.focusManager.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    // On a short window the drawn card shrinks instead of overflowing.
    tester.view.physicalSize = const Size(1200, 520);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final short = tester.getSize(find.byKey(const Key('editDrawnCard')));
    expect(short.height, lessThan(520));
    expect(short.height, greaterThan(400), reason: 'as tall as the window lets it');
    tester.view.physicalSize = const Size(1200, 2400);
    await tester.pumpAndSettle();

    // The subtypes: each a chip, one more picked among the known words.
    final field = find.byKey(const ValueKey('field-$ygoSubtypesKey'));
    expect(field, findsOneWidget);
    expect(find.byKey(const ValueKey('pick-$ygoSubtypesKey-Effect')), findsOneWidget);
    await tester.ensureVisible(field);
    await tester.enterText(field, 'Tun');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Tuner'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pick-$ygoSubtypesKey-Tuner')), findsOneWidget);

    // A Link monster: its rating and markers appear, its level and DEF go.
    await tester.enterText(field, 'Lin');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Link'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('field-linkRating')), findsOneWidget);
    expect(find.byKey(const ValueKey('field-linkMarkers')), findsNothing, reason: 'the arrows are picked in a dialog');
    expect(find.byKey(const ValueKey('field-level')), findsNothing);
    // The arrows: a dialog from the rating's button, each arrow toggled by
    // a click, the drawn card following...
    await tester.tap(find.byKey(const Key('linkMarkersButton')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('linkMarkersDialog')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('marker-Top')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('marker-Bottom-Left')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ygoArrow-top-true')), findsOneWidget);
    expect(find.byKey(const ValueKey('ygoArrow-bottom-left-true')), findsOneWidget);
    expect(find.byKey(const ValueKey('ygoArrow-right-false')), findsOneWidget);
    // ...or from a click on an arrow of the drawn card.
    await tester.tap(find.byKey(const ValueKey('ygoMarker-right')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('linkMarkersDialog')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('marker-Top')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ygoArrow-top-false')), findsOneWidget);
    expect(find.byKey(const ValueKey('ygoArrow-bottom-left-true')), findsOneWidget);
    expect(find.byKey(const ValueKey('field-def')), findsNothing);
    expect(find.byKey(const ValueKey('field-atk')), findsOneWidget);
    await remove('Link');
    expect(find.byKey(const ValueKey('field-level')), findsOneWidget);
    // A spell: no attribute, level, stats nor subtypes.
    await tester.tap(find.byKey(const ValueKey('field-supertype')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('choice-supertype-Spell')));
    await tester.pumpAndSettle();
    for (final key in ['attribute', 'level', 'atk', 'def', ygoSubtypesKey]) {
      expect(find.byKey(ValueKey('field-$key')), findsNothing, reason: key);
    }
    await tester.tap(find.byKey(const ValueKey('field-supertype')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('choice-supertype-Monster')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('field-atk')), findsOneWidget);

    // Fields and values carry their icons: the attribute its own, in color.
    // (the attribute was changed to FIRE on the card above)
    AssetImage picture(Finder finder) => tester.widget<Image>(finder).image as AssetImage;
    expect(picture(find.byKey(const ValueKey('valueIcon-attribute'))).assetName,
        'assets/ygo_template/attribute-fire.png', reason: "the template's own attribute");
    expect(
      picture(find.byKey(const ValueKey('valueIcon-race'))).assetName,
      'assets/ygo_types/zombie.png',
      reason: "the tribe's own icon",
    );
    expect(find.byIcon(Icons.shield_outlined), findsOneWidget, reason: 'the DEF field');
    expect(find.byIcon(Icons.tune), findsOneWidget, reason: 'the Tuner chip');
    expect(tester.widget<TextField>(field).controller!.text, isEmpty, reason: 'free for the next word');

    // Known values have an icon, whatever their case; a word of one's own none.
    expect(valueIcon(Game.ygo, 'attribute', 'FIRE')!.icon, Icons.local_fire_department);
    expect(valueIcon(Game.ygo, 'subtypes', 'Zombie'), isNotNull);
    expect(valueIcon(Game.ygo, 'subtypes', 'My own type'), isNull);
    expect(valueIcon(Game.mtg, 'types', 'Creature')!.icon, Icons.pets);
    expect(valueIcon(Game.opc, 'attribute', 'Slash'), isNotNull);
    expect(valueImage(Game.ygo, 'subtypes', 'Beast-Warrior'), 'assets/ygo_types/beastwarrior.png');
    expect(valueImage(Game.ygo, 'subtypes', 'Sea Serpent'), 'assets/ygo_types/seaserpent.png');
    expect(valueImage(Game.ygo, 'subtypes', 'Quick-Play'), 'assets/ygo_template/icon-quick-play.png');
    expect(valueImage(Game.ygo, 'subtypes', 'Tuner'), isNull, reason: 'no picture: the pictogram');
    expect(valueImage(Game.opc, 'attribute', 'Slash'), isNull);
    expect(fieldIcon('card.name.fr'), Icons.badge_outlined);
    expect(fieldIcon('passcode'), isNull);
  });

  testWidgets('fields are prefilled from another printing of the card, each change shown first', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    const cards = [
      CardData(id: 'X-1', names: {'en': 'Mezuki'}, rarity: Rarity.common),
      CardData(id: 'X-1_p1', names: {'en': 'Mezuki'}, rarity: Rarity.rare),
      CardData(id: 'Y-9', names: {'en': 'Mezuki'}, rarity: Rarity.rare, passcode: '1'),
      CardData(id: 'X-2', names: {'en': 'Other'}, rarity: Rarity.common),
    ];
    final pool = Pool.empty(Game.ygo, name: 'p', id: 'p').withSource(const CardsSource(cards), cards: cards);
    YgoCardInfo info(String text, String attribute) => YgoCardInfo.fromYgoprodeck({
          'name': 'Mezuki',
          'type': 'Effect Monster',
          'frameType': 'effect',
          'race': 'Zombie',
          'attribute': attribute,
          'level': 4,
          'atk': 1700,
          'def': 800,
          'desc': text,
        });
    final store = MemoryCardInfoStore();
    await store.save('p', {
      'X-1': info('Send 1 card from your Deck to the GY.', 'EARTH'),
      // Two printings reading the same are one (the second is a version by
      // its name, its set code unrelated); the other card is no version.
      'X-1_p1': info('Send 1 card from your hand to the GY.', 'DARK'),
      'Y-9': info('Send 1 card from your hand to the GY.', 'DARK'),
      'X-2': info('Other.', 'FIRE'),
    });
    final container = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      cardInfoStoreProvider.overrideWithValue(store),
      cardInfoFetcherProvider.overrideWithValue(null),
      cardImageCacheProvider.overrideWithValue(null),
    ]);
    addTearDown(container.dispose);
    await tester.runAsync(() => container.read(poolCardInfoProvider('p').future));
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: CardEditSheet(play: PlayPool.resolve(pool, sets: const {}, cubes: const {}), card: cards[0]),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    // A field another printing reads otherwise offers to take it; one every
    // printing reads the same does not.
    expect(find.byKey(const ValueKey('values-text')), findsOneWidget);
    expect(find.byKey(const ValueKey('values-attribute')), findsOneWidget);
    expect(find.byKey(const ValueKey('values-level')), findsNothing);

    // The whole card: the one version (the two alike printings are one),
    // its changed fields picked, shown as a diff, the others not pickable.
    await tester.tap(find.byKey(const Key('prefillCard')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('prefillDialog')), findsOneWidget);
    expect(find.text('p1 · rare'), findsOneWidget);
    expect(find.byType(ChoiceChip), findsNothing, reason: 'one version: nothing to choose');
    CheckboxListTile tile(String key) => tester.widget(find.byKey(ValueKey('prefillField-$key')));
    expect(tile('text').value, isTrue);
    expect(tile('attribute').value, isTrue);
    expect(tile('level').enabled, isFalse);
    expect(tile('level').value, isFalse);
    final diff = tester.widget<Text>(find.descendant(
      of: find.byKey(const ValueKey('prefillField-text')),
      matching: find.byType(Text),
    ).last).textSpan! as TextSpan;
    final parts = [
      for (final span in diff.children!.cast<TextSpan>())
        (span.text, span.style?.decoration == TextDecoration.lineThrough),
    ];
    expect(parts, [
      ('Send 1 card from your ', false),
      ('Deck ', true),
      ('hand ', false),
      ('to the GY.', false),
    ]);
    expect((diff.children![2] as TextSpan).style?.color, const Color(0xFF2E7D32), reason: 'added reads green');
    expect((diff.children![1] as TextSpan).style?.color, const Color(0xFFC62828), reason: 'removed reads red');
    // The attribute is left out: only the text is taken.
    await tester.tap(find.byKey(const ValueKey('prefillField-attribute')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('applyPrefill')));
    await tester.pumpAndSettle();
    String reads(String key) => tester.widget<TextField>(find.byKey(ValueKey('field-$key'))).controller!.text;
    expect(reads('text'), 'Send 1 card from your hand to the GY.');
    expect(reads('attribute'), 'EARTH');
    expect(find.byKey(const ValueKey('custom-text')), findsOneWidget, reason: 'flagged custom like any change');
    expect(find.byKey(const ValueKey('values-text')), findsNothing, reason: 'now reads like the version');

    // One field alone, from its own button: the values it may take, the
    // other printing's among them.
    await tester.tap(find.byKey(const ValueKey('values-attribute')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('fieldValues-attribute')), findsOneWidget);
    expect(find.text('p1 · rare'), findsOneWidget, reason: 'told by its printing');
    await tester.tap(find.widgetWithText(ListTile, 'DARK'));
    await tester.pumpAndSettle();
    expect(reads('attribute'), 'DARK');
  });

  testWidgets('in French, the attribute and the tribe read and are typed in French, kept in English', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    const card = CardData(id: 'X-1', names: {'en': 'Mezuki'}, rarity: Rarity.common, passcode: '92826944');
    final pool = Pool.empty(Game.ygo, name: 'p', id: 'p').withSource(const CardsSource([card]), cards: [card]);
    final store = MemoryCardInfoStore();
    await store.save('p', {
      'X-1': YgoCardInfo.fromYgoprodeck(const {
        'name': 'Mezuki', 'type': 'Effect Monster', 'frameType': 'effect', 'race': 'Spellcaster',
        'attribute': 'EARTH', 'level': 4, 'atk': 1700, 'def': 800, 'desc': 'Text.',
      }),
    });
    final container = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      cardInfoStoreProvider.overrideWithValue(store),
      cardInfoFetcherProvider.overrideWithValue(null),
      cardImageCacheProvider.overrideWithValue(null),
      cardTextsProvider.overrideWith((ref) async => {
        '92826944': {
          'en': [const TextVersion(text: 'Text.', name: 'Mezuki')],
          'fr': [const TextVersion(text: 'Texte.', name: 'Chariot de Feu')],
        },
      }),
    ]);
    addTearDown(container.dispose);
    await tester.runAsync(() => container.read(poolCardInfoProvider('p').future));
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: CardEditSheet(play: PlayPool.resolve(pool, sets: const {}, cubes: const {}), card: card),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    String reads(String key) => tester.widget<TextField>(find.byKey(ValueKey('field-$key'))).controller!.text;
    expect(find.byKey(const ValueKey('field-card.name.fr')), findsOneWidget, reason: 'the French name, the data language');
    expect(find.byKey(const ValueKey('field-card.name.en')), findsNothing);
    expect(find.text('Nom'), findsOneWidget);
    // The card has no French name of its own: the texts know it, as the
    // list shows it, and it is no custom change.
    expect(reads('card.name.fr'), 'Chariot de Feu');
    // The text too, as the original the field reverts to.
    expect(reads('text'), 'Texte.');
    expect(find.byKey(const ValueKey('custom-text')), findsNothing);
    expect(find.descendant(of: find.byKey(const Key('editDrawnCard')), matching: find.text('Texte.')),
        findsOneWidget);
    // The name may read the English one, the text the English wording: a
    // flag says which language each comes from.
    await tester.tap(find.byKey(const ValueKey('values-card.name.fr')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('fieldValues-card.name.fr')), findsOneWidget);
    expect(find.byType(LanguageFlag), findsNWidgets(2), reason: 'French and English');
    await tester.tap(find.widgetWithText(ListTile, 'Mezuki'));
    await tester.pumpAndSettle();
    expect(reads('card.name.fr'), 'Mezuki');
    expect(find.byKey(const ValueKey('custom-card.name.fr')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('values-text')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Text.'));
    await tester.pumpAndSettle();
    expect(reads('text'), 'Text.');
    // Back to the French ones, picked the same way: no change any more.
    await tester.tap(find.byKey(const ValueKey('values-card.name.fr')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Chariot de Feu'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('values-text')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Texte.'));
    await tester.pumpAndSettle();
    expect(reads('text'), 'Texte.');
    expect(find.byKey(const ValueKey('custom-card.name.fr')), findsNothing);
    expect(find.descendant(of: find.byKey(const Key('editDrawnCard')), matching: find.text('Chariot de Feu')),
        findsOneWidget);
    expect(reads('supertype'), 'Monstre');
    expect(reads('attribute'), 'TERRE');
    expect(reads('race'), 'Magicien');
    expect(find.byKey(const ValueKey('custom-attribute')), findsNothing, reason: 'the French word is no change');

    // A French word picked is the English one kept: the icon follows it.
    await tester.tap(find.byKey(const ValueKey('field-attribute')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('choiceSearch')), 'fe');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('choice-attribute-FEU')));
    await tester.pumpAndSettle();
    expect(reads('attribute'), 'FEU');
    expect(find.byKey(const ValueKey('custom-attribute')), findsOneWidget);
    expect((tester.widget<Image>(find.byKey(const ValueKey('valueIcon-attribute'))).image as AssetImage).assetName,
        'assets/ygo_template/attribute-fire.png');
    // The tribe list reads in French too, with its icons, and the type
    // line follows.
    await tester.tap(find.byKey(const ValueKey('field-race')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('choice-race-Bête Ailée')), findsOneWidget);
    expect(
      find.descendant(of: find.byKey(const ValueKey('choice-race-Magicien')), matching: find.byType(Image)),
      findsOneWidget,
      reason: 'the icon is found behind the French word',
    );
    await tester.tap(find.byKey(const ValueKey('choice-race-Zombie')));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const Key('typeLine'))).data, 'Zombie / Effet');
  });

  testWidgets('the render is saved as the card picture, the fields kept with it', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    const card = CardData(id: 'X-1', names: {'en': 'Mezuki'}, rarity: Rarity.common);
    final pool = Pool.empty(Game.ygo, name: 'p', id: 'p').withSource(const CardsSource([card]), cards: [card]);
    final store = MemoryCardInfoStore();
    await store.save('p', {
      'X-1': YgoCardInfo.fromYgoprodeck(const {
        'name': 'Mezuki', 'type': 'Effect Monster', 'frameType': 'effect', 'race': 'Zombie',
        'attribute': 'EARTH', 'level': 4, 'atk': 1700, 'def': 800, 'desc': 'Text.',
      }),
    });
    // Real files: outside the test's fake time.
    final dir = (await tester.runAsync(() => Directory.systemTemp.createTemp('opack-render')))!;
    addTearDown(() => dir.delete(recursive: true));
    final pools = MemoryPoolStore();
    await pools.save(pool);
    final container = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      cardInfoStoreProvider.overrideWithValue(store),
      cardInfoFetcherProvider.overrideWithValue(null),
      poolStoreProvider.overrideWithValue(pools),
      cardImageCacheProvider.overrideWithValue(
          CardImageCache(Future.value(dir), client: MockClient((_) async => http.Response('', 404)))),
    ]);
    addTearDown(container.dispose);
    await tester.runAsync(() => container.read(poolCardInfoProvider('p').future));
    await tester.runAsync(() => container.read(poolsProvider.future));
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: CardEditSheet(play: PlayPool.resolve(pool, sets: const {}, cubes: const {}), card: card),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const ValueKey('field-atk')), '2400');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('saveRender')), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('saveRender')));
      // The picture is taken over a few frames and written to a real file.
      for (var i = 0; i < 100 && container.read(poolsProvider).value!.single.artworks.isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
    final saved = container.read(poolsProvider).value!.single;
    expect(saved.customsOf('X-1')['atk'], 2400, reason: 'the fields are kept with the picture');
    final artwork = saved.artworks['X-1']!;
    expect(artwork, startsWith('render:render-p-X-1-'));
    final file = File('${dir.path}/${renderedArtworkKey(artwork)}.png');
    expect(await tester.runAsync(file.exists), isTrue);
    expect(await tester.runAsync(file.length), greaterThan(100), reason: 'a PNG of the card');
  });
}
