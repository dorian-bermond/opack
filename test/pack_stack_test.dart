import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opack/features/catalog/domain/models.dart';
import 'package:opack/features/packs/presentation/pack_stack.dart';
import 'package:opack/l10n/app_localizations.dart';
import 'package:opack/l10n/delegates.dart';
import 'package:opack/shared/images/card_image_cache.dart';
import 'package:opack/features/card_text/data/card_text_repository.dart';
import 'package:opack/shared/widgets/card_tile.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _cards = [
  CardData(id: 'T-1', names: {'en': 'First'}, rarity: Rarity.common),
  CardData(id: 'T-2', names: {'en': 'Second'}, rarity: Rarity.rare),
  CardData(id: 'T-3', names: {'en': 'Third'}, rarity: Rarity.mythic),
];

Future<Widget> _app(Widget child) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return ProviderScope(
      overrides: [
        cardImageCacheProvider.overrideWithValue(null),
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: child),
      ),
    );
}

void main() {
  testWidgets('swiping or tapping the top card away uncovers the next, then the grid', (tester) async {
    await tester.pumpWidget(await _app(const PackStack(cards: _cards)));
    expect(find.text('3 cards left'), findsOneWidget);

    // A short drag springs back.
    await tester.drag(find.byKey(const ValueKey('stackTop0')), const Offset(30, 0));
    await tester.pumpAndSettle();
    expect(find.text('3 cards left'), findsOneWidget);

    await tester.drag(find.byKey(const ValueKey('stackTop0')), const Offset(400, 0));
    await tester.pumpAndSettle();
    expect(find.text('2 cards left'), findsOneWidget);
    expect(find.byKey(const ValueKey('stackTop1')), findsOneWidget);

    // A plain tap counts as a swipe.
    await tester.tap(find.byKey(const ValueKey('stackTop1')));
    await tester.pumpAndSettle();
    expect(find.text('1 card left'), findsOneWidget);
    expect(find.byKey(const ValueKey('stackTop2')), findsOneWidget);

    await tester.drag(find.byKey(const ValueKey('stackTop2')), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(find.byType(CardGrid), findsOneWidget);
    expect(find.text('Third'), findsOneWidget);
  });

  testWidgets('removing a hovered face-down card does not break the tree', (tester) async {
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    var shown = true;
    late StateSetter rebuild;
    await tester.pumpWidget(await _app(StatefulBuilder(builder: (context, setState) {
      rebuild = setState;
      return shown
          ? SizedBox(width: 120, height: 170, child: CardTile(card: _cards[0], revealed: false))
          : const SizedBox();
    })));
    await mouse.moveTo(tester.getCenter(find.byType(CardTile)));
    await tester.pumpAndSettle();
    expect(tester.widget<AnimatedContainer>(find.byType(AnimatedContainer)).decoration, isA<BoxDecoration>()
        .having((d) => d.boxShadow, 'glow', isNotEmpty));

    rebuild(() => shown = false);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(CardTile), findsNothing);
  });

  testWidgets('the stack flies its cards out on its own at a pace, or opens on its spread', (tester) async {
    await tester.pumpWidget(await _app(const PackStack(cards: _cards, autoAdvance: Duration(milliseconds: 100))));
    await tester.pump();
    expect(find.byType(CardGrid), findsNothing);
    // Each tick flies the top card out (220 ms), until the stack is spent.
    for (var i = 0; i < _cards.length; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(find.byType(CardGrid), findsOneWidget, reason: 'every card out: the spread');
    await tester.pump(const Duration(milliseconds: 100));

    await tester.pumpWidget(await _app(const PackStack(cards: _cards, revealAll: true)));
    await tester.pump();
    expect(find.byType(CardGrid), findsOneWidget, reason: 'all face up at once');
  });

  testWidgets('the stack tells where each card went: left on a swipe left, right on a tap, then that it is spent',
      (tester) async {
    final went = <(int, bool)>[];
    var done = false;
    await tester.pumpWidget(await _app(PackStack(
      cards: _cards,
      onFlyOut: (i, {required left}) => went.add((i, left)),
      onDone: () => done = true,
    )));
    await tester.pump();
    final top = find.byType(CardTile).last;
    await tester.fling(top, const Offset(-300, 0), 1500);
    await tester.pumpAndSettle();
    expect(went, [(0, true)]);
    await tester.tap(find.byType(CardTile).last);
    await tester.pumpAndSettle();
    expect(went, [(0, true), (1, false)]);
    for (var i = 2; i < _cards.length; i++) {
      await tester.tap(find.byType(CardTile).last);
      await tester.pumpAndSettle();
    }
    expect(done, isTrue);
  });

  testWidgets('the arrow keys swipe the top card left or right', (tester) async {
    final went = <(int, bool)>[];
    await tester.pumpWidget(await _app(PackStack(cards: _cards, onFlyOut: (i, {required left}) => went.add((i, left)))));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(went, [(0, true)]);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(went, [(0, true), (1, false)]);
  });

  testWidgets('pulled aside, the card reddens under a stamp and a light from the left; kept, green from the right',
      (tester) async {
    await tester.pumpWidget(await _app(const PackStack(cards: _cards, asideHint: true)));
    await tester.pump();
    expect(find.byKey(const ValueKey('stampAside')), findsNothing);
    final gesture = await tester.startGesture(tester.getCenter(find.byType(CardTile).last));
    await tester.pump();
    await gesture.moveBy(const Offset(-20, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(-20, 0));
    await tester.pump();
    expect(find.byKey(const ValueKey('stampAside')), findsOneWidget);
    expect(find.byKey(const ValueKey('lightAside')), findsOneWidget);
    expect(find.text('SIDEBOARD'), findsOneWidget);
    final faint = tester.widget<Opacity>(find.byKey(const ValueKey('stampAside'))).opacity;
    await gesture.moveBy(const Offset(-40, 0));
    await tester.pump();
    expect(tester.widget<Opacity>(find.byKey(const ValueKey('stampAside'))).opacity, greaterThan(faint),
        reason: 'the further, the stronger');
    await gesture.moveBy(const Offset(160, 0));
    await tester.pump();
    expect(find.byKey(const ValueKey('stampKeep')), findsOneWidget);
    expect(find.byKey(const ValueKey('lightKeep')), findsOneWidget);
    expect(find.text('MAINBOARD'), findsOneWidget);
    // Let go short of the edge: back in place, nothing told.
    await gesture.moveBy(const Offset(-80, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('stampAside')), findsNothing);
    expect(find.byKey(const ValueKey('stampKeep')), findsNothing);
  });
}
