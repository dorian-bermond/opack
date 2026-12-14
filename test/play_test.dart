import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opack/core/router.dart';
import 'package:opack/features/card_text/data/card_text_repository.dart';
import 'package:opack/features/catalog/domain/models.dart';
import 'package:opack/features/packs/domain/pack_source.dart';
import 'package:opack/features/packs/presentation/sealed_pack.dart';
import 'package:opack/features/play/domain/chaos_pack_source.dart';
import 'package:opack/features/pools/data/pool_repository.dart';
import 'package:opack/features/pools/domain/pool.dart';
import 'package:opack/features/pools/domain/pool_config.dart';
import 'package:opack/features/multiplayer/data/room_host.dart';
import 'package:opack/features/multiplayer/domain/protocol.dart';
import 'package:opack/shared/widgets/card_tile.dart';

import 'widget_test.dart' show startApp, settleLoading, settleUntil;

class _Fixed implements PackSource {
  const _Fixed(this.id);
  final String id;
  @override
  List<CardData> nextPack() => [
    CardData(id: id, names: {'en': id}, rarity: Rarity.common),
  ];
}

Pool _setPool(String id, String code) => Pool(
  id: id,
  game: Game.ygo,
  name: id,
  sources: [SetSource(code)],
  layout: BoosterLayout(code),
  config: const PoolConfig.open(),
  updatedAt: DateTime(2026),
);

