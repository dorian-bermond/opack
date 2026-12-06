import 'dart:async';

import 'package:http/http.dart' as http;

/// An HTTP client that gives up on a request the server does not answer:
/// a call that never comes back would leave a spinner turning for good,
/// or hold one of the picture downloads' few slots.
///
/// The [timeout] runs until the answer's headers arrive; a body that then
/// streams slowly (a large download) is not cut.
class TimeoutClient extends http.BaseClient {
  TimeoutClient({http.Client? inner, this.timeout = defaultTimeout}) : _inner = inner ?? http.Client();

  static const defaultTimeout = Duration(seconds: 20);

  final http.Client _inner;
  final Duration timeout;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) => _inner.send(request).timeout(
        timeout,
        onTimeout: () => throw TimeoutException('${request.url.host} did not answer', timeout),
      );

  @override
  void close() => _inner.close();
}
