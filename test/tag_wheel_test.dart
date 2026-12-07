import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opack/features/card_info/data/card_info_repository.dart';
import 'package:opack/features/card_text/data/card_text_repository.dart';
import 'package:opack/features/catalog/domain/models.dart';
import 'package:opack/features/pools/data/pool_repository.dart';
import 'package:opack/features/pools/domain/play_pool.dart';
import 'package:opack/features/pools/domain/pool.dart';
import 'package:opack/features/pools/presentation/tag_wheel_screen.dart';
import 'package:opack/l10n/app_localizations.dart';
import 'package:opack/l10n/delegates.dart';
import 'package:opack/shared/images/card_image_cache.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_test.dart' show MemoryCardInfoStore, MemoryPoolStore;

void main() {
  test('the part of the wheel under the pointer: clockwise from the top, none in the middle', () {
    expect(wheelPartAt(Offset.zero, count: 3, deadzone: 30), isNull);
    expect(wheelPartAt(const Offset(0, -20), count: 3, deadzone: 30), isNull, reason: 'within the middle');
    expect(wheelPartAt(const Offset(0, -80), count: 3, deadzone: 30), 0, reason: 'top');
    expect(wheelPartAt(const Offset(80, 0), count: 3, deadzone: 30), 1, reason: 'right');
    expect(wheelPartAt(const Offset(-80, 0), count: 3, deadzone: 30), 2, reason: 'left');
    expect(wheelPartAt(const Offset(80, -80), count: 4, deadzone: 30), 1, reason: 'top-right of four');
    expect(wheelPartAt(const Offset(-20, -80), count: 4, deadzone: 30), 0, reason: 'the top part straddles the top');
    expect(wheelPartAt(const Offset(80, 0), count: 0, deadzone: 30), isNull);
  });

  testWidgets('holding the middle of a card opens the wheel; releasing on a value gives it, in the middle takes it',
      (tester) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    const cards = [
      CardData(id: 'X-1', names: {'en': 'Alpha'}, rarity: Rarity.common),
      CardData(id: 'X-2', names: {'en': 'Beta'}, rarity: Rarity.common),
    ];
    var pool = Pool.empty(Game.ygo, name: 'p', id: 'p').withSource(const CardsSource(cards), cards: cards);
    for (final value in ['B', 'A', 'S']) {
      pool = pool.withTag(Pool.qualityTag('power', value), const []);
    }
    pool = pool.withQualityDescending('power', true).copyWith(tierlistQuality: 'power');
    // Two plain tags, each a part of its own when the tags are chosen.
    pool = pool.withTag('mine', const []).withTag('theirs', const []);
    final pools = MemoryPoolStore();
    await pools.save(pool);
    final container = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      cardInfoStoreProvider.overrideWithValue(MemoryCardInfoStore()),
      cardInfoFetcherProvider.overrideWithValue(null),
      poolStoreProvider.overrideWithValue(pools),
      cardImageCacheProvider.overrideWithValue(null),
    ]);
    addTearDown(container.dispose);
    await tester.runAsync(() => container.read(poolsProvider.future));
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        // The view follows the pool as it is saved, as the app's loader does.
        home: Consumer(builder: (context, ref, _) {
          final latest = ref.watch(poolsProvider).value!.single;
          return TagWheelView(play: PlayPool.resolve(latest, sets: const {}, cubes: const {}));
        }),
      ),
    ));
    await tester.pumpAndSettle();
    Pool saved() => container.read(poolsProvider).value!.single;
    // A save lands after real async time.
    Future<void> settle() async {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pumpAndSettle();
    }

    expect(find.text('Quality: Power'), findsOneWidget);
    final card = find.byKey(const ValueKey('wheelCard-X-1'));
    // Pressing a corner does nothing...
    var gesture = await tester.startGesture(tester.getTopLeft(card) + const Offset(4, 4));
    await tester.pump();
    expect(find.byKey(const Key('tagWheel')), findsNothing);
    await gesture.up();
    await settle();
    // ...the middle opens the wheel: S at the top, A to the right, B to the left.
    final middle = tester.getCenter(card) - const Offset(0, 11);
    // The wheel opens within the window, away from a card at its edge: the
    // pointer moves from the wheel's own middle.
    Future<void> pick(Offset by) async {
      final gesture = await tester.startGesture(middle);
      await tester.pump();
      expect(find.byKey(const Key('tagWheel')), findsOneWidget);
      final wheel = tester.getCenter(find.byKey(const Key('tagWheel')));
      expect(tester.getTopLeft(find.byKey(const Key('tagWheel'))).dx, greaterThanOrEqualTo(0), reason: 'kept within');
      await gesture.moveTo(wheel + by);
      await tester.pump();
      await gesture.up();
      await settle();
    }

    await pick(const Offset(80, 0));
    expect(find.byKey(const Key('tagWheel')), findsNothing);
    expect(saved().tags['power:A']!.cards, ['X-1']);
    expect(find.byKey(const ValueKey('wheelValue-X-1')), findsOneWidget);
    expect(find.text('A'), findsOneWidget, reason: 'the value under the card');

    // Another value takes the place of the first.
    await pick(const Offset(0, -80));
    expect(saved().tags['power:S']!.cards, ['X-1']);
    expect(saved().tags['power:A']!.cards, isEmpty);

    // Releasing where it opened changes nothing; back in the middle from
    // a part takes the value away.
    gesture = await tester.startGesture(middle);
    await tester.pump();
    await gesture.up();
    await settle();
    expect(saved().tags['power:S']!.cards, ['X-1']);
    gesture = await tester.startGesture(middle);
    await tester.pump();
    final wheel = tester.getCenter(find.byKey(const Key('tagWheel')));
    await gesture.moveTo(wheel + const Offset(0, 80));
    await tester.pump();
    await gesture.moveTo(wheel);
    await tester.pump();
    await gesture.up();
    await settle();
    expect(saved().tags['power:S']!.cards, isEmpty);
    expect(find.byKey(const ValueKey('wheelValue-X-1')), findsNothing);

    // Undo brings the value back.
    await tester.tap(find.byKey(const Key('wheelUndo')));
    await settle();
    expect(saved().tags['power:S']!.cards, ['X-1']);

    // The plain tags: each part toggles one, a card holding any number.
    await tester.tap(find.byKey(const Key('wheelQuality')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('wheelPlainTags')));
    await settle();
    expect(find.text('Quality: Tags'), findsOneWidget);
    await pick(const Offset(0, -80));
    expect(saved().tags['mine']!.cards, ['X-1']);
    await pick(const Offset(0, 80));
    expect(saved().tags['theirs']!.cards, ['X-1']);
    expect(saved().tags['mine']!.cards, ['X-1'], reason: 'both held');
    expect(find.text('mine, theirs'), findsOneWidget);
    await pick(const Offset(0, -80));
    expect(saved().tags['mine']!.cards, isEmpty, reason: 'toggled off');
    expect(saved().tags['power:S']!.cards, ['X-1'], reason: 'the quality untouched');
  });
}
