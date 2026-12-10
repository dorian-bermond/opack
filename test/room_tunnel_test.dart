import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:opack/features/multiplayer/data/room_client.dart';
import 'package:opack/features/multiplayer/data/room_tunnel.dart';

/// An `ssh` that prints what the test feeds it.
class _FakeProcess implements Process {
  final out = StreamController<List<int>>();
  final err = StreamController<List<int>>();
  final _exit = Completer<int>();
  bool killed = false;

  void say(String text) => out.add(utf8.encode(text));
  void complain(String text) => err.add(utf8.encode(text));
  void exit(int code) {
    if (!_exit.isCompleted) _exit.complete(code);
  }

  @override
  Stream<List<int>> get stdout => out.stream;
  @override
  Stream<List<int>> get stderr => err.stream;
  @override
  Future<int> get exitCode => _exit.future;
  @override
  bool kill([ProcessSignal signal = ProcessSignal.sigterm]) {
    killed = true;
    exit(-1);
    return true;
  }

  @override
  int get pid => 1;
  @override
  IOSink get stdin => throw UnimplementedError();
}

void main() {
  libraryTunnelTests();
  final hosts = File('${Directory.systemTemp.path}/opack-tunnel-test/known_hosts');

  test('the public address is read out of what the service prints', () {
    expect(tunnelAddressIn('Welcome to localhost.run!\n'), isNull);
    expect(
      '${tunnelAddressIn('29f2e8.app.lhr.life tunneled with tls termination, https://29f2e8.app.lhr.life\ncreate an account…')}',
      'https://29f2e8.app.lhr.life',
    );
    expect('${tunnelAddressIn('see https://localhost.run/docs/ then https://abc.lhr.life')}', 'https://abc.lhr.life',
        reason: "the service's own site is not a tunnel");
    expect(tunnelAddressIn('https://evil.example.com/lhr.life'), isNull);
  });

  test('a room address is a host and port, or a web link whatever it carries', () {
    expect('${RoomClient.socketAddress('192.168.1.10:5000')}', 'ws://192.168.1.10:5000/');
    expect('${RoomClient.socketAddress(' https://abc.lhr.life/?code=ABCD ')}', 'wss://abc.lhr.life/');
    expect('${RoomClient.socketAddress('http://192.168.1.10:5000/?code=ABCD')}', 'ws://192.168.1.10:5000/');
  });

  test('a tunnel opens on the port asked, tells its address, and tells when it drops', () async {
    final process = _FakeProcess();
    final started = Completer<List<String>>();
    var dropped = 0;
    final tunnel = RoomTunnel(
      knownHosts: hosts,
      start: (executable, args) async {
        expect(executable, 'ssh');
        started.complete(args);
        return process;
      },
    )..onDropped = () => dropped++;
    final opening = tunnel.open(51234);
    final arguments = await started.future;
    expect(arguments, containsAllInOrder(['-R', '80:127.0.0.1:51234', 'nokey@localhost.run']));
    expect(arguments, contains('UserKnownHostsFile=${hosts.path}'), reason: "not the user's own ssh files");
    expect(arguments, contains('BatchMode=yes'), reason: 'it never asks anything');
    process.say('Welcome!\n');
    process.say('abc.app.lhr.life tunneled with tls termination, https://abc.app.lhr.life\n');
    expect('${await opening}', 'https://abc.app.lhr.life');
    expect(dropped, 0);
    // The service lets go on its own: the host is told.
    process.exit(255);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(dropped, 1);
  });

  test('closing a tunnel ends it without calling it dropped', () async {
    final process = _FakeProcess();
    var dropped = 0;
    final tunnel = RoomTunnel(knownHosts: hosts, start: (_, _) async => process)..onDropped = () => dropped++;
    final opening = tunnel.open(1);
    process.say('https://abc.lhr.life\n');
    await opening;
    tunnel.close();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(process.killed, isTrue);
    expect(dropped, 0);
  });

  test('a tunnel that cannot open says why', () async {
    // ssh ends before any address: its last word is the reason.
    final refused = _FakeProcess();
    final tunnel = RoomTunnel(knownHosts: hosts, start: (_, _) async => refused);
    final opening = tunnel.open(1);
    // Once ssh runs (the open first makes room for its key file).
    await Future<void>.delayed(const Duration(milliseconds: 100));
    refused.complain('ssh: connect to host localhost.run port 22: Network is unreachable\n');
    await Future<void>.delayed(const Duration(milliseconds: 20));
    refused.exit(255);
    await expectLater(
      opening,
      throwsA(isA<RoomTunnelException>().having((e) => e.message, 'message', contains('unreachable'))),
    );

    // The service never answers: given up on, and the process ended.
    final silent = _FakeProcess();
    final slow = RoomTunnel(
      knownHosts: hosts,
      start: (_, _) async => silent,
      timeout: const Duration(milliseconds: 50),
    );
    await expectLater(slow.open(1), throwsA(isA<RoomTunnelException>()));
    expect(silent.killed, isTrue);

    // No ssh on this device.
    final none = RoomTunnel(knownHosts: hosts, start: (_, _) => throw const ProcessException('ssh', []));
    await expectLater(none.open(1), throwsA(isA<RoomTunnelException>()));
  });
}

void libraryTunnelTests() {
  test('the service\'s host key is taken on first use, a different one refused after', () async {
    final dir = await Directory.systemTemp.createTemp('opack-hosts-');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/known');
    final key = Uint8List.fromList([1, 2, 3]);
    expect(LibraryTunnel.acceptHostKey(file, 'ssh-ed25519', key), isTrue, reason: 'first use');
    expect(file.readAsStringSync(), 'localhost.run ssh-ed25519 ${base64.encode(key)}\n');
    expect(LibraryTunnel.acceptHostKey(file, 'ssh-ed25519', key), isTrue, reason: 'the same again');
    expect(LibraryTunnel.acceptHostKey(file, 'ssh-ed25519', Uint8List.fromList([9])), isFalse, reason: 'another');
    expect(LibraryTunnel.acceptHostKey(file, 'ssh-rsa', Uint8List.fromList([9])), isTrue, reason: 'another type, new');
  });

  test('the tunnel is available everywhere, the app carrying its own ssh', () async {
    expect(await RoomTunnel.available(), isTrue);
  });
}
