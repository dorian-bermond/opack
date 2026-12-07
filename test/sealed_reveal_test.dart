import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opack/features/card_text/data/card_text_repository.dart';
import 'package:opack/features/catalog/domain/models.dart';
import 'package:opack/features/packs/presentation/opening_mode.dart';
import 'package:opack/features/packs/presentation/sealed_pack.dart';
import 'package:opack/features/sealed/presentation/sealed_screen.dart';
import 'package:opack/l10n/app_localizations.dart';
import 'package:opack/l10n/delegates.dart';
import 'package:opack/shared/images/card_image_cache.dart';
import 'package:opack/shared/widgets/card_tile.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  _stopAfterBooster();
  test('each pace turns a card after a while, faster and faster', () {
    expect(SealedPace.slow.every, greaterThan(SealedPace.steady.every));
    expect(SealedPace.steady.every, greaterThan(SealedPace.fast.every));
  });

  testWidgets('a sealed deal turns its cards on its own with play, faster, all at once with next; sorted, filtered',
      (tester) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // The cards dealt at once, not booster by booster.
    SharedPreferences.setMockInitialValues({'openBoosters': false});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      cardImageCacheProvider.overrideWithValue(null),
    ]);
    addTearDown(container.dispose);
    const cards = [
      CardData(id: 'X-1', names: {'en': 'Alpha'}, rarity: Rarity.common),
      CardData(id: 'X-2', names: {'en': 'Beta'}, rarity: Rarity.rare),
      CardData(id: 'X-3', names: {'en': 'Gamma'}, rarity: Rarity.common),
      CardData(id: 'X-4', names: {'en': 'Delta'}, rarity: Rarity.secretRare),
    ];
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SealedView(
          title: 'Sealed',
          subtitle: 'p',
          game: Game.ygo,
          deal: () => [cards.sublist(0, 2), cards.sublist(2)],
        ),
      ),
    ));
    await tester.pumpAndSettle();
    int revealed() => tester.widgetList<CardTile>(find.byType(CardTile)).where((t) => t.revealed).length;
    List<String> shown() => [for (final t in tester.widgetList<CardTile>(find.byType(CardTile))) t.card.id];

    // By hand: nothing turns on its own; the grid reads best cards first.
    expect(revealed(), 0);
    await tester.pump(const Duration(seconds: 3));
    expect(revealed(), 0);
    expect(shown(), ['X-4', 'X-2', 'X-1', 'X-3']);

    // Play: one card after another, slow; faster: the next pace.
    await tester.tap(find.byKey(const Key('sealedPlay')));
    await tester.pump();
    expect(revealed(), 0);
    await tester.pump(SealedPace.slow.every);
    expect(revealed(), 1);
    await tester.tap(find.byKey(const Key('sealedFaster')));
    await tester.pump();
    await tester.pump(SealedPace.steady.every);
    expect(revealed(), 2);
    // Pause: nothing more turns, and the pace is back to slow.
    await tester.tap(find.byKey(const Key('sealedPlay')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(revealed(), 2);
    expect(find.byTooltip('Faster · Slow'), findsOneWidget);
    // Next: everything at once, and the player goes.
    await tester.tap(find.byKey(const Key('sealedAll')));
    await tester.pump();
    expect(revealed(), 4);
    expect(find.byKey(const Key('sealedPlay')), findsNothing);

    // Sorted by name, filtered to the commons.
    await tester.tap(find.byKey(const Key('sealedSort')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Name').last);
    await tester.pumpAndSettle();
    expect(shown(), ['X-1', 'X-2', 'X-4', 'X-3']);
    await tester.tap(find.byKey(const Key('sealedFilters')));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Common · 2'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(shown(), ['X-1', 'X-3']);

    // Grouped by rarity: a header per rarity, best first.
    await tester.tap(find.byKey(const Key('sealedFilters')));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Common · 2'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(shown(), hasLength(4), reason: 'the filter off again');
    await tester.tap(find.byKey(const Key('sealedGroup')));
    await tester.pumpAndSettle();
    // The card's own facets only: no tag nor quality of a pool.
    expect(find.text('Tag'), findsNothing);
    expect(find.text('Quality'), findsNothing);
    await tester.tap(find.text('Rarity').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sealedFilters')));
    await tester.pumpAndSettle();
    expect(find.text('Tag'), findsNothing);
    expect(find.text('Quality'), findsNothing);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('sealedGroup-secretRare')), findsOneWidget);
    expect(find.byKey(const ValueKey('sealedGroup-common')), findsOneWidget);
    expect(tester.getTopLeft(find.byKey(const ValueKey('sealedGroup-secretRare'))).dy,
        lessThan(tester.getTopLeft(find.byKey(const ValueKey('sealedGroup-common'))).dy));
    expect(find.byKey(const Key('sealedOrder')), findsNothing, reason: 'no reveal order any more');

    // A group folds on a tap of its header, and unfolds again.
    expect(shown(), hasLength(4));
    await tester.tap(find.byKey(const ValueKey('sealedGroup-secretRare')));
    await tester.pumpAndSettle();
    expect(shown(), hasLength(3), reason: 'the secret rare folded away');
    await tester.tap(find.byKey(const ValueKey('sealedGroup-secretRare')));
    await tester.pumpAndSettle();
    expect(shown(), hasLength(4));

    // As stacks (from the app bar): one per value of the stacking, rarity
    // by default, within the groups; the size dialog serves both.
    await tester.tap(find.byIcon(Icons.view_column_outlined));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('sealedStack-common')), findsOneWidget);
    expect(find.byKey(const ValueKey('sealedStack-secretRare')), findsOneWidget);
    await tester.tap(find.byKey(const Key('sealedStackBy')));
    await tester.pumpAndSettle();
    expect(find.text('Tag'), findsNothing);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sealedSize')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('gallerySize-sealed')), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.grid_view));
    await tester.pumpAndSettle();

    // A right-click sets a turned card aside: listed apart, last, out of the
    // deck in the export; again, and it is back.
    await tester.tap(find.byIcon(Icons.grid_view));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(find.byType(CardTile).first), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.textContaining('Sideboard · 1'), findsOneWidget);
    expect(shown().last, 'X-4', reason: 'the card set aside, last');
    await tester.ensureVisible(find.byType(CardTile).last);
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(find.byType(CardTile).last), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.textContaining('Sideboard · 1'), findsNothing);

    // Dealt again: face down, by hand.
    await tester.tap(find.byTooltip('Deal again'));
    await tester.pumpAndSettle();
    expect(revealed(), 0);
    expect(find.byKey(const Key('sealedPlay')), findsOneWidget);
  });
}

