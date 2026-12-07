import 'dart:convert';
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
import 'package:opack/features/card_text/presentation/version_picker.dart';
import 'package:opack/features/catalog/domain/models.dart';
import 'package:opack/features/pools/data/pool_repository.dart';
import 'package:opack/features/pools/domain/play_pool.dart';
import 'package:opack/features/pools/domain/pool.dart';
import 'package:opack/l10n/app_localizations.dart';
import 'package:opack/l10n/delegates.dart';
import 'package:opack/shared/images/card_image_cache.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_test.dart' show MemoryCardInfoStore, MemoryPoolStore;

void main() {
  test('the version printed on a code, else none (today\'s text)', () {
    const versions = [
      TextVersion(text: 'Old.', printings: ['IOC-EN065', 'DR2-EN066']),
      TextVersion(text: 'New.', printings: ['SR08-EN015']),
      TextVersion(text: 'Now.'),
    ];
    expect(versionPrintedOn(versions, 'DR2-EN066'), 0);
    expect(versionPrintedOn(versions, 'SR08-EN015'), 1);
    expect(versionPrintedOn(versions, 'XXXX-EN001'), isNull);
  });

  testWidgets('a version picked sets the set code and the printed wording, and draws the card anew',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    const card = CardData(id: 'X-1', names: {'en': 'Mezuki'}, rarity: Rarity.common, passcode: '92826944');
    final pool = Pool.empty(Game.ygo, name: 'p', id: 'p').withSource(const CardsSource([card]), cards: [card]);
    final store = MemoryCardInfoStore();
    await store.save('p', {
      'X-1': YgoCardInfo.fromYgoprodeck(const {
        'name': 'Mezuki', 'type': 'Effect Monster', 'frameType': 'effect', 'race': 'Zombie',
        'attribute': 'EARTH', 'level': 4, 'atk': 1700, 'def': 800, 'desc': 'Text.',
        'card_sets': [{'set_code': 'X-1', 'set_name': 'First'}],
      }),
    });
    final dir = (await tester.runAsync(() => Directory.systemTemp.createTemp('opack-version')))!;
    addTearDown(() => dir.delete(recursive: true));
    final pools = MemoryPoolStore();
    await pools.save(pool);
    final container = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      cardInfoStoreProvider.overrideWithValue(store),
      poolStoreProvider.overrideWithValue(pools),
      // The printings, from YGOPRODeck.
      cardInfoFetcherProvider.overrideWithValue(CardInfoFetcher(client: MockClient((request) async {
        expect(request.url.queryParameters['id'], '92826944');
        return http.Response.bytes(
            utf8.encode(jsonEncode({
              'data': [
                {
                  'id': 92826944,
                  'name': 'Mezuki',
                  'type': 'Effect Monster',
                  'frameType': 'effect',
                  'card_sets': [
                    {'set_code': 'X-1', 'set_name': 'First', 'set_rarity': 'Common'},
                    {'set_code': 'SR07-EN012', 'set_name': 'Zombie Horde', 'set_rarity': 'Common'},
                  ],
                },
              ],
            })),
            200);
      }))),
      cardImageCacheProvider.overrideWithValue(
          CardImageCache(Future.value(dir), client: MockClient((_) async => http.Response('', 404)))),
      cardTextsProvider.overrideWith((ref) async => {
        '92826944': {
          'en': [
            const TextVersion(text: 'Old wording.', printings: ['X-1']),
            const TextVersion(text: 'New wording.', printings: ['SR07-EN012']),
          ],
        },
      }),
    ]);
    addTearDown(container.dispose);
    await tester.runAsync(() => container.read(poolCardInfoProvider('p').future));
    await tester.runAsync(() => container.read(poolsProvider.future));
    await tester.runAsync(() => container.read(cardTextsProvider.future));
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Consumer(builder: (context, ref, _) {
            final latest = ref.watch(poolsProvider).value!.single;
            final play = PlayPool.resolve(latest, sets: const {}, cubes: const {});
            return Center(
              child: ElevatedButton(
                key: const Key('open'),
                onPressed: () => pickCardVersion(context, play: play, card: card),
                child: const Text('open'),
              ),
            );
          }),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    Pool saved() => container.read(poolsProvider).value!.single;
    Future<void> settle() async {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pumpAndSettle();
    }

    await tester.tap(find.byKey(const Key('open')));
    await settle();
    expect(find.byKey(const Key('versionPicker')), findsOneWidget);
    expect(find.byKey(const ValueKey('version-SR07-EN012')), findsOneWidget);
    expect(tester.widget<ListTile>(find.byKey(const ValueKey('version-X-1'))).selected, isTrue);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('version-SR07-EN012')));
      // The card is drawn off screen over a few frames and written to a real file.
      for (var i = 0; i < 100 && container.read(poolsProvider).value!.single.artworks.isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await settle();
    expect(find.byKey(const Key('versionPicker')), findsNothing);
    expect(saved().customsOf('X-1')['setCode'], 'SR07-EN012');
    expect(container.read(textPreferencesProvider).overrideFor('92826944', 'en'), 1, reason: 'the wording printed on it');
    final artwork = saved().artworks['X-1']!;
    expect(artwork, startsWith('render:'));
    final file = File('${dir.path}/${renderedArtworkKey(artwork)}.png');
    expect(await tester.runAsync(file.exists), isTrue);
    expect(await tester.runAsync(file.length), greaterThan(100));
  });
}
