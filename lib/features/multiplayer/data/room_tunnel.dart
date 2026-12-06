import 'dart:async';
import 'dart:convert';
import 'dart:io';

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
  final match = RegExp(r'https://[a-z0-9][a-z0-9.-]*\.(?:lhr\.life|localhost\.run)\b').firstMatch(output);
  return match == null ? null : Uri.parse(match.group(0)!);
}

/// Opens a room to players who are not on the host's network: a tunnel
/// from a public https address to the room's port on this device, so its
/// page and its WebSocket are reached from anywhere.
///
/// The tunnel is localhost.run's, a third-party service, opened with the
/// system's `ssh` (nothing to install on Windows, macOS or Linux; there is
/// none on a phone). Everything the room exchanges then goes through that
/// service, and whoever has the address and the room's code can join, so
/// it is only opened when the host asks. The address is new each time.
class RoomTunnel {
  RoomTunnel({
    required this.knownHosts,
    Future<Process> Function(String executable, List<String> arguments)? start,
    this.timeout = const Duration(seconds: 25),
  }) : _start = start ?? Process.start;

  /// Where the service's host key is remembered, apart from the user's own
  /// ssh files.
  final File knownHosts;
  final Future<Process> Function(String executable, List<String> arguments) _start;

  /// How long the service is given to name the address.
  final Duration timeout;

  Process? _process;
  bool _closed = false;

  /// Called when the tunnel goes down on its own (the service or the
  /// network dropped it), not when [close] ends it.
  void Function()? onDropped;

  /// Whether this device can open a tunnel: a desktop with `ssh`.
  static Future<bool> available() async {
    if (!(Platform.isWindows || Platform.isMacOS || Platform.isLinux)) return false;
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
      if (tunnelAddressIn('$printed') case final found?) address.complete(found);
    }, onError: (_) {});
    process.stderr.transform(utf8.decoder).listen(errors.write, onError: (_) {});
    unawaited(process.exitCode.then((code) {
      if (!address.isCompleted) {
        final last = '$errors'.trim().split('\n').where((l) => l.trim().isNotEmpty).lastOrNull;
        address.completeError(RoomTunnelException(last ?? 'the tunnel closed (ssh exit $code)'));
      } else if (!_closed) {
        onDropped?.call();
      }
    }));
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
  }
}