void main() {
  test('a chaos source hands out packs of its sources at random', () {
    final chaos = ChaosPackSource(const [_Fixed('a'), _Fixed('b')], random: Random(1));
    final seen = {for (var i = 0; i < 40; i++) chaos.nextPack().single.id};
    expect(seen, {'a', 'b'});
  });

  Future<void> start(WidgetTester tester) async {
    final container = await startApp(tester);
    await container.read(sharedPreferencesProvider).setBool('openBoosters', false);
    // Named already: the room opens by itself.
    await container.read(sharedPreferencesProvider).setString('playerName', 'Me');
    await tester.runAsync(() async {
      await container.read(poolsProvider.notifier).save(_setPool('Circuit', 'CIBR'));
      await container.read(poolsProvider.notifier).save(_setPool('Second', 'CIBR'));
    });
    router.go(playPath);
    await settleLoading(tester);
    expect(find.text('Who plays?'), findsOneWidget);
  }

  /// From the Play page to the room, open at once (the host is named),
  /// its game still to set.
  Future<void> toRoom(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('playStart')));
    await settleUntil(tester, find.byKey(const Key('hostStart')));
    expect(find.text('Play together'), findsOneWidget);
    expect(find.byKey(const Key('roomCode')), findsOneWidget, reason: 'open before the game is set');
    // The ways in, behind the share button; the sections fold.
    await tester.tap(find.byKey(const Key('roomShare')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('shareSheet')), findsOneWidget);
    expect(find.text('No network address found: is Wi-Fi on?'), findsOneWidget, reason: 'no server in tests');
    await tester.tapAt(const Offset(600, 20));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('shareSheet')), findsNothing);
    final section = find.byKey(const Key('playersSection'));
    final open = tester.getSize(section).height;
    await tester.tap(find.text('Players').first);
    await tester.pumpAndSettle();
    expect(tester.getSize(section).height, lessThan(open), reason: 'folded');
    await tester.tap(find.text('Players').first);
    await tester.pumpAndSettle();
    expect(tester.getSize(section).height, open);
  }

  /// Starts the game as set in the lobby.
  Future<void> play(WidgetTester tester) async {
    await settleUntil(tester, find.byKey(const Key('hostSummary')));
    await tester.tap(find.byKey(const Key('hostStart')));
    await settleLoading(tester);
  }

  Future<void> choosePool(WidgetTester tester, String name) async {
    await tester.tap(find.byKey(const Key('playPool')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(name).last);
    await tester.pumpAndSettle();
  }

  testWidgets('the Play page starts a hot-seat sealed: each player takes the device in turn', (tester) async {
    await start(tester);
    await tester.tap(find.text('Hot seat'));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const Key('playPlayers-value'))).data, '2');
    await toRoom(tester);
    await tester.tap(find.text('Sealed'));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(find.byKey(const Key('hostStart'))).onPressed, isNull, reason: 'no pool yet');
    await choosePool(tester, 'Circuit');
    await play(tester);
    // Player 1 takes the device, sees a deal, hands it on.
    expect(find.text('Player 1 of 2'), findsWidgets);
    expect(find.byType(CardTile), findsNothing);
    await tester.tap(find.byKey(const Key('hotseatShow')));
    await settleLoading(tester);
    expect(find.textContaining('Player 1'), findsWidgets);
    expect(find.byType(CardTile), findsNWidgets(45));
    await tester.tap(find.byKey(const Key('hotseatNext')));
    await tester.pumpAndSettle();
    expect(find.text('Player 2 of 2'), findsWidgets);
    expect(find.byType(CardTile), findsNothing, reason: 'hidden between players');
    await tester.tap(find.byKey(const Key('hotseatShow')));
    await settleLoading(tester);
    expect(find.byType(CardTile), findsNWidgets(45));
    await tester.tap(find.byKey(const Key('hotseatNext')));
    await tester.pumpAndSettle();
    expect(find.text('Everyone has their pool.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('hotseatBack')));
    await tester.pumpAndSettle();
    expect(find.text('Who plays?'), findsOneWidget);
  });

  testWidgets('a hot-seat draft passes the device to the seat waited on; the bots fill the table', (tester) async {
    await start(tester);
    await tester.tap(find.text('Hot seat'));
    await tester.pumpAndSettle();
    await toRoom(tester);
    // No pool yet: the bots are there (a draft, eight seats) but not to tune.
    expect(tester.widget<IconButton>(find.byKey(const ValueKey('tuneBot-2'))).onPressed, isNull);
    await choosePool(tester, 'Circuit');
    // Two people, four seats: two bots.
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(const Key('playSeats-less')));
      await tester.pumpAndSettle();
    }
    expect(tester.widget<Text>(find.byKey(const Key('playSeats-value'))).data, '4');
    await settleUntil(tester, find.byKey(const Key('hostSummary')));
    // The table: two people, two bots; the host swaps with the last bot.
    expect(find.byKey(const Key('seatTable')), findsOneWidget);
    expect(find.byKey(const ValueKey('seatIcon-0-person')), findsOneWidget);
    expect(find.byKey(const ValueKey('seatIcon-3-bot')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('seat-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('seat-3')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('seatIcon-0-bot')), findsOneWidget);
    expect(find.byKey(const ValueKey('seatIcon-3-person')), findsOneWidget);
    // The bot at seat 0 made to lean red, with a forced card found by name.
    await tester.tap(find.byKey(const ValueKey('tuneBot-0')));
    await tester.pumpAndSettle();
    // Yu-Gi-Oh!: no colors to favor; the pool's tags instead.
    expect(find.byKey(const ValueKey('biasColor-R')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('biasTag-rarity:rare')));
    await tester.enterText(find.byKey(const Key('biasSearch')), 'gateway');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('biasFound-CIBR-FR007')), findsOneWidget, reason: 'a card of the pool');
    await tester.tap(find.byKey(const ValueKey('biasFound-CIBR-FR007')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('biasCard-CIBR-FR007')), findsOneWidget);
    await tester.tap(find.byKey(const Key('biasApply')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Icon>(find.descendant(of: find.byKey(const ValueKey('tuneBot-0')), matching: find.byType(Icon)))
          .icon,
      Icons.tune,
      reason: 'shown as leaning',
    );
    // Named after its leaning, the leaning told under the name.
    expect(find.text('Rarity: Rare fan'), findsNWidgets(2), reason: 'in the list and at the table');
    expect(find.textContaining('Favors Rarity: Rare · forces Gateway Dragon'), findsOneWidget);
    // The host writes a name of their own: it stays.
    await tester.tap(find.byKey(const ValueKey('tuneBot-0')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('biasName')), 'Rarity Rick');
    await tester.tap(find.byKey(const ValueKey('biasTag-rarity:rare')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('biasApply')));
    await tester.pumpAndSettle();
    expect(find.text('Rarity Rick'), findsNWidgets(2));
    // The advanced settings: every option on by default, saved for the
    // next draft; the wheel turned off here.
    await tester.ensureVisible(find.byKey(const Key('advancedSection')));
    await tester.tap(find.text('Advanced settings'));
    await tester.pumpAndSettle();
    for (final key in ['history', 'wheel', 'overview', 'synchronous', 'undo']) {
      expect(tester.widget<SwitchListTile>(find.byKey(Key('option-$key'))).value, isTrue, reason: key);
    }
    await tester.ensureVisible(find.byKey(const Key('option-wheel')));
    await tester.tap(find.byKey(const Key('option-wheel')));
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(find.byKey(const Key('option-wheel'))).value, isFalse);
    await tester.ensureVisible(find.byKey(const Key('hostStart')));
    await tester.tap(find.byKey(const Key('hostStart')));
    await settleLoading(tester);
    expect(find.text('Player 1 of 2'), findsWidgets);
    await tester.tap(find.byKey(const Key('hotseatShow')));
    await settleLoading(tester);
    expect(find.textContaining('Round 1/3 · Pick 1 · Me'), findsOneWidget);
    expect(find.byType(CardTile), findsNWidgets(9));
    // The corner: the packs held, everyone's pool, who picked; nothing to
    // take back yet, nothing came round yet.
    expect(find.byKey(const Key('draftUndo')), findsNothing);
    expect(find.byKey(const Key('draftWheelButton')), findsNothing);
    await tester.tap(find.byKey(const Key('draftHistoryButton')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('draftHistory')), findsOneWidget);
    expect(find.text('Round 1 · Pack 1'), findsOneWidget);
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('draftOverviewButton')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('poolsOverview')), findsOneWidget);
    expect(find.byKey(const ValueKey('overviewTab-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('overviewTab-3')), findsOneWidget);
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('draftSyncButton')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('syncTable')), findsOneWidget);
    expect(find.byKey(const ValueKey('seatTick-3')), findsNothing);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    // A click sets the card apart, a second one picks it.
    await tester.tap(find.byType(CardTile).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CardTile).first);
    await tester.pumpAndSettle();
    // Player 2's turn, same pick; once they pick too, the packs pass.
    expect(find.text('Player 2 of 2'), findsWidgets);
    await tester.tap(find.byKey(const Key('hotseatShow')));
    await settleLoading(tester);
    expect(find.textContaining('Round 1/3 · Pick 1 · Player 2'), findsOneWidget);
    // Player 1 picked already: ticked at the table.
    await tester.tap(find.byKey(const Key('draftSyncButton')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('seatTick-3')), findsOneWidget);
    expect(find.byKey(const ValueKey('seatTick-1')), findsNothing);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    // A click sets the card apart, a second one picks it.
    await tester.tap(find.byType(CardTile).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CardTile).first);
    await tester.pumpAndSettle();
    expect(find.text('Player 1 of 2'), findsWidgets);
    expect(find.textContaining('Round 1/3 · Pick 2'), findsOneWidget);
  });

  testWidgets('a chaos sealed deals boosters from the pools ticked, solo', (tester) async {
    await start(tester);
    await toRoom(tester);
    await tester.tap(find.text('Sealed'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chaos'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('chaosPool-Circuit')), findsOneWidget);
    expect(find.byKey(const ValueKey('chaosPool-Second')), findsOneWidget);
    // One pool unticked, one booster fewer.
    await tester.tap(find.byKey(const ValueKey('chaosPool-Second')));
    await tester.tap(find.byKey(const Key('chaosCount-less')));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const Key('chaosCount-value'))).data, '5');
    await play(tester);
    expect(find.text('Sealed pool'), findsOneWidget);
    expect(find.textContaining('Chaos · 5 packs'), findsOneWidget);
    expect(find.byType(SealedPack), findsNothing);
    expect(find.byType(CardTile), findsNWidgets(45));
  });

  testWidgets('custom: a sealed deal takes each booster as chosen, any pool, any kind', (tester) async {
    await start(tester);
    await toRoom(tester);
    await tester.tap(find.text('Sealed'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Custom'));
    await tester.pumpAndSettle();
    // Two boosters, the second from the other pool.
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(const Key('chaosCount-less')));
      await tester.pumpAndSettle();
    }
    expect(find.byKey(const ValueKey('sequencePool-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('sequencePool-2')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('sequencePool-1')));
    await tester.pumpAndSettle();
    // The pools list the latest first: both boosters start on Second.
    await tester.tap(find.text('Circuit · Booster').last);
    await tester.pumpAndSettle();
    await play(tester);
    expect(find.textContaining('Multiple sets · 2 packs'), findsOneWidget);
    expect(find.byType(CardTile), findsNWidgets(18));
  });

  test('a room seats the people at this device before the joiners, dealing to each', () async {
    final cards = [
      for (var i = 0; i < 40; i++) CardData(id: 'C$i', names: {'en': 'C$i'}, rarity: Rarity.common),
    ];
    var seat = 0;
    final host = RoomHost(
      game: Game.mtg,
      name: 'Chaos',
      hostName: 'Me',
      localNames: const ['Player 2', 'Player 3'],
      random: Random(1),
    );
    expect(host.localSeats, 3);
    expect(host.players.map((p) => p.name), ['Me', 'Player 2', 'Player 3']);
    expect(host.nameOf(2), 'Player 3');
    // Each seat its own color; the host picks for the bots and the locals.
    host.plannedSeats = 5;
    expect(host.players.map((p) => p.bot), [false, false, false, true, true]);
    expect(host.players.map((p) => p.color).toSet().length, 5, reason: 'all different');
    host.setColor(4, seatPalette[7]);
    expect(host.players[4].color, seatPalette[7]);
    host.setColor(3, seatPalette[7]);
    expect(host.players[3].color, isNot(seatPalette[7]), reason: 'held by another seat');
    // Seats swapped: the host to 4, a bot to 0; the packs then deal to
    // the host's seat.
    host.swapSeats(0, 4);
    expect(host.hostSeat, 4);
    expect(host.players.map((p) => p.name), ['Bot 0', 'Player 2', 'Player 3', 'Bot 3', 'Me']);
    expect(host.players[0].color, seatPalette[7], reason: 'the bot keeps its color');
    expect(host.localSeatList, [4, 1, 2]);
    host.startSealed(() => [cards.sublist(seat++ * 4, seat * 4)]);
    expect(host.localPacks!.length, 3);
    expect(host.localPacks![2].single.first.id, 'C8');
    expect(host.state.value.hostPacks!.single.first.id, 'C0', reason: 'the host is dealt first wherever seated');
    host.swapSeats(4, 0);
    expect(host.hostSeat, 4, reason: 'no swap once the game is on');
  });

  testWidgets('online, a chaos game opens a room with its pools, no format to pick', (tester) async {
    await start(tester);
    await tester.tap(find.text('Online'));
    await tester.pumpAndSettle();
    await toRoom(tester);
    await tester.tap(find.text('Sealed'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chaos'));
    await tester.pumpAndSettle();
    await settleUntil(tester, find.byKey(const Key('hostSummary')));
    expect(find.text('Chaos · Sealed · 6 packs'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(const Key('hostStart'))).onPressed, isNotNull);
  });

  testWidgets('online, the Play page hands the pool and format to the room', (tester) async {
    await start(tester);
    await tester.tap(find.text('Online'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('playJoin')), findsOneWidget);
    await toRoom(tester);
    await choosePool(tester, 'Circuit');
    await settleUntil(tester, find.byKey(const Key('hostSummary')));
    expect(find.text('Draft · Draft · 8 seats'), findsOneWidget, reason: 'the pool\'s format, as chosen');
  });
}
