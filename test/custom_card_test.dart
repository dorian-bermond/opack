import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:opack/features/card_info/data/card_search.dart';
import 'package:opack/features/pools/data/pool_repository.dart';
import 'package:opack/features/pools/domain/pool.dart';
import 'package:opack/shared/widgets/card_tile.dart';
import 'package:opack/features/catalog/domain/models.dart';

import 'widget_test.dart' show createPoolFromSet, settleLoading, startApp;

void main() {
  test('a custom Yu-Gi-Oh! card, without a passcode, keeps the shape of its game', () {
    const custom = CardData(id: 'YGO-CUSTOM-1', names: {'en': 'Mine'}, rarity: Rarity.common);
    expect(cardAspectRatio(custom), 59 / 86);
    const magic = CardData(id: 'MTG-CUSTOM-1', names: {'en': 'Mine'}, rarity: Rarity.common);
    expect(cardAspectRatio(magic), 63 / 88);
  });

  testWidgets('a custom card is made from its name and opens in the editor to fill in', (tester) async {
    final search = CardSearch(client: MockClient((_) async => http.Response('{"data":[]}', 200)));
    final container = await startApp(tester, locale: const Locale('en'), cardSearch: search);
    await createPoolFromSet(tester, 'circuit', newPool: 'New pool', fromSet: 'From a set');

    // From the add panel, beside the batch import.
    await tester.tap(find.byKey(const Key('searchPanelToggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('newCustomCard')));
    await tester.pumpAndSettle();
    expect(find.text('New custom card'), findsWidgets);
    await tester.enterText(find.byType(TextField).last, 'My Own Dragon');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settleLoading(tester);

    // The card is in the pool, among the picked cards, and the editor is open on it.
    final pool = container.read(poolsProvider).value!.single;
    final picked = pool.sources.whereType<CardsSource>().single.cards;
    expect(picked.map((c) => c.id), ['YGO-CUSTOM-1']);
    expect(picked.single.names['en'], 'My Own Dragon');
    expect(find.byKey(const Key('applyCardEdit')), findsOneWidget);
    expect(find.byKey(const ValueKey('field-atk')), findsOneWidget, reason: 'a blank card to fill in');
    await tester.enterText(find.byKey(const ValueKey('field-atk')), '3000');
    await settleLoading(tester);
    await tester.tap(find.byKey(const Key('applyCardEdit')));
    await settleLoading(tester);
    expect(container.read(poolsProvider).value!.single.customsOf('YGO-CUSTOM-1')['atk'], 3000);
  });
}
