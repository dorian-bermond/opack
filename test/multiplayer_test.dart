import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:opack/features/catalog/domain/models.dart';
import 'package:opack/features/draft/domain/draft_session.dart';
import 'package:opack/features/multiplayer/data/room_client.dart';
import 'package:opack/features/multiplayer/data/room_host.dart';
import 'package:opack/features/multiplayer/domain/bot_picker.dart';
import 'package:opack/features/play/domain/play_setup.dart';
import 'package:opack/features/multiplayer/domain/multi_draft.dart';
import 'package:opack/features/multiplayer/domain/protocol.dart';
import 'package:opack/features/packs/domain/pack_source.dart';
import 'package:opack/features/pools/domain/play_pool.dart';
import 'package:opack/features/pools/domain/pool.dart';

/// Packs of [size] numbered cards, each pack its own numbers.
class _Packs implements PackSource {
  _Packs(this.size);
  final int size;
  int _dealt = 0;

  @override
  List<CardData> nextPack() {
    final n = _dealt++;
    return [
      for (var i = 0; i < size; i++)
        CardData(id: 'P$n-$i', names: {'en': 'Card $n-$i'}, rarity: i == 0 ? Rarity.rare : Rarity.common),
    ];
  }
}

Future<void> until(bool Function() ready, {Duration limit = const Duration(seconds: 5)}) async {
  final end = DateTime.now().add(limit);
  while (!ready()) {
    if (DateTime.now().isAfter(end)) fail('timed out');
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

void main() {
  addressTests();
  leaveTests();
  browserTests();
  test('people pick at their own pace; the pass moves once all are done, bots filling the rest', () async {
    final draft = MultiDraft([DraftRound(_Packs(3))], seats: 4, humans: {0, 2}, random: Random(1));
    expect(draft.waitingOn, {0, 2});
    expect(draft.packFor(0).map((c) => c.id), ['P0-0', 'P0-1', 'P0-2']);
    expect(await draft.pickFor(0, 'P0-1'), isTrue);
    expect(draft.doneFor(0), isTrue);
    expect(await draft.pickFor(0, 'P0-2'), isFalse, reason: 'done for the pass');
    expect(draft.waitingOn, {2}, reason: 'the pack waits for seat 2');
    expect(draft.pick, 1);
    expect(await draft.pickFor(2, 'nope'), isFalse, reason: 'not in hand');
    expect(await draft.pickFor(2, 'P2-0'), isTrue);
    expect(draft.pick, 2, reason: 'everyone done: the packs passed');
    expect(draft.pools[1].single.id, 'P1-0', reason: 'the bot took the rare');
    expect(draft.pools[3].single.id, 'P3-0');
    // Round one passes left: seat 0 now holds what seat 3 had.
    expect(draft.packFor(0).map((c) => c.id), ['P3-1', 'P3-2']);
    await draft.pickFor(0, 'P3-1');
    await draft.pickFor(2, 'P1-1');
    await draft.pickFor(0, draft.packFor(0).single.id);
    await draft.pickFor(2, draft.packFor(2).single.id);
    expect(draft.isFinished, isTrue);
    expect(draft.pools.map((p) => p.length), [3, 3, 3, 3]);
  });

  test('a pick taken back; the packs held remembered, what went round told', () async {
    final draft = MultiDraft([DraftRound(_Packs(3))], seats: 2, humans: {0, 1}, random: Random(1));
    expect(draft.canUndo(0), isFalse);
    expect(await draft.pickFor(0, 'P0-1'), isTrue);
    expect(draft.canUndo(0), isTrue, reason: 'seat 1 still to pick: the pack is still here');
    expect(draft.doneSeats, {0});
    expect(await draft.undoFor(0), isTrue);
    expect(draft.pools[0], isEmpty);
    expect(draft.packFor(0).map((c) => c.id), contains('P0-1'));
    expect(draft.history[0]!.single.taken, isEmpty);
    await draft.pickFor(0, 'P0-0');
    await draft.pickFor(1, 'P1-2');
    // The packs passed: seat 0 holds P1, two cards left, P1-2 gone.
    expect(draft.packFor(0).map((c) => c.id), ['P1-0', 'P1-1']);
    expect(draft.wheelFor(0), isEmpty, reason: 'never held before');
    expect(draft.unseenFor(0), 1, reason: 'one card taken before seat 0 ever saw P1');
    expect(draft.history[0]!.length, 2);
    expect(draft.history[0]!.first.taken.single.id, 'P0-0');
    await draft.pickFor(0, 'P1-0');
    await draft.pickFor(1, 'P0-1');
    // P0 comes back to seat 0: P0-1 went round.
    expect(draft.packFor(0).map((c) => c.id), ['P0-2']);
    expect(draft.wheelFor(0).map((c) => c.id), ['P0-1']);
    final view = draft.seatView(0, nameOf: (s) => 'S$s');
    expect(view.wheel.single.id, 'P0-1');
    expect(view.wheelUnseen, 0, reason: 'P0 was seat 0\x27s own pack from the start');
    expect(view.history.length, 3);
    expect(view.overview.map((p) => p.cards.length), [2, 2]);
    final back = SeatView.fromJson(decodeMessage(encodeMessage('draft', view.toJson()))!);
    expect(back.history[1].taken.single.id, 'P1-0');
    expect(back.overview[1].name, 'S1');
  });

  test('packs moving on their own: a pack goes to the next seat as soon as its holder picked, queueing up', () async {
    // Two people, one bot between them: the bot picks as packs reach it.
    final draft = MultiDraft([DraftRound(_Packs(3))], seats: 3, humans: {0, 2}, synchronous: false, random: Random(1));
    await draft.pickFor(0, 'P0-0');
    // Seat 0's pack went to the bot at once, which picked and passed it on
    // to seat 2, behind the others.
    expect(draft.pools[1].map((c) => c.id), ['P1-0', 'P0-1'], reason: 'the bot took the rare left');
    expect(draft.packFor(2).map((c) => c.id), ['P2-0', 'P2-1', 'P2-2'], reason: 'its own pack first');
    expect(draft.pickOf(0), 2, reason: 'done with one pack, none in hand yet');
    expect(draft.packFor(0), isEmpty);
    expect(draft.remainingFor(0), 0);
    await draft.pickFor(2, 'P2-0');
    // Seat 2's pack went on to seat 0; the queued packs come to hand in turn.
    expect(draft.packFor(0).map((c) => c.id), ['P2-1', 'P2-2']);
    expect(draft.packFor(2).map((c) => c.id), ['P1-1', 'P1-2'], reason: 'the first queued pack, now in hand');
    await draft.pickFor(2, 'P1-1');
    expect(draft.packFor(2).map((c) => c.id), ['P0-2']);
    await draft.pickFor(2, 'P0-2');
    expect(draft.packFor(2), isEmpty);
    await draft.pickFor(0, 'P2-1');
    expect(draft.pools[1].length, 3, reason: 'the last card of P2 went to the bot');
    expect(draft.packFor(0).map((c) => c.id), ['P1-2']);
    await draft.pickFor(0, 'P1-2');
    expect(draft.isFinished, isTrue);
    expect(draft.pools.map((p) => p.length), [3, 3, 3]);
  });

  test('a bot leaning on a card takes it over the rare; the leaning follows its seat', () async {
    final draft = MultiDraft(
      [DraftRound(_Packs(3))],
      seats: 2,
      humans: {0},
      random: Random(1),
      biases: {
        1: const BotBias(cards: {'P1-2'}, strength: 1),
      },
    );
    await draft.pickFor(0, 'P0-0');
    expect(draft.pools[1].single.id, 'P1-2', reason: 'forced over the rare P1-0');
  });

  test('messages and seat views go through JSON and back', () {
    const card = CardData(id: 'X-1', names: {'en': 'Alpha'}, rarity: Rarity.rare, passcode: '42');
    final view = SeatView(
      round: 1,
      rounds: 3,
      pick: 2,
      phase: DraftPhase.pick,
      remaining: 1,
      pack: [card.asFoil()],
      pool: const [card],
      waiting: const ['Bob'],
      finished: false,
    );
    final back = SeatView.fromJson(decodeMessage(encodeMessage('draft', view.toJson()))!);
    expect(back.pack.single.foil, isTrue);
    expect(back.pack.single.passcode, '42');
    expect(back.pool.single.id, 'X-1');
    expect(back.waiting, ['Bob']);
    expect(decodeMessage('not json'), isNull);
    expect(decodeMessage('{"x":1}'), isNull, reason: 'no type');
    expect(newRoomCode((n) => 0), 'AAAA');
    final player = playerFromJson(
      playerToJson((seat: 2, name: 'Bob', bot: false, connected: true, ready: true, color: 0xFF64B5F6)),
    );
    expect(player.name, 'Bob');
    expect(player.color, 0xFF64B5F6);
    expect(player.ready, isTrue);
    expect(playerFromJson(const {'seat': 1, 'name': 'Old'}).ready, isFalse, reason: 'not said: not ready');
  });

  test('a host deals sealed and runs a draft with a player over the loopback', () async {
    final cards = [
      for (var i = 0; i < 60; i++) CardData(id: 'C$i', names: {'en': 'C$i'}, rarity: Rarity.common),
    ];
    var pool = Pool.empty(Game.mtg, name: 'Room pool').withSource(CardsSource(cards), cards: cards);
    pool = pool.copyWith(
      slots: const [
        PackSlot(3, [SlotOption('rarity:common')]),
      ],
    );
    final play = PlayPool.resolve(pool, sets: const {}, cubes: const {});
    final sealed = PlayFormat(
      id: 's',
      name: 'Sealed',
      kind: FormatKind.sealed,
      rounds: const [FormatRound('Booster'), FormatRound('Booster')],
    );
    final draft = PlayFormat(
      id: 'd',
      name: 'Draft',
      kind: FormatKind.draft,
      rounds: const [FormatRound('Booster')],
      seats: 4,
    );

    final host = RoomHost(game: play.pool.game, name: play.name, hostName: 'Host', random: Random(3));
    await host.start();
    expect(host.port, greaterThan(0));
    final client = RoomClient();
    await client.connect('127.0.0.1:${host.port}', name: 'Bob', code: host.code);
    await until(() => client.state.value.status == ClientStatus.lobby);
    expect(client.state.value.seat, 1);
    expect(client.state.value.poolName, 'Room pool');
    await until(() => host.state.value.players.length == 2);
    expect(host.state.value.players.map((p) => p.name), ['Host', 'Bob']);

    // Bob says he is ready, then not any more; the host always is. The
    // game waits for everyone.
    expect(host.state.value.players.map((p) => p.ready), [true, false]);
    expect(host.everyoneReady, isFalse);
    client.setReady(true);
    await until(() => host.state.value.players.last.ready);
    await until(() => client.state.value.players.last.ready);
    expect(host.everyoneReady, isTrue);
    client.setReady(false);
    await until(() => !host.state.value.players.last.ready);
    expect(host.everyoneReady, isFalse);
    client.setReady(true);
    await until(() => host.state.value.players.last.ready);
    expect(host.everyoneReady, isTrue);

    // A wrong code is refused.
    final intruder = RoomClient();
    await intruder.connect('127.0.0.1:${host.port}', name: 'Eve', code: 'ZZZZ');
    await until(() => intruder.state.value.status == ClientStatus.error);
    expect(intruder.state.value.error, 'code');
    await intruder.close();

    // Sealed: everyone gets their own packs.
    host.startSealed(PlaySetup.dealOf(play, sealed), format: sealed);
    await until(() => client.state.value.status == ClientStatus.sealed);
    expect(client.state.value.packs!.length, 2);
    expect(client.state.value.packs!.first.length, 3);
    expect(host.state.value.hostPacks!.length, 2);
    final hostIds = {
      for (final p in host.state.value.hostPacks!)
        for (final c in p) c.id,
    };
    final bobIds = {
      for (final p in client.state.value.packs!)
        for (final c in p) c.id,
    };
    expect(hostIds.intersection(bobIds), isEmpty, reason: 'different cards for each');

    // A draft with two bots: picks go through the host.
    host.startDraft(PlaySetup.roundsOf(play, draft)(), seats: 4, format: draft);
    await until(() => client.state.value.status == ClientStatus.draft);
    expect(host.state.value.players.where((p) => p.bot).length, 2);
    final bob = client.state.value.draft!;
    expect(bob.pack.length, 3);
    expect(bob.remaining, 1);
    client.pick(bob.pack.first.id);
    await until(() => client.state.value.draft!.remaining == 0);
    expect(client.state.value.draft!.waiting, ['Host'], reason: 'the pass waits on the host');
    host.pick(0, host.state.value.hostSeat!.pack.first.id);
    await until(() => client.state.value.draft!.pick == 2);
    expect(client.state.value.draft!.pool.length, 1);
    expect(host.state.value.hostSeat!.pick, 2);

    await host.stop();
    await until(() => client.state.value.status == ClientStatus.closed);
    await client.close();
  });
}

void leaveTests() {
  test('a player who leaves a draft is played for: the others go on to the end', () async {
    final draft = MultiDraft([DraftRound(_Packs(4), picks: 1, burn: 1)], seats: 3, humans: {0, 1}, random: Random(1));
    expect(draft.waitingOn, {0, 1});
    // Seat 1 leaves before picking: nobody waits on it any more.
    await draft.leave(1);
    expect(draft.waitingOn, {0});
    expect(draft.pools[1], hasLength(1), reason: 'its hand was played');
    expect(await draft.pickFor(1, draft.packFor(1).first.id), isFalse, reason: 'it no longer picks itself');
    // Seat 0 alone plays the draft out.
    var guard = 0;
    while (!draft.isFinished && guard++ < 100) {
      expect(await draft.pickFor(0, draft.packFor(0).first.id), isTrue);
    }
    expect(draft.isFinished, isTrue);
    expect(draft.pools.map((p) => p.length), everyElement(2), reason: 'two picks each from packs of four');

    // Everyone gone: the draft still ends, no one left to wait on.
    final empty = MultiDraft([DraftRound(_Packs(3), picks: 1)], seats: 2, humans: {0, 1}, random: Random(1));
    await empty.leave(0);
    expect(empty.isFinished, isFalse);
    await empty.leave(1);
    expect(empty.isFinished, isTrue);
  });
}

void browserTests() {
  test('the host serves a page to browsers, and the pictures of its cards to who has the code', () async {
    final temp = await Directory.systemTemp.createTemp('opack-room-');
    addTearDown(() => temp.delete(recursive: true));
    final picture = await File('${temp.path}/card.png').writeAsBytes([1, 2, 3]);
    const known = CardData(id: 'X-1', names: {'en': 'Alpha'}, rarity: Rarity.common);
    const bare = CardData(id: 'X 2/b', names: {'en': 'Beta'}, rarity: Rarity.common);
    final pool = Pool.empty(Game.ygo, name: 'p').withSource(const CardsSource([known, bare]), cards: [known, bare]);
    final host = RoomHost(
      game: pool.game,
      name: pool.name,
      hostName: 'Host',
      page: '<html>the page</html>',
      imageOf: (card) async => card.id == 'X-1' ? picture : null,
      // X-1's picture lives at its second place; the others nowhere on the web.
      linkOf: (card, attempt) async =>
          card.id == 'X-1' && attempt == 1 ? Uri.parse('https://images.example.com/cards/1.jpg?a=b') : null,
      random: Random(3),
    );
    // The room answers for the cards it was told of: those dealt.
    host.know(const [known, bare]);
    await host.start();
    addTearDown(host.stop);
    final http = HttpClient();
    addTearDown(http.close);
    String? lastLocation;
    Future<(int, ContentType?, List<int>)> get(String path, {String method = 'GET'}) async {
      final request = await http.openUrl(method, Uri.parse('http://127.0.0.1:${host.port}$path'));
      // Redirects are read, not followed: where a picture is pointed to is the answer.
      request.followRedirects = false;
      final response = await request.close();
      lastLocation = response.headers.value(HttpHeaders.locationHeader);
      final body = await response.fold<List<int>>([], (all, chunk) => all..addAll(chunk));
      return (response.statusCode, response.headers.contentType, body);
    }

    expect(host.browserLink('192.168.1.10:5000'), 'http://192.168.1.10:5000/?code=${host.code}');
    expect(host.everyoneReady, isTrue, reason: 'alone in the room: nobody to wait for');
    for (final path in ['/', '/index.html', '/?code=${host.code}']) {
      final (status, type, body) = await get(path);
      expect(status, 200, reason: path);
      expect(type?.mimeType, 'text/html');
      expect(String.fromCharCodes(body), '<html>the page</html>');
    }
    final (status, type, body) = await get('/card/X-1?code=${host.code}');
    expect((status, type?.mimeType), (200, 'image/png'));
    expect(body, [1, 2, 3]);
    // Asked where the picture lives: pointed to its place on the web, or
    // told there is none there, for the browser to try the next.
    expect((await get('/card/X-1?code=${host.code}&try=1')).$1, 302);
    expect(lastLocation, 'https://images.example.com/cards/1.jpg?a=b');
    expect((await get('/card/X-1?code=${host.code}&try=0')).$1, 404, reason: 'nothing at the first place');
    expect((await get('/card/X-1?code=${host.code}&try=7')).$1, 404, reason: 'no such place');
    expect((await get('/card/X-1?code=${host.code}&try=x')).$1, 404);
    expect((await get('/card/X-1?code=ZZZZ&try=1')).$1, 403, reason: 'not without the code either');
    expect((await get('/card/X-1')).$1, 403, reason: 'no code');
    expect((await get('/card/X-1?code=ZZZZ')).$1, 403);
    expect((await get('/card/${Uri.encodeComponent('X 2/b')}?code=${host.code}')).$1, 404, reason: 'no picture');
    expect((await get('/card/nope?code=${host.code}')).$1, 404, reason: 'not a card dealt');
    expect((await get('/card/..%2F..%2Fsecret?code=${host.code}')).$1, 404);
    expect((await get('/anything')).$1, 404);
    expect((await get('/', method: 'POST')).$1, 405);

    // Without a page the address answers nothing to a browser.
    final plain = RoomHost(game: pool.game, name: pool.name, hostName: 'Host', random: Random(3));
    await plain.start();
    addTearDown(plain.stop);
    final request = await http.getUrl(Uri.parse('http://127.0.0.1:${plain.port}/'));
    expect((await request.close()).statusCode, 404);
  });
}

void addressTests() {
  test('a Tailscale address is told from a local one', () {
    expect(isTailscaleAddress('100.101.102.103:5000'), isTrue);
    expect(isTailscaleAddress('100.64.0.1:1'), isTrue);
    expect(isTailscaleAddress('100.128.0.1:1'), isFalse, reason: 'past the range');
    expect(isTailscaleAddress('192.168.1.10:51234'), isFalse);
    expect(isTailscaleAddress('bad'), isFalse);
  });
}
