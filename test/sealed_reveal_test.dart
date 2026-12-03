import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opack/features/card_text/data/card_text_repository.dart';
import 'package:opack/features/catalog/domain/models.dart';
import 'package:opack/features/packs/presentation/opening_mode.dart';
import 'package:opack/features/sealed/presentation/sealed_screen.dart';
import 'package:opack/l10n/app_localizations.dart';
import 'package:opack/shared/images/card_image_cache.dart';
import 'package:opack/shared/widgets/card_tile.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('each pace turns a card after a while, by hand and all at once none', () {
    expect(SealedReveal.manual.pace, isNull);
    expect(SealedReveal.all.pace, isNull);
    expect(SealedReveal.slow.pace!, greaterThan(SealedReveal.steady.pace!));
    expect(SealedReveal.steady.pace!, greaterThan(SealedReveal.fast.pace!));
  });

  testWidgets('a sealed deal reveals all at once, or on its own at a pace, as chosen', (tester) async {
    tester.view.physicalSize = const Size(800, 900);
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
      CardData(id: 'X-1', names: {'en': 'A'}, rarity: Rarity.common),
      CardData(id: 'X-2', names: {'en': 'B'}, rarity: Rarity.rare),
      CardData(id: 'X-3', names: {'en': 'C'}, rarity: Rarity.common),
      CardData(id: 'X-4', names: {'en': 'D'}, rarity: Rarity.common),
    ];
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SealedView(
          title: 'Sealed',
          subtitle: 'p',
          deal: () => [cards.sublist(0, 2), cards.sublist(2)],
        ),
      ),
    ));
    await tester.pumpAndSettle();
    int revealed() => tester.widgetList<CardTile>(find.byType(CardTile)).where((t) => t.revealed).length;

    // By hand: nothing turns on its own.
    expect(revealed(), 0);
    await tester.pump(const Duration(seconds: 3));
    expect(revealed(), 0);

    // On its own, fast: one card after another.
    await tester.tap(find.byKey(const Key('sealedReveal')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sealedReveal-fast')));
    // The menu closes (settling would let the cards turn meanwhile).
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(revealed(), 0);
    await tester.pump(SealedReveal.fast.pace!);
    expect(revealed(), 1);
    await tester.pump(SealedReveal.fast.pace!);
    expect(revealed(), 2);
    await tester.pump(SealedReveal.fast.pace! * 3);
    expect(revealed(), 4, reason: 'every card, then it stops');
    await tester.pump(SealedReveal.fast.pace!);

    // All at once turns everything, a new deal too.
    await tester.tap(find.byKey(const Key('sealedReveal')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sealedReveal-all')));
    await tester.pumpAndSettle();
    expect(revealed(), 4);
    await tester.tap(find.byTooltip('Deal again'));
    await tester.pumpAndSettle();
    expect(revealed(), 4, reason: 'a new deal all at once too');
    expect(prefs.getString('sealedReveal'), 'all', reason: 'kept across launches');

    // By hand again: a new deal stays face down.
    await tester.tap(find.byKey(const Key('sealedReveal')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sealedReveal-manual')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Deal again'));
    await tester.pumpAndSettle();
    expect(revealed(), 0);
  });
}