/// The boosters opened by hand: the next comes by itself once every card
/// shows, unless the player asked to stop after each.
void _stopAfterBooster() {
  Future<void> open(WidgetTester tester, {required bool stop}) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'openBoosters': true, 'stopAfterBooster': stop});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      cardImageCacheProvider.overrideWithValue(null),
    ]);
    addTearDown(container.dispose);
    const cards = [
      CardData(id: 'X-1', names: {'en': 'Alpha'}, rarity: Rarity.common),
      CardData(id: 'X-2', names: {'en': 'Beta'}, rarity: Rarity.rare),
      CardData(id: 'X-3', names: {'en': 'Gamma'}, rarity: Rarity.common),
      CardData(id: 'X-4', names: {'en': 'Delta'}, rarity: Rarity.secretRare),
    ];
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SealedView(
          title: 'Sealed',
          subtitle: 'p',
          game: Game.ygo,
          deal: () => [cards.sublist(0, 2), cards.sublist(2)],
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('Booster 1 of 2'), findsWidgets);
    // Torn open: the first card seen; the second turned by a tap.
    await tester.tap(find.byType(SealedPack));
    await tester.pumpAndSettle();
    expect(tester.widgetList<CardTile>(find.byType(CardTile)).where((t) => t.revealed).length, 1);
    await tester.tap(find.byType(CardTile).last);
    await tester.pump();
    expect(tester.widgetList<CardTile>(find.byType(CardTile)).where((t) => t.revealed).length, 2);
  }

  testWidgets('every card of the booster seen, the next comes by itself', (tester) async {
    await open(tester, stop: false);
    expect(find.textContaining('Booster 1 of 2'), findsWidgets, reason: 'a breath first');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.textContaining('Booster 2 of 2'), findsWidgets);
    expect(find.byType(SealedPack), findsOneWidget);
  });

  testWidgets('asked to stop after each booster, the next waits to be called', (tester) async {
    await open(tester, stop: true);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.textContaining('Booster 1 of 2'), findsWidgets);
    await tester.tap(find.byKey(const Key('sealedNextBooster')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Booster 2 of 2'), findsWidgets);
  });
}
