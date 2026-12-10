import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
// The service never answers the shell request, it just talks on the
// session: the channel is opened by hand through the library's hooks.
// ignore: implementation_imports, invalid_use_of_visible_for_testing_member
import 'package:dartssh2/src/ssh_client.dart' show clientTestHooks;

/// Why a room could not be opened to the internet.
class RoomTunnelException implements Exception {
  const RoomTunnelException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The public address in what the tunnel service printed so far (it names
/// it once the tunnel is up: `… tunneled with tls termination,
/// https://abc123.app.lhr.life`); `null` until it does.
Uri? tunnelAddressIn(String output) {
  final match = RegExp(
    r'https://[a-z0-9][a-z0-9.-]*\.(?:lhr\.life|localhost\.run)\b',
  ).firstMatch(output);
  return match == null ? null : Uri.parse(match.group(0)!);
}

/// Opens a room to players who are not on the host's network: a tunnel
/// from a public https address to the room's port on this device, so its
/// page and its WebSocket are reached from anywhere.
///
/// The tunnel is localhost.run's, a third-party service, opened with the
/// system's `ssh` where there is one (Windows, macOS, Linux), else with the
/// app's own SSH client (a phone has no `ssh`; see [LibraryTunnel]).
/// Everything the room exchanges then goes through that service, and
/// whoever has the address and the room's code can join, so it is only
/// opened when the host asks. The address is new each time.
class RoomTunnel {
  RoomTunnel({
    required this.knownHosts,
    Future<Process> Function(String executable, List<String> arguments)? start,
    this.timeout = const Duration(seconds: 25),
  }) : _start = start ?? Process.start,
       _startGiven = start != null;

  /// Whether an `ssh` was handed in (tests): then it is the one used.
  final bool _startGiven;

  /// Where the service's host key is remembered, apart from the user's own
  /// ssh files.
  final File knownHosts;
  final Future<Process> Function(String executable, List<String> arguments)
  _start;

  /// How long the service is given to name the address.
  final Duration timeout;

  Process? _process;
  LibraryTunnel? _library;
  bool _closed = false;

  /// Called when the tunnel goes down on its own (the service or the
  /// network dropped it), not when [close] ends it.
  void Function()? onDropped;

  /// Whether this device can open a tunnel: always, the app carrying its
  /// own SSH client for where there is no `ssh`.
  static Future<bool> available() async => true;

  /// Whether the system's `ssh` is there to open the tunnel with.
  static Future<bool> hasSsh() async {
    if (!(Platform.isWindows || Platform.isMacOS || Platform.isLinux)) {
      return false;
    }
    try {
      return (await Process.run('ssh', const ['-V'])).exitCode == 0;
    } on ProcessException {
      return false;
    }
  }

  /// The arguments `ssh` is run with to tunnel [port].
  List<String> arguments(int port) => [
    // No terminal, no questions: it runs unattended.
    '-T',
    '-o', 'BatchMode=yes',
    // The service's key is taken on first use, into a file of the app's own.
    '-o', 'StrictHostKeyChecking=accept-new',
    '-o', 'UserKnownHostsFile=${knownHosts.path}',
    '-o', 'ServerAliveInterval=30',
    '-o', 'ExitOnForwardFailure=yes',
    '-R', '80:127.0.0.1:$port',
    'nokey@localhost.run',
  ];

  /// Opens the tunnel to [port] and answers its public address. Throws a
  /// [RoomTunnelException] when it cannot be opened in time.
  Future<Uri> open(int port) async {
    await knownHosts.parent.create(recursive: true);
    // No `ssh` (a phone): the app's own client, given the same service.
    if (!_startGiven && !await hasSsh()) {
      final library = LibraryTunnel(knownHosts: knownHosts, timeout: timeout)
        ..onDropped = () => onDropped?.call();
      _library = library;
      return library.open(port);
    }
    final Process process;
    try {
      process = await _start('ssh', arguments(port));
    } on ProcessException catch (e) {
      throw RoomTunnelException('ssh could not be started: ${e.message}');
    }
    _process = process;
    final address = Completer<Uri>();
    final printed = StringBuffer();
    final errors = StringBuffer();
    process.stdout.transform(utf8.decoder).listen((chunk) {
      printed.write(chunk);
      if (address.isCompleted) return;
      if (tunnelAddressIn('$printed') case final found?) {
        address.complete(found);
      }
    }, onError: (_) {});
    process.stderr
        .transform(utf8.decoder)
        .listen(errors.write, onError: (_) {});
    unawaited(
      process.exitCode.then((code) {
        if (!address.isCompleted) {
          final last = '$errors'
              .trim()
              .split('\n')
              .where((l) => l.trim().isNotEmpty)
              .lastOrNull;
          address.completeError(
            RoomTunnelException(last ?? 'the tunnel closed (ssh exit $code)'),
          );
        } else if (!_closed) {
          onDropped?.call();
        }
      }),
    );
    try {
      return await address.future.timeout(timeout);
    } on TimeoutException {
      close();
      throw const RoomTunnelException('the tunnel service did not answer');
    } on RoomTunnelException {
      close();
      rethrow;
    }
  }

  /// Ends the tunnel: the public address stops answering.
  void close() {
    _closed = true;
    _process?.kill();
    _process = null;
    _library?.close();
    _library = null;
  }
}

/// A tunnel to localhost.run opened with the app's own SSH client, for
/// devices without `ssh` (phones): the service takes the `nokey` user
/// with no key at all, a remote forward of its port 80 to the room's,
/// and names the public address on the session it is given.
class LibraryTunnel {
  LibraryTunnel({
    required this.knownHosts,
    this.timeout = const Duration(seconds: 25),
    Future<SSHSocket> Function(String host, int port)? connect,
  }) : _connect = connect ?? SSHSocket.connect;

  /// Where the service's host key is remembered: the first one seen is
  /// taken, a different one later refused.
  final File knownHosts;
  final Duration timeout;
  final Future<SSHSocket> Function(String host, int port) _connect;

  static const host = 'localhost.run';

  SSHClient? _client;
  bool _closed = false;
  void Function()? onDropped;

  /// Whether a host key of [type] with [key] is the one remembered in
  /// [file] for the service, remembering it when none is yet.
  static bool acceptHostKey(File file, String type, Uint8List key) {
    final line = '$host $type ${base64.encode(key)}';
    final known = file.existsSync() ? file.readAsLinesSync() : const <String>[];
    final remembered = known
        .where((l) => l.startsWith('$host $type '))
        .firstOrNull;
    if (remembered != null) return remembered.trim() == line;
    file.parent.createSync(recursive: true);
    file.writeAsStringSync('$line\n', mode: FileMode.append);
    return true;
  }

  Future<Uri> open(int port) async {
    final SSHClient client;
    try {
      client = SSHClient(
        await _connect(host, 22),
        username: 'nokey',
        onVerifyHostKey: (type, key) => acceptHostKey(knownHosts, type, key),
      );
      _client = client;
      await client.authenticated.timeout(timeout);
    } on TimeoutException {
      close();
      throw const RoomTunnelException('the tunnel service did not answer');
    } on Object catch (e) {
      close();
      throw RoomTunnelException('$e');
    }
    final address = Completer<Uri>();
    final printed = StringBuffer();
    try {
      // The forward first, then a session: the service talks on it.
      final forward = await client.forwardRemote(port: 80).timeout(timeout);
      if (forward == null) {
        throw const RoomTunnelException(
          'the tunnel service refused the forward',
        );
      }
      forward.connections.listen((channel) async {
        // Each visitor, bridged to the room on this device.
        final Socket local;
        try {
          local = await Socket.connect(InternetAddress.loopbackIPv4, port);
        } on SocketException {
          await channel.close();
          return;
        }
        unawaited(
          channel.stream.cast<List<int>>().pipe(local).catchError((_) {}),
        );
        local.listen(
          channel.sink.add,
          onDone: channel.sink.close,
          onError: (_) => channel.sink.close(),
        );
      });
      final controller =
          await
          // ignore: invalid_use_of_visible_for_testing_member
          clientTestHooks(client).openSessionChannel().timeout(timeout);
      final session = SSHSession(controller.channel);
      unawaited(controller.sendShell().catchError((_) => false));
      session.stdout.cast<List<int>>().transform(utf8.decoder).listen((chunk) {
        printed.write(chunk);
        if (address.isCompleted) return;
        if (tunnelAddressIn('$printed') case final found?) {
          address.complete(found);
        }
      }, onError: (_) {});
      unawaited(
        client.done.then((_) {
          if (!address.isCompleted) {
            address.completeError(
              const RoomTunnelException('the tunnel closed'),
            );
          } else if (!_closed) {
            onDropped?.call();
          }
        }),
      );
      return await address.future.timeout(timeout);
    } on TimeoutException {
      close();
      throw const RoomTunnelException('the tunnel service did not answer');
    } on RoomTunnelException {
      close();
      rethrow;
    } on Object catch (e) {
      close();
      throw RoomTunnelException('$e');
    }
  }

  /// Ends the tunnel: the public address stops answering.
  void close() {
    _closed = true;
    _client?.close();
    _client = null;
  }
}
